extends Control
## Kızıl Vadi Launcher
## 1) GitHub'daki son sürümü kontrol eder, yeniyse data/KizilVadiOyun.pck indirir ("Oyun güncelleniyor")
## 2) Poly Haven (CC0) dokularını ve modellerini eksikse otomatik indirir
## 3) OYNA'ya basınca data/KizilVadiOyun.exe başlatılır (yanındaki .pck otomatik yüklenir)
## İndirmeler paralel (6 bağlantı) ve 1 MB parçalarla yapılır; yüzde, hız, kalan boyut ve süre gösterilir.

const REPO := "taha123123224/kizilvadi"
const UA := "KizilVadi-Launcher/1.1 (+https://github.com/taha123123224/kizilvadi)"
const TEX_RES := "2k"
const MODEL_RES := "1k"
const WORKERS := 6
const CHUNK := 1048576

var API_LATEST := "https://api.github.com/repos/%s/releases/latest"
var PH_FILES := "https://api.polyhaven.com/files/%s"

var base_dir := ""
var data_dir := ""
var ph_dir := ""
var local_version := ""
var remote_version := ""
var manifest := {}

# UI
var status_lbl: Label
var detail_lbl: Label
var pct_lbl: Label
var speed_lbl: Label
var size_lbl: Label
var eta_lbl: Label
var file_lbl: Label
var bar: ProgressBar
var notes: RichTextLabel
var play_btn: Button
var ver_lbl: Label
var _font_title: FontFile
var _font_body: FontFile

# indirme durumu
var _pool: Array[HTTPRequest] = []
var _active: Array = []          # her işçinin o anki işi (veya null)
var _queue: Array = []
var _running := 0
var _total_bytes := 0
var _done_bytes := 0
var _failed := 0
var _tracking := false
var _speed := 0.0
var _last_sample_bytes := 0
var _last_sample_t := 0.0
var _last_code := 0

func _ready() -> void:
	base_dir = OS.get_executable_path().get_base_dir()
	if OS.has_feature("editor"):
		base_dir = ProjectSettings.globalize_path("res://").path_join("../_launcher_test")
	data_dir = base_dir.path_join("data")
	ph_dir = base_dir.path_join("assets/polyhaven")
	DirAccess.make_dir_recursive_absolute(data_dir)
	DirAccess.make_dir_recursive_absolute(ph_dir)
	local_version = _read_text(data_dir.path_join("version.txt")).strip_edges()
	manifest = JSON.parse_string(FileAccess.get_file_as_string("res://assets_manifest.json"))
	for i in WORKERS:
		var h := HTTPRequest.new()
		h.use_threads = true
		h.max_redirects = 10
		h.timeout = 120.0
		h.download_chunk_size = CHUNK
		add_child(h)
		_pool.append(h)
		_active.append(null)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test-server="):   # geliştirici testi
			var srv := a.trim_prefix("--test-server=")
			API_LATEST = srv + "/latest.json?%s"
			PH_FILES = srv + "/ph/%s.json"
	_build_ui()
	if OS.get_cmdline_user_args().has("--shot"):
		get_tree().create_timer(float(_arg("--shot-delay", "8"))).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png(_arg("--shot-path", "/tmp/launcher_ui.png"))
			get_tree().quit())
	_run()

func _arg(key: String, def: String) -> String:
	for a in OS.get_cmdline_user_args():
		if a.begins_with(key + "="):
			return a.trim_prefix(key + "=")
	return def

