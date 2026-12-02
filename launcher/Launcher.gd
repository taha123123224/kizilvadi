extends Control
## Kızıl Vadi Launcher
## 1) GitHub'daki son sürümü kontrol eder, yeniyse data/KizilVadiOyun.pck indirir ("Oyun güncelleniyor")
## 2) Poly Haven (CC0) dokularını ve modellerini eksikse otomatik indirir
## 3) OYNA'ya basınca data/KizilVadiOyun.exe başlatılır (yanındaki .pck otomatik yüklenir)

const REPO := "taha123123224/kizilvadi"
var API_LATEST := "https://api.github.com/repos/%s/releases/latest"
var PH_FILES := "https://api.polyhaven.com/files/%s"
const UA := "KizilVadi-Launcher/1.0 (+https://github.com/taha123123224/kizilvadi)"
const TEX_RES := "2k"
const MODEL_RES := "1k"

var base_dir := ""
var data_dir := ""
var ph_dir := ""
var local_version := ""
var remote_version := ""
var manifest := {}

var http: HTTPRequest
var status_lbl: Label
var detail_lbl: Label
var bar: ProgressBar
var notes: RichTextLabel
var play_btn: Button
var ver_lbl: Label
var _busy := false
var _last_code := 0
var _dl_target := ""
var _queue: Array = []          # [{url, path, label}]
var _queue_total := 0
var _font_title: FontFile
var _font_body: FontFile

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
	http = HTTPRequest.new()
	http.use_threads = true
	http.max_redirects = 10
	http.timeout = 90.0
	add_child(http)
	for a in OS.get_cmdline_user_args():
		if a.begins_with("--test-server="):   # geliştirici testi
			var srv := a.trim_prefix("--test-server=")
			API_LATEST = srv + "/latest.json?%s"
			PH_FILES = srv + "/ph/%s.json"
	_build_ui()
	if OS.get_cmdline_user_args().has("--shot"):
		get_tree().create_timer(8.0).timeout.connect(func():
			get_viewport().get_texture().get_image().save_png("/tmp/launcher_ui.png")
			get_tree().quit())
	_run()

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
	g.set_color(0, Color(0.04, 0.025, 0.015, 0.15)); g.set_color(1, Color(0.04, 0.025, 0.015, 0.95))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(0, 1)
	shade.texture = gt
	shade.stretch_mode = TextureRect.STRETCH_SCALE
	shade.set_anchors_preset(Control.PRESET_FULL_RECT)
	add_child(shade)
	var title := _label("KIZIL VADİ", 84, Color(0.92, 0.42, 0.2), true)
	title.position = Vector2(48, 40)
	var sub := _label("Bölüm 1 — Kül ve Toz", 26, Color(0.9, 0.82, 0.66))
	sub.position = Vector2(54, 140)
	# yenilikler kutusu
	var np := PanelContainer.new()
	np.add_theme_stylebox_override("panel", _box(Color(0.07, 0.045, 0.03, 0.82)))
	np.position = Vector2(54, 200)
	np.custom_minimum_size = Vector2(520, 220)
	np.size = Vector2(520, 220)
	add_child(np)
	notes = RichTextLabel.new()
	notes.bbcode_enabled = true
	notes.add_theme_color_override("default_color", Color(0.9, 0.84, 0.72))
	notes.add_theme_font_size_override("normal_font_size", 17)
	notes.add_theme_font_override("bold_font", bold)
	notes.text = "[b]Yenilikler[/b]\nKontrol ediliyor..."
	np.add_child(notes)
	# alt bölüm: durum + çubuk + oyna
	status_lbl = _label("Hazırlanıyor...", 24, Color(1, 0.93, 0.8))
	status_lbl.position = Vector2(54, 470)
	detail_lbl = _label("", 16, Color(0.78, 0.7, 0.58))
	detail_lbl.position = Vector2(54, 504)
	bar = ProgressBar.new()
	bar.show_percentage = false
	bar.position = Vector2(54, 536)
	bar.size = Vector2(760, 14)
	var bgb := StyleBoxFlat.new(); bgb.bg_color = Color(0, 0, 0, 0.6); bgb.set_corner_radius_all(3)
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.82, 0.38, 0.16); fill.set_corner_radius_all(3)
	bar.add_theme_stylebox_override("background", bgb)
	bar.add_theme_stylebox_override("fill", fill)
	add_child(bar)
	play_btn = Button.new()
	play_btn.text = "OYNA"
	play_btn.add_theme_font_override("font", _font_title)
	play_btn.add_theme_font_size_override("font_size", 40)
	play_btn.position = Vector2(850, 470)
	play_btn.size = Vector2(240, 84)
	var bn := _box(Color(0.62, 0.24, 0.1, 0.95)); bn.border_color = Color(0.95, 0.7, 0.4); bn.set_border_width_all(2)
	var bh := _box(Color(0.78, 0.32, 0.12, 1.0)); bh.border_color = Color(1, 0.85, 0.55); bh.set_border_width_all(2)
	var bd := _box(Color(0.25, 0.18, 0.13, 0.9))
	play_btn.add_theme_stylebox_override("normal", bn)
	play_btn.add_theme_stylebox_override("hover", bh)
	play_btn.add_theme_stylebox_override("pressed", bh)
	play_btn.add_theme_stylebox_override("focus", bh)
	play_btn.add_theme_stylebox_override("disabled", bd)
	play_btn.add_theme_color_override("font_color", Color(1, 0.95, 0.85))
	play_btn.add_theme_color_override("font_disabled_color", Color(0.6, 0.55, 0.5))
	play_btn.disabled = true
	play_btn.pressed.connect(_play)
	add_child(play_btn)
	ver_lbl = _label("", 14, Color(0.65, 0.58, 0.5))
	ver_lbl.position = Vector2(850, 566)
	var credit := _label("Görseller: Poly Haven (CC0) • Gökyüzü: Sky3D • Motor: Godot", 13, Color(0.55, 0.5, 0.44))
	credit.position = Vector2(54, 568)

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