# ================================================================== Arayüz
func _build_ui() -> void:
	set_anchors_preset(Control.PRESET_FULL_RECT)
	_font_body = load("res://assets/fonts/OldStandard-Regular.ttf")
	var bold: FontFile = load("res://assets/fonts/OldStandard-Bold.ttf")
	_font_title = (load("res://assets/fonts/Rye-Regular.ttf") as FontFile).duplicate()
	_font_title.fallbacks = [bold]
	var th := Theme.new()
	th.default_font = _font_body
	th.default_font_size = 18
	theme = th
	var bg := TextureRect.new()
	bg.texture = load("res://assets/img/bg.jpg")
	bg.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	bg.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_COVERED
	bg.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(bg)
	var shade := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.025, 0.015, 0.15)); g.set_color(1, Color(0.04, 0.025, 0.015, 0.96))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	_label("KIZIL VADİ", 84, Color(0.92, 0.42, 0.2), true).position = Vector2(48, 32)
	_label("Bölüm 1 — Kül ve Toz", 26, Color(0.9, 0.82, 0.66)).position = Vector2(54, 132)
	var np := PanelContainer.new()
	np.add_theme_stylebox_override("panel", _box(Color(0.07, 0.045, 0.03, 0.82)))
	np.position = Vector2(54, 184)
	np.size = Vector2(520, 196)
	add_child(np)
	notes = RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.add_theme_color_override("default_color", Color(0.9, 0.84, 0.72))
	notes.add_theme_font_size_override("normal_font_size", 17)
	notes.add_theme_font_override("bold_font", bold)
	notes.text = "[b]Yenilikler[/b]\nKontrol ediliyor..."
	np.add_child(notes)
	# durum bölümü
	status_lbl = _label("Hazırlanıyor...", 24, Color(1, 0.93, 0.8))
	status_lbl.position = Vector2(54, 404)
	pct_lbl = _label("", 24, Color(0.95, 0.62, 0.32))
	pct_lbl.position = Vector2(700, 404)
	pct_lbl.size = Vector2(114, 30)
	pct_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	file_lbl = _label("", 15, Color(0.72, 0.65, 0.55))
	file_lbl.position = Vector2(54, 438)
	file_lbl.size = Vector2(760, 20)
	file_lbl.clip_text = true
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.position = Vector2(54, 466)
	bar.size = Vector2(760, 16)
	var bgb := StyleBoxFlat.new(); bgb.bg_color = Color(0, 0, 0, 0.6); bgb.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.82, 0.38, 0.16); fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bgb)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	# istatistik satırı: boyut | hız | kalan süre
	size_lbl = _label("", 17, Color(0.9, 0.84, 0.72)); size_lbl.position = Vector2(54, 492)
	speed_lbl = _label("", 17, Color(0.9, 0.84, 0.72)); speed_lbl.position = Vector2(390, 492)
	eta_lbl = _label("", 17, Color(0.9, 0.84, 0.72)); eta_lbl.position = Vector2(560, 492)
	eta_lbl.size = Vector2(254, 24); eta_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	detail_lbl = _label("", 15, Color(0.72, 0.65, 0.55))
	detail_lbl.position = Vector2(54, 524)
	play_btn = Button.new()
	play_btn.text = "OYNA"
	play_btn.add_theme_font_override("font", _font_title)
	play_btn.add_theme_font_size_override("font_size", 40)
	play_btn.position = Vector2(850, 404)
	play_btn.size = Vector2(240, 96)
	var bn := _box(Color(0.62, 0.24, 0.1, 0.95)); bn.border_color = Color(0.95, 0.7, 0.4); bn.set_border_width_all(2)
	var bh := _box(Color(0.78, 0.32, 0.12, 1.0)); bh.border_color = Color(1, 0.85, 0.55); bh.set_border_width_all(2)
	var bd := _box(Color(0.25, 0.18, 0.13, 0.9))
	play_btn.add_theme_stylebox_override("normal", bn)
	for st in ["hover", "pressed", "focus"]: play_btn.add_theme_stylebox_override(st, bh)
	play_btn.add_theme_stylebox_override("disabled", bd)
	play_btn.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	play_btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
	play_btn.disabled = true
	play_btn.pressed.connect(_play)
	add_child(play_btn)
	ver_lbl = _label("", 14, Color(0.65, 0.58, 0.5))
	ver_lbl.position = Vector2(850, 510)
	_label("Görseller: Poly Haven (CC0) • Gökyüzü: Sky3D • Motor: Godot", 13, Color(0.55, 0.5, 0.44)).position = Vector2(54, 586)