func _process(_delta: float) -> void:
	if _busy and _dl_target != "":
		var total := http.get_body_size()
		var got := http.get_downloaded_bytes()
		if total > 0:
			var frac := float(got) / float(total)
			if _queue_total > 0:
				bar.value = (float(_queue_total - _queue.size() - 1) + frac) / float(_queue_total) * 100.0
			else:
				bar.value = frac * 100.0
		if _queue_total <= 0 and total > 0:
			detail_lbl.text = "%.1f / %.1f MB" % [got / 1048576.0, total / 1048576.0]

# ================================================================== Akış
func _run() -> void:
	_busy = true
	ver_lbl.text = "Kurulu sürüm: %s" % (local_version if local_version != "" else "yok")
	# 1) Güncelleme kontrolü
	_status("Güncellemeler denetleniyor...")
	var rel = await _get_json(API_LATEST % REPO, {"Accept": "application/vnd.github+json"})
	var game_pck := data_dir.path_join("KizilVadiOyun.pck")
	var game_exe_name := "KizilVadiOyun.exe" if OS.get_name() == "Windows" else "KizilVadiOyun.x86_64"
	if typeof(rel) == TYPE_DICTIONARY and rel.has("tag_name"):
		remote_version = rel.tag_name
		notes.text = "[b]Yenilikler — %s[/b]\n%s" % [remote_version, str(rel.get("body", "")).strip_edges()]
		var pck_url := ""
		var man_url := ""
		var exe_url := ""
		for a in rel.get("assets", []):
			if a.name == "KizilVadiOyun.pck": pck_url = a.browser_download_url
			if a.name == game_exe_name: exe_url = a.browser_download_url
			if a.name == "assets_manifest.json": man_url = a.browser_download_url
		if man_url != "":
			var m = await _get_json(man_url, {})
			if typeof(m) == TYPE_DICTIONARY and m.has("models"):
				manifest = m
		if pck_url != "" and (remote_version != local_version or not FileAccess.file_exists(game_pck)):
			_status("Oyun güncelleniyor: %s → %s" % [local_version if local_version != "" else "ilk kurulum", remote_version])
			var ok := await _download(pck_url, game_pck)
			# motor sürümü değiştiyse oyun exe'si de güncellenir
			if ok and exe_url != "":
				_status("Oyun motoru güncelleniyor (%s)" % remote_version)
				ok = await _download(exe_url, data_dir.path_join(game_exe_name))
				if ok and OS.get_name() != "Windows":
					OS.execute("chmod", ["+x", data_dir.path_join(game_exe_name)])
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
	_busy = false
	_dl_target = ""
	bar.value = 100.0
	if FileAccess.file_exists(game_pck) and FileAccess.file_exists(data_dir.path_join(game_exe_name)):
		_status("Hazır!", "Sürüm %s • Poly Haven: %d doku, %d model" % [local_version, _count_tex(), _count_models()])
		play_btn.disabled = false
		play_btn.grab_focus()
		if OS.get_cmdline_user_args().has("--autoplay"):
			_play()
	else:
		_status("Oyun dosyası bulunamadı", "İnternete bağlanıp launcher'ı yeniden aç.")