func _label(t: String, size: int, c: Color, title := false) -> Label:
	var l := Label.new()
	l.text = t
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", c)
	l.add_theme_color_override("font_shadow_color", Color(0, 0, 0, 0.8))
	l.add_theme_constant_override("shadow_offset_y", 2)
	if title: l.add_theme_font_override("font", _font_title)
	add_child(l)
	return l

func _box(c: Color) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = c
	s.set_corner_radius_all(4)
	s.set_content_margin_all(14)
	return s

func _status(t: String, d := "") -> void:
	status_lbl.text = t
	detail_lbl.text = d

func _clear_stats() -> void:
	pct_lbl.text = ""; size_lbl.text = ""; speed_lbl.text = ""; eta_lbl.text = ""; file_lbl.text = ""

# ================================================================== Biçimlendirme
static func fmt_size(b: float) -> String:
	if b >= 1073741824.0: return ("%.2f GB" % (b / 1073741824.0)).replace(".", ",")
	if b >= 1048576.0: return ("%.1f MB" % (b / 1048576.0)).replace(".", ",")
	return "%d KB" % int(b / 1024.0)

static func fmt_time(s: float) -> String:
	if s < 0.0 or s > 359999.0: return "hesaplanıyor"
	var t := int(ceil(s))
	if t >= 3600: return "%d sa %d dk" % [t / 3600, (t % 3600) / 60]
	if t >= 60: return "%d dk %d sn" % [t / 60, t % 60]
	return "%d sn" % t

# ================================================================== İlerleme
func _current_bytes() -> int:
	var n := _done_bytes
	for i in WORKERS:
		if _active[i] != null:
			var cap := int(_active[i].size) if int(_active[i].size) > 0 else 1 << 40
			n += mini(_pool[i].get_downloaded_bytes(), cap)
	return n

func _process(_delta: float) -> void:
	if not _tracking:
		return
	_update_stats()

func _update_stats() -> void:
	var now := Time.get_ticks_msec() / 1000.0
	var cur := _current_bytes()
	if now - _last_sample_t >= 0.5:
		var inst := float(cur - _last_sample_bytes) / maxf(now - _last_sample_t, 0.001)
		_speed = inst if _speed <= 0.0 else lerpf(_speed, inst, 0.35)
		_last_sample_bytes = cur
		_last_sample_t = now
	var total := maxi(_total_bytes, 1)
	var frac := clampf(float(cur) / total, 0.0, 1.0)
	bar.value = frac * 100.0
	pct_lbl.text = "%%%d" % int(frac * 100.0)
	size_lbl.text = "%s / %s  •  kalan %s" % [fmt_size(cur), fmt_size(_total_bytes), fmt_size(maxi(_total_bytes - cur, 0))]
	speed_lbl.text = "Hız: %s/sn" % fmt_size(maxf(_speed, 0.0))
	eta_lbl.text = "Kalan süre: " + (fmt_time(float(_total_bytes - cur) / _speed) if _speed > 1024.0 else "hesaplanıyor")
	var names := []
	for i in WORKERS:
		if _active[i] != null and not names.has(_active[i].label):
			names.append(_active[i].label)
	file_lbl.text = ("İndiriliyor: " + ", ".join(names)) if names.size() > 0 else ""

# ================================================================== Akış
func _run() -> void:
	ver_lbl.text = "Kurulu sürüm: %s" % (local_version if local_version != "" else "yok")
	var game_pck := data_dir.path_join("KizilVadiOyun.pck")
	var game_exe := data_dir.path_join(_game_exe_name())
	# 1) Güncelleme kontrolü
	_status("Güncellemeler denetleniyor...")
	var rel = await _get_json(API_LATEST % REPO, {"Accept": "application/vnd.github+json"})
	if typeof(rel) == TYPE_DICTIONARY and rel.has("tag_name"):
		remote_version = rel.tag_name
		notes.text = "[b]Yenilikler — %s[/b]\n%s" % [remote_version, str(rel.get("body", "")).strip_edges()]
		var pck_asset = null
		var man_url := ""
		for a in rel.get("assets", []):
			if a.name == "KizilVadiOyun.pck": pck_asset = a
			if a.name == "assets_manifest.json": man_url = a.browser_download_url
		if man_url != "":
			var m = await _get_json(man_url, {})
			if typeof(m) == TYPE_DICTIONARY and m.has("models"):
				manifest = m
		if pck_asset != null and (remote_version != local_version or not FileAccess.file_exists(game_pck)):
			var from := local_version if local_version != "" else "ilk kurulum"
			_status("Oyun güncelleniyor: %s → %s" % [from, remote_version])
			var ok := await _download_all([{"url": pck_asset.browser_download_url, "path": game_pck, "size": int(pck_asset.get("size", 0)), "label": "Oyun paketi " + remote_version}])
			if ok:
				_write_text(data_dir.path_join("version.txt"), remote_version)
				local_version = remote_version
				ver_lbl.text = "Kurulu sürüm: %s" % local_version
			else:
				_status("Güncelleme indirilemedi", "Mevcut sürümle devam ediliyor.")
				await get_tree().create_timer(1.5).timeout
	elif _last_code == 404:
		notes.text = "[b]Yenilikler[/b]\nHenüz yayınlanmış bir güncelleme yok. Kurulu sürümle oynayabilirsin."
	else:
		notes.text = "[b]Yenilikler[/b]\nGüncelleme sunucusuna ulaşılamadı (internet yok olabilir).\nKurulu sürümle oynayabilirsin."
	# 2) Poly Haven assetleri
	await _sync_assets()
	# 3) Hazır
	_tracking = false
	_clear_stats()
	bar.value = 100.0
	if FileAccess.file_exists(game_pck) and FileAccess.file_exists(game_exe):
		var extra := "" if _failed == 0 else " • %d dosya indirilemedi (bir sonraki açılışta tekrar denenecek)" % _failed
		_status("Hazır!", "Sürüm %s • Poly Haven: %d doku, %d model%s" % [local_version, _count_tex(), _count_models(), extra])
		pct_lbl.text = "%100"
		play_btn.disabled = false
		play_btn.grab_focus()
		if OS.get_cmdline_user_args().has("--autoplay"):
			_play()
	else:
		_status("Oyun dosyası bulunamadı", "Kurulumu yeniden yap ya da internete bağlanıp launcher'ı yeniden aç.")

func _game_exe_name() -> String:
	return "KizilVadiOyun.exe" if OS.get_name() == "Windows" else "KizilVadiOyun.x86_64"