func _sync_assets() -> void:
	_queue.clear()
	var todo_tex := []
	for t in manifest.get("textures", []):
		var have := false
		for id in t.ids:
			if FileAccess.file_exists(ph_dir.path_join("textures/%s/albedo.jpg" % id)):
				have = true; break
		if not have: todo_tex.append(t)
	var todo_models := []
	for id in manifest.get("models", []):
		if not FileAccess.file_exists(ph_dir.path_join("models/%s/%s.gltf" % [id, id])):
			todo_models.append(id)
	if todo_tex.is_empty() and todo_models.is_empty():
		return
	var n := todo_tex.size() + todo_models.size()
	var i := 0
	for t in todo_tex:
		i += 1
		_status("Gerçekçi dokular indiriliyor (%d/%d)" % [i, n], t.slot)
		bar.value = float(i) / n * 100.0
		for id in t.ids:
			var f = await _get_json(PH_FILES % id, {})
			if typeof(f) != TYPE_DICTIONARY: continue
			var alb := _pick(f, ["Diffuse", "diff"], TEX_RES)
			if alb == "": continue
			var dir := ph_dir.path_join("textures/" + id)
			DirAccess.make_dir_recursive_absolute(dir)
			var files := [[alb, "albedo.jpg"], [_pick(f, ["nor_gl"], TEX_RES), "normal.jpg"], [_pick(f, ["Rough", "rough"], TEX_RES), "rough.jpg"]]
			# albedo en son kaydedilsin ki yarım indirme "var" sayılmasın
			files.reverse()
			var ok := true
			for fl in files:
				if fl[0] == "": continue
				detail_lbl.text = "%s / %s" % [id, fl[1]]
				ok = ok and await _download(fl[0], dir.path_join(fl[1]), false)
			if ok: break
	for id in todo_models:
		i += 1
		_status("3D modeller indiriliyor (%d/%d)" % [i, n], id)
		bar.value = float(i) / n * 100.0
		var f = await _get_json(PH_FILES % id, {})
		if typeof(f) != TYPE_DICTIONARY or not f.has("gltf"): continue
		var g: Dictionary = {}
		for r in [MODEL_RES, "1k", "2k"]:
			if f.gltf.has(r):
				g = f.gltf[r].gltf; break
		if g.is_empty(): continue
		var dir := ph_dir.path_join("models/" + id)
		var ok := true
		for inc in g.get("include", {}):
			var target := dir.path_join(inc)
			DirAccess.make_dir_recursive_absolute(target.get_base_dir())
			if not FileAccess.file_exists(target):
				ok = ok and await _download(g.include[inc].url, target, false)
		if ok:
			await _download(g.url, dir.path_join(id + ".gltf"), false)

func _pick(f: Dictionary, keys: Array, res: String) -> String:
	for k in keys:
		for key in f:
			if String(key).to_lower() == String(k).to_lower():
				var e: Dictionary = f[key]
				for r in [res, "2k", "1k", "4k"]:
					if e.has(r):
						if e[r].has("jpg"): return e[r].jpg.url
						if e[r].has("png"): return e[r].png.url
	return ""

func _count_tex() -> int:
	var n := 0
	for t in manifest.get("textures", []):
		for id in t.ids:
			if FileAccess.file_exists(ph_dir.path_join("textures/%s/albedo.jpg" % id)):
				n += 1; break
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
	_dl_target = ""
	http.download_file = ""
	if http.request(url, _headers(extra)) != OK:
		return null
	var res: Array = await http.request_completed
	_last_code = res[1]
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		return null
	return JSON.parse_string((res[3] as PackedByteArray).get_string_from_utf8())

func _download(url: String, path: String, track := true) -> bool:
	var tmp := path + ".part"
	http.download_file = tmp
	_dl_target = path if track else ""
	if http.request(url, _headers({})) != OK:
		http.download_file = ""
		return false
	var res: Array = await http.request_completed
	http.download_file = ""
	_dl_target = ""
	if res[0] != HTTPRequest.RESULT_SUCCESS or res[1] != 200:
		DirAccess.remove_absolute(tmp)
		return false
	if FileAccess.file_exists(path):
		DirAccess.remove_absolute(path)
	return DirAccess.rename_absolute(tmp, path) == OK

# ================================================================== Başlat
func _play() -> void:
	var exe := data_dir.path_join("KizilVadiOyun.exe" if OS.get_name() == "Windows" else "KizilVadiOyun.x86_64")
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