func _sync_assets() -> void:
	var tex_todo := []
	for t in manifest.get("textures", []):
		var have := false
		for id in t.ids:
			if FileAccess.file_exists(ph_dir.path_join("textures/%s/albedo.jpg" % id)):
				have = true; break
		if not have: tex_todo.append(t)
	var model_todo := []
	for id in manifest.get("models", []):
		if not FileAccess.file_exists(ph_dir.path_join("models/%s/%s.gltf" % [id, id])):
			model_todo.append(id)
	if tex_todo.is_empty() and model_todo.is_empty():
		return
	# --- 1. aşama: dosya listesi (Poly Haven API, paralel)
	_status("Grafik dosyaları hazırlanıyor...", "%d doku seti, %d model için liste alınıyor" % [tex_todo.size(), model_todo.size()])
	var ids := []
	for t in tex_todo: ids.append(t.ids[0])
	for id in model_todo: ids.append(id)
	var infos := await _fetch_infos(ids)
	for t in tex_todo:
		if not infos.has(t.ids[0]) and t.ids.size() > 1:
			var more := await _fetch_infos(t.ids.slice(1, 2))
			for k in more: infos[k] = more[k]
	# --- 2. aşama: indirme kuyruğu
	var jobs := []
	var finals := []     # [geçici, son] — gltf/albedo en son yerine konur ki yarım asset "tamam" sayılmasın
	var model_incs := {} # id -> [dosya yolları]
	for t in tex_todo:
		var id := ""
		for cand in t.ids:
			if infos.has(cand): id = cand; break
		if id == "":
			_failed += 1
			continue
		var f: Dictionary = infos[id]
		var dir := ph_dir.path_join("textures/" + id)
		for spec in [[["nor_gl"], "normal.jpg"], [["Rough", "rough"], "rough.jpg"], [["Diffuse", "diff"], "albedo.jpg"]]:
			var e := _pick(f, spec[0], TEX_RES)
			if e.is_empty(): continue
			var path := dir.path_join(spec[1])
			if spec[1] == "albedo.jpg":
				jobs.append({"url": e.url, "path": path + ".final", "size": e.size, "label": id})
				finals.append([path + ".final", path, []])
			elif not FileAccess.file_exists(path):
				jobs.append({"url": e.url, "path": path, "size": e.size, "label": id})
	for id in model_todo:
		if not infos.has(id):
			_failed += 1
			continue
		var f: Dictionary = infos[id]
		if not f.has("gltf"): continue
		var gl: Dictionary = {}
		for r in [MODEL_RES, "1k", "2k"]:
			if f.gltf.has(r):
				gl = f.gltf[r].gltf
				break
		if gl.is_empty(): continue
		var dir := ph_dir.path_join("models/" + id)
		var incs := []
		for inc in gl.get("include", {}):
			var target := dir.path_join(inc)
			incs.append(target)
			if not FileAccess.file_exists(target):
				jobs.append({"url": gl.include[inc].url, "path": target, "size": int(gl.include[inc].get("size", 0)), "label": id})
		var main := dir.path_join(id + ".gltf")
		jobs.append({"url": gl.url, "path": main + ".final", "size": int(gl.get("size", 0)), "label": id})
		finals.append([main + ".final", main, incs])
	# büyük dosyalar önce (bant genişliği iyi kullanılsın)
	jobs.sort_custom(func(a, b): return int(a.size) > int(b.size))
	_status("Grafik dosyaları indiriliyor (%d dosya)" % jobs.size(), "Kaynak: Poly Haven • 6 paralel bağlantı")
	await _download_all(jobs)
	# eksiksiz inen asset'leri etkinleştir
	for fin in finals:
		if not FileAccess.file_exists(fin[0]): continue
		var complete := true
		for p in fin[2]:
			if not FileAccess.file_exists(p): complete = false
		if complete:
			if FileAccess.file_exists(fin[1]): DirAccess.remove_absolute(fin[1])
			DirAccess.rename_absolute(fin[0], fin[1])

func _fetch_infos(ids: Array) -> Dictionary:
	var out := {}
	var q := ids.duplicate()
	var reqs: Array[HTTPRequest] = []
	var running := [0]
	for i in mini(8, q.size()):
		var h := HTTPRequest.new()
		h.use_threads = true
		h.timeout = 60.0
		add_child(h)
		reqs.append(h)
		running[0] += 1
		_info_worker(h, q, out, running)
	var shown := -1
	while running[0] > 0:
		await get_tree().process_frame
		if out.size() != shown:
			shown = out.size()
			detail_lbl.text = "Dosya listesi alınıyor: %d / %d" % [shown, ids.size()]
			bar.value = float(shown) / maxf(ids.size(), 1) * 100.0
	for h in reqs: h.queue_free()
	return out

func _info_worker(h: HTTPRequest, q: Array, out: Dictionary, running: Array) -> void:
	while q.size() > 0:
		var id: String = q.pop_front()
		for attempt in 2:
			if h.request(PH_FILES % id, _headers({})) != OK: break
			var res: Array = await h.request_completed
			if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200:
				var j = JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())
				if typeof(j) == TYPE_DICTIONARY:
					out[id] = j
				break
	running[0] -= 1

## Paralel indirme. Her iş: {url, path, size, label}. Hepsi başarılıysa true.
func _download_all(jobs: Array) -> bool:
	_queue = jobs.duplicate()
	_total_bytes = 0
	for j in jobs: _total_bytes += maxi(int(j.size), 0)
	_done_bytes = 0
	_speed = 0.0
	_last_sample_bytes = 0
	_last_sample_t = Time.get_ticks_msec() / 1000.0
	var fails_before := _failed
	_tracking = true
	_running = 0
	for i in mini(WORKERS, _queue.size()):
		_running += 1
		_dl_worker(i)
	while _running > 0:
		await get_tree().process_frame
	_tracking = false
	_update_stats()
	return _failed == fails_before

func _dl_worker(i: int) -> void:
	var h := _pool[i]
	while _queue.size() > 0:
		var job: Dictionary = _queue.pop_front()
		DirAccess.make_dir_recursive_absolute(String(job.path).get_base_dir())
		var ok := false
		for attempt in 3:
			var tmp: String = job.path + ".part"
			h.download_file = tmp
			_active[i] = job
			if h.request(job.url, _headers({})) != OK:
				_active[i] = null
				continue
			var res: Array = await h.request_completed
			_active[i] = null
			h.download_file = ""
			if res[0] == HTTPRequest.RESULT_SUCCESS and res[1] == 200:
				if FileAccess.file_exists(job.path): DirAccess.remove_absolute(job.path)
				ok = DirAccess.rename_absolute(tmp, job.path) == OK
				if ok:
					var sz := int(job.size)
					if sz <= 0:
						var f := FileAccess.open(job.path, FileAccess.READ)
						if f: sz = f.get_length()
						_total_bytes += sz
					_done_bytes += sz
				break
			DirAccess.remove_absolute(tmp)
			await get_tree().create_timer(1.0 + attempt).timeout
		if not ok:
			_failed += 1
			if int(job.size) > 0: _total_bytes -= int(job.size)
	_running -= 1

func _pick(f: Dictionary, keys: Array, res: String) -> Dictionary:
	for k in keys:
		for key in f:
			if String(key).to_lower() == String(k).to_lower():
				var e: Dictionary = f[key]
				for r in [res, "2k", "1k", "4k"]:
					if e.has(r):
						for fmt in ["jpg", "png"]:
							if e[r].has(fmt):
								return {"url": e[r][fmt].url, "size": int(e[r][fmt].get("size", 0))}
	return {}

func _count_tex() -> int:
	var n := 0
	for t in manifest.get("textures", []):
		for id in t.ids:
			if FileAccess.file_exists(ph_dir.path_join("textures/%s/albedo.jpg" % id)):
				n += 1
				break
	return n

func _count_models() -> int:
	var n := 0
	for id in manifest.get("models", []):
		if FileAccess.file_exists(ph_dir.path_join("models/%s/%s.gltf" % [id, id])):
			n += 1
	return n

# ================================================================== HTTP
func _headers(extra: Dictionary) -> PackedStringArray:
	var h := PackedStringArray(["User-Agent: " + UA])
	for k in extra: h.append("%s: %s" % [k, extra[k]])
	return h

func _get_json(url: String, extra: Dictionary) -> Variant:
	var h := _pool[0]
	h.download_file = ""
	if h.request(url, _headers(extra)) != OK:
		return null
	var res: Array = await h.request_completed
	_last_code = res[1]
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return null
	return JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())

# ================================================================== Başlat
func _play() -> void:
	var exe := data_dir.path_join(_game_exe_name())
	_status("Oyun başlatılıyor...")
	var pid := OS.create_process(exe, [])
	print("[Launcher] oyun başlatıldı: ", exe, " pid=", pid)
	if pid > 0:
		get_tree().quit()
	else:
		_status("Oyun başlatılamadı", exe)

func _read_text(p: String) -> String:
	return FileAccess.get_file_as_string(p) if FileAccess.file_exists(p) else ""

func _write_text(p: String, t: String) -> void:
	var f := FileAccess.open(p, FileAccess.WRITE)
	if f: f.store_string(t)
