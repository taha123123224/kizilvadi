class_name HUD
extends CanvasLayer
## Tüm arayüz. Yerleşim her çözünürlükte doğru çalışsın diye çapa (anchor) + konteyner kullanılır;
## proje "canvas_items" ölçekleme modunda (taban 1600x900).

const C_BG := Color(0.075, 0.052, 0.036, 0.92)
const C_BG2 := Color(0.12, 0.085, 0.06, 0.95)
const C_BORDER := Color(0.52, 0.37, 0.22)
const C_ACCENT := Color(0.86, 0.42, 0.18)
const C_GOLD := Color(0.95, 0.74, 0.42)
const C_TEXT := Color(0.94, 0.88, 0.76)
const C_DIM := Color(0.68, 0.61, 0.5)
const ICON_DIR := "res://assets/icons/"

var theme_main: Theme
var font_body: FontFile
var font_bold: FontFile
var font_title: FontFile

var loading: Control
var loading_bar: ProgressBar
var loading_lbl: Label
var main_menu: Control
var menu_buttons: VBoxContainer
var menu_sub: Control
var menu_sub_panel: PanelContainer
var asset_lbl: Label
var hud_root: Control
var bars := {}
var quest_title: Label
var quest_step: Label
var quest_dist: Label
var clock_lbl: Label
var money_lbl: Label
var honor_lbl: Label
var ammo_box: HBoxContainer
var ammo_lbl: Label
var prompt_box: PanelContainer
var prompt_lbl: Label
var crosshair: Control
var notif_box: VBoxContainer
var tip_box: PanelContainer
var tip_lbl: RichTextLabel
var banner_box: VBoxContainer
var banner_t: Label
var banner_s: Label
var vignette: ColorRect
var fade: ColorRect
var compass: Control
var hitmark: Label
var dialog_layer: Control
var dialog_panel: PanelContainer
var dialog_name: Label
var dialog_text: RichTextLabel
var dialog_choices: VBoxContainer
var inv_layer: Control
var inv_panel: PanelContainer
var inv_grid: GridContainer
var inv_icon: TextureRect
var inv_name: Label
var inv_desc: Label
var inv_use: Button
var inv_money: Label
var _inv_sel := ""
var shop_layer: Control
var shop_panel: PanelContainer
var map_panel: Control
var map_tex: TextureRect
var map_overlay: Control
var pause_panel: Control
var settings_layer: Control
var settings_panel: PanelContainer
var intro_layer: Control
var _intro_skip := false
var _tips: Array = []
var _tip_busy := false
var _target_t := 0.0
var _target_cache: Variant = null
var fps_lbl: Label
var panels: Panels
var wanted_lbl: Label
var status_lbl: Label
var weapon_lbl: Label
var focus_tint: ColorRect

func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_make_theme()
	_build_hud()
	_build_overlays()
	_build_dialog()
	_build_inventory()
	_build_shop()
	_build_map_panel()
	_build_pause()
	_build_main_menu()
	_build_settings()
	_build_intro()
	_build_loading()
	panels = Panels.new()
	panels.hud = self
	add_child(panels)
	panels.build()
	Game.notify.connect(_on_notify)
	Game.stats_changed.connect(_refresh_stats)
	Game.money_changed.connect(_refresh_stats)
	Game.honor_changed.connect(_refresh_stats)
	Game.inventory_changed.connect(_on_inventory_changed)
	Game.quest_changed.connect(_refresh_quest)
	show_hud(false)

# ================================================================== Tema ve yardımcılar
func _make_theme() -> void:
	font_body = load("res://assets/fonts/OldStandard-Regular.ttf")
	font_bold = load("res://assets/fonts/OldStandard-Bold.ttf")
	font_title = (load("res://assets/fonts/Rye-Regular.ttf") as FontFile).duplicate()
	font_title.fallbacks = [font_bold]
	theme_main = Theme.new()
	theme_main.default_font = font_body
	theme_main.default_font_size = 20
	theme_main.set_stylebox("panel", "PanelContainer", _sb(C_BG, C_BORDER, 2, 6, 18))
	theme_main.set_color("font_color", "Label", C_TEXT)
	theme_main.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.75))
	theme_main.set_constant("shadow_offset_x", "Label", 1)
	theme_main.set_constant("shadow_offset_y", "Label", 2)
	var bn := _sb(Color(0.2, 0.14, 0.09, 0.95), C_BORDER, 1, 4, 10)
	var bh := _sb(Color(0.48, 0.22, 0.1, 0.97), Color(0.95, 0.7, 0.4), 1, 4, 10)
	var bp := _sb(Color(0.62, 0.28, 0.12), Color(1, 0.8, 0.5), 1, 4, 10)
	var bd := _sb(Color(0.14, 0.11, 0.09, 0.8), Color(0.3, 0.25, 0.2), 1, 4, 10)
	for t in ["Button", "OptionButton", "CheckButton"]:
		theme_main.set_stylebox("normal", t, bn)
		theme_main.set_stylebox("hover", t, bh)
		theme_main.set_stylebox("focus", t, bh)
		theme_main.set_stylebox("pressed", t, bp)
		theme_main.set_stylebox("disabled", t, bd)
		theme_main.set_color("font_color", t, C_TEXT)
		theme_main.set_color("font_hover_color", t, Color(1, 0.96, 0.88))
		theme_main.set_color("font_disabled_color", t, Color(0.5, 0.45, 0.4))
	theme_main.set_color("default_color", "RichTextLabel", C_TEXT)
	theme_main.set_font("bold_font", "RichTextLabel", font_bold)
	theme_main.set_stylebox("background", "ProgressBar", _sb(Color(0, 0, 0, 0.55), Color(0, 0, 0, 0), 0, 2, 0))
	theme_main.set_stylebox("slider", "HSlider", _sb(Color(0, 0, 0, 0.5), Color(0, 0, 0, 0), 0, 3, 0))
	theme_main.set_stylebox("grabber_area", "HSlider", _sb(C_ACCENT.darkened(0.2), Color(0, 0, 0, 0), 0, 3, 0))
	theme_main.set_stylebox("grabber_area_highlight", "HSlider", _sb(C_ACCENT, Color(0, 0, 0, 0), 0, 3, 0))

func _sb(bg: Color, border: Color, bw: int, radius: int, margin: int) -> StyleBoxFlat:
	var s := StyleBoxFlat.new()
	s.bg_color = bg
	s.border_color = border
	s.set_border_width_all(bw)
	s.set_corner_radius_all(radius)
	s.set_content_margin_all(margin)
	return s

func _lbl(parent: Node, txt: String, size := 20, col := C_TEXT, title := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if title:
		l.add_theme_font_override("font", font_title)
	parent.add_child(l)
	return l

func _btn(parent: Node, txt: String, cb: Callable, size := 22) -> Button:
	var b := Button.new()
	b.text = txt
	b.theme = theme_main
	b.add_theme_font_size_override("font_size", size)
	b.pressed.connect(func():
		Audio.play("click", -8.0)
		cb.call())
	parent.add_child(b)
	return b

## Tam ekran katman + ortada panel (her çözünürlükte ortalanır). [katman, panel]
func _center_panel(min_size: Vector2, dim := 0.0, parent: Node = self) -> Array:
	var layer_c := ColorRect.new()
	layer_c.color = Color(0, 0, 0, dim)
	layer_c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	layer_c.mouse_filter = Control.MOUSE_FILTER_STOP if dim > 0.0 else Control.MOUSE_FILTER_IGNORE
	parent.add_child(layer_c)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	layer_c.add_child(cc)
	var p := PanelContainer.new()
	p.theme = theme_main
	p.custom_minimum_size = min_size
	cc.add_child(p)
	layer_c.visible = false
	return [layer_c, p]

## Çapaya göre yerleştir: preset + kenar uzaklıkları
func _place(c: Control, preset: int, left: float, top: float, right: float, bottom: float) -> void:
	c.set_anchors_preset(preset)
	c.offset_left = left; c.offset_top = top; c.offset_right = right; c.offset_bottom = bottom

func _icon(id: String) -> Texture2D:
	var p := ICON_DIR + id + ".png"
	return load(p) if ResourceLoader.exists(p) else null

func _title_row(parent: Node, text: String) -> void:
	var t := _lbl(parent, text, 34, C_GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var line := ColorRect.new()
	line.color = Color(C_BORDER, 0.7)
	line.custom_minimum_size = Vector2(0, 2)
	parent.add_child(line)

# ================================================================== Yükleme
func _build_loading() -> void:
	loading = ColorRect.new()
	(loading as ColorRect).color = Color(0.05, 0.035, 0.025)
	loading.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	add_child(loading)
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	loading.add_child(cc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(760, 0)
	v.add_theme_constant_override("separation", 14)
	cc.add_child(v)
	var t := _lbl(v, "KIZIL VADİ", 84, C_ACCENT, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var s := _lbl(v, "Bölüm 1 — Kül ve Toz", 24, C_DIM)
	s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_bar = ProgressBar.new()
	loading_bar.theme = theme_main
	loading_bar.custom_minimum_size = Vector2(760, 8)
	loading_bar.show_percentage = false
	var fill := StyleBoxFlat.new(); fill.bg_color = C_ACCENT; fill.set_corner_radius_all(2)
	loading_bar.add_theme_stylebox_override("fill", fill)
	v.add_child(loading_bar)
	loading_lbl = _lbl(v, "", 18, C_DIM)
	loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var hint := _lbl(v, "İpucu: Geceleri ateşin yanında kalmazsan vücut ısın düşer ve sağlığın azalır.", 17, Color(C_DIM, 0.8))
	hint.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hint.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART

func show_loading(msg: String) -> void:
	loading.visible = true
	loading_lbl.text = msg

func set_loading(msg: String, p: float) -> void:
	loading_lbl.text = msg
	loading_bar.value = p * 100.0

func hide_loading() -> void:
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 0.0, 0.9)
	tw.tween_callback(func(): loading.visible = false)

# ================================================================== Ana menü
func _build_main_menu() -> void:
	main_menu = Control.new()
	main_menu.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	main_menu.visible = false
	add_child(main_menu)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.04, 0.025, 0.015, 0.95)); g.set_color(1, Color(0.04, 0.025, 0.015, 0.0))
	g.add_point(0.55, Color(0.04, 0.025, 0.015, 0.7))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	_place(grad, Control.PRESET_LEFT_WIDE, 0, 0, 900, 0)
	main_menu.add_child(grad)
	var bottom := ColorRect.new()
	bottom.color = Color(0.03, 0.02, 0.01, 0.55)
	_place(bottom, Control.PRESET_BOTTOM_WIDE, 0, -54, 0, 0)
	main_menu.add_child(bottom)
	var v := VBoxContainer.new()
	_place(v, Control.PRESET_LEFT_WIDE, 96, 110, 680, -80)
	v.add_theme_constant_override("separation", 6)
	main_menu.add_child(v)
	_lbl(v, "KIZIL VADİ", 104, C_ACCENT, true)
	_lbl(v, "Bölüm 1 — Kül ve Toz", 30, C_GOLD)
	var tag := _lbl(v, "1899. Kanun batıya yetişemedi. Sen yetişebilecek misin?", 19, C_DIM)
	tag.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 36); v.add_child(sp)
	menu_buttons = VBoxContainer.new()
	menu_buttons.add_theme_constant_override("separation", 4)
	v.add_child(menu_buttons)
	_menu_btn("Yeni Oyun", func(): Game.world.start_new_game())
	var cont := _menu_btn("Devam Et", func(): Game.world.continue_game())
	cont.disabled = not Game.has_save()
	var ld := _menu_btn("Kayıt Yükle", func(): panels.slots(false))
	ld.disabled = not Game.has_save()
	_menu_btn("Ayarlar", func(): _show_settings())
	_menu_btn("Kontroller", func(): _menu_page("Kontroller", _controls_text()))
	_menu_btn("Jenerik", func(): _menu_page("Jenerik", _credits_text()))
	_menu_btn("Çıkış", func(): get_tree().quit())
	asset_lbl = _lbl(main_menu, "", 15, C_DIM)
	_place(asset_lbl, Control.PRESET_BOTTOM_WIDE, 96, -40, -400, -14)
	var ver := _lbl(main_menu, "v" + _version(), 15, C_DIM)
	ver.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	_place(ver, Control.PRESET_BOTTOM_RIGHT, -300, -40, -32, -14)
	var arr := _center_panel(Vector2(780, 0), 0.6, main_menu)
	menu_sub = arr[0]
	menu_sub_panel = arr[1]

func _menu_btn(txt: String, cb: Callable) -> Button:
	var b := Button.new()
	b.text = "   " + txt
	b.alignment = HORIZONTAL_ALIGNMENT_LEFT
	b.custom_minimum_size = Vector2(400, 54)
	b.add_theme_font_size_override("font_size", 28)
	b.add_theme_font_override("font", font_bold)
	var n := _sb(Color(0, 0, 0, 0), Color(0, 0, 0, 0), 0, 2, 8)
	var h := _sb(Color(0.55, 0.22, 0.08, 0.55), C_ACCENT, 0, 2, 8)
	h.border_width_left = 4
	b.add_theme_stylebox_override("normal", n)
	b.add_theme_stylebox_override("hover", h)
	b.add_theme_stylebox_override("focus", h)
	b.add_theme_stylebox_override("pressed", h)
	b.add_theme_stylebox_override("disabled", n)
	b.add_theme_color_override("font_color", C_TEXT)
	b.add_theme_color_override("font_hover_color", Color(1, 0.95, 0.85))
	b.add_theme_color_override("font_focus_color", Color(1, 0.95, 0.85))
	b.add_theme_color_override("font_disabled_color", Color(0.45, 0.4, 0.35))
	b.pressed.connect(func():
		Audio.play("click", -8.0)
		cb.call())
	menu_buttons.add_child(b)
	return b

func _menu_page(title: String, body: String) -> void:
	for c in menu_sub_panel.get_children():
		menu_sub_panel.remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	menu_sub_panel.add_child(v)
	_title_row(v, title)
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.text = body
	rt.custom_minimum_size = Vector2(740, 0)
	rt.add_theme_font_size_override("normal_font_size", 19)
	rt.add_theme_font_size_override("bold_font_size", 19)
	rt.theme = theme_main
	v.add_child(rt)
	var foot := HBoxContainer.new(); foot.alignment = BoxContainer.ALIGNMENT_END; v.add_child(foot)
	_btn(foot, "Geri  (Esc)", func(): menu_sub.visible = false, 18)
	menu_sub.visible = true

func _controls_text() -> String:
	var rows := [["W A S D", "Hareket"], ["Shift", "Koş / atla dörtnala"], ["C", "Çömel (sessiz yaklaş, bıçakla gizli infaz)"], ["Alt", "Yürü / at adımı"], ["Boşluk", "Zıpla  •  nişandayken: yana atıl"],
		["Sağ tık", "Nişan al / oltayı hazırla"], ["Sol tık", "Ateş et / olta at, tak, sar"], ["R", "Doldur / tutukluğu gider"], ["F", "Yakın dövüş"],
		["Q", "Silah çarkı"], ["Fare tekerleği", "Silah değiştir"], ["X", "Silahı kılıfına koy"], ["V", "Odak (yavaş zaman)"],
		["E", "Etkileşim: konuş, topla, ata bin/in, su iç"], ["H", "Atını ıslıkla çağır"], ["B", "At bakımı (yakındayken)"],
		["G", "Bandana tak/çıkar"], ["T", "Kanuna teslim ol"], ["Tab / I", "Heybe"], ["J", "Günlük: görevler, karakter, başarımlar"],
		["K", "Üretim / yemek pişirme"], ["M", "Harita"], ["1 / 2 / 3 / 4", "Yemek / matara / ilaç / kahve-tonik"],
		["F5 / F9", "Hızlı kayıt / yükleme"], ["F3", "FPS göstergesi"], ["Esc", "Duraklat"]]
	var s := "[table=2]"
	for r in rows:
		s += "[cell][b][color=#f2bd6b]%s[/color][/b]      [/cell][cell]%s[/cell]" % [r[0], r[1]]
	return s + "[/table]"

func _credits_text() -> String:
	return "[b]Kızıl Vadi[/b] — Godot Engine 4.7 ile yapıldı.\n\n" \
		+ "[b]Karakterler:[/b] MakeHuman (CC0), Dramatis dışa aktarımı\n" \
		+ "[b]Animasyonlar:[/b] Quaternius — Universal Animation Library (CC0)\n" \
		+ "[b]Dokular ve modeller:[/b] Poly Haven (CC0), ambientCG (CC0)\n" \
		+ "[b]Gökyüzü:[/b] Sky3D — Tokisan Games (MIT)\n" \
		+ "[b]Yazı tipleri:[/b] Rye, Old Standard TT (SIL OFL)\n" \
		+ "[b]At modeli:[/b] three.js örnekleri\n\n" \
		+ "Tüm lisanslar oyun klasöründeki CREDITS.md dosyasında."

func _version() -> String:
	var p := OS.get_executable_path().get_base_dir().path_join("version.txt")
	if FileAccess.file_exists(p):
		return FileAccess.get_file_as_string(p).strip_edges().trim_prefix("v")
	return "1.1"

func show_main_menu() -> void:
	main_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var t := AssetDB.ph_texture_count
	var m := AssetDB.ph_model_count
	if t == 0 and m == 0:
		asset_lbl.text = "Grafik paketi yüklü değil — oyunu launcher (KizilVadi.exe) ile başlat."
		asset_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35))
	else:
		asset_lbl.text = "Poly Haven grafik paketi: %d/%d doku, %d model" % [t, AssetDB.TEXTURES.size(), m]
	await get_tree().process_frame
	if menu_buttons.get_child_count() > 0:
		(menu_buttons.get_child(0) as Button).grab_focus()

func hide_main_menu() -> void:
	main_menu.visible = false
	menu_sub.visible = false

# ================================================================== Giriş (intro)
func _build_intro() -> void:
	intro_layer = ColorRect.new()
	(intro_layer as ColorRect).color = Color(0, 0, 0, 1)
	intro_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_layer.visible = false
	add_child(intro_layer)

## Sinematik metin dizisi: [[başlık, metin], ...]. Boşluk/Enter/tık ile geçilir.
func play_intro(lines: Array) -> void:
	_intro_skip = false
	intro_layer.visible = true
	intro_layer.modulate.a = 1.0
	for c in intro_layer.get_children():
		intro_layer.remove_child(c)
		c.queue_free()
	var cc := CenterContainer.new()
	cc.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	intro_layer.add_child(cc)
	var v := VBoxContainer.new()
	v.custom_minimum_size = Vector2(1000, 0)
	v.add_theme_constant_override("separation", 18)
	cc.add_child(v)
	var head := _lbl(v, "", 28, C_ACCENT, true)
	head.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	var body := _lbl(v, "", 30, C_TEXT)
	body.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	body.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var skip := _lbl(intro_layer, "Boşluk: geç", 16, C_DIM)
	_place(skip, Control.PRESET_BOTTOM_RIGHT, -220, -50, -30, -20)
	for ln in lines:
		if _intro_skip: break
		head.text = ln[0]
		body.text = ln[1]
		v.modulate.a = 0.0
		var tw := create_tween()
		tw.tween_property(v, "modulate:a", 1.0, 1.0)
		await tw.finished
		var t := 0.0
		var hold: float = 2.2 + String(ln[1]).length() * 0.045
		while t < hold and not _intro_skip:
			await get_tree().process_frame
			t += get_process_delta_time()
		var tw2 := create_tween()
		tw2.tween_property(v, "modulate:a", 0.0, 0.7)
		await tw2.finished
	var tw3 := create_tween()
	tw3.tween_property(intro_layer, "modulate:a", 0.0, 1.8)
	await tw3.finished
	intro_layer.visible = false

# ================================================================== İpuçları
func tip(text: String, key_id := "") -> void:
	if key_id != "":
		if Game.flags.get("tip_" + key_id, false): return
		Game.flags["tip_" + key_id] = true
	_tips.append(text)
	if not _tip_busy:
		_next_tip()

func _next_tip() -> void:
	if _tips.is_empty():
		_tip_busy = false
		return
	_tip_busy = true
	tip_lbl.text = "[center]" + _tips.pop_front() + "[/center]"
	tip_box.visible = true
	tip_box.modulate.a = 0.0
	var tw := create_tween()
	tw.tween_property(tip_box, "modulate:a", 1.0, 0.4)
	tw.tween_interval(6.5)
	tw.tween_property(tip_box, "modulate:a", 0.0, 0.6)
	tw.tween_callback(func():
		tip_box.visible = false
		_next_tip())

static func key(k: String) -> String:
	return "[b][color=#f2bd6b][%s][/color][/b]" % k

# ================================================================== HUD
func _build_hud() -> void:
	hud_root = Control.new()
	hud_root.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)
	# --- durum çubukları (sol alt)
	var sp := PanelContainer.new()
	sp.theme = theme_main
	sp.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.035, 0.025, 0.55), Color(0, 0, 0, 0), 0, 6, 12))
	_place(sp, Control.PRESET_BOTTOM_LEFT, 24, -222, 370, -24)
	sp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(sp)
	var sb := VBoxContainer.new()
	sb.add_theme_constant_override("separation", 7)
	sp.add_child(sb)
	for spec in [["health", "Sağlık", Color(0.8, 0.2, 0.15)], ["hunger", "Tokluk", Color(0.84, 0.56, 0.2)],
			["thirst", "Su", Color(0.3, 0.6, 0.82)], ["stamina", "Enerji", Color(0.86, 0.83, 0.56)], ["warmth", "Isı", Color(0.92, 0.46, 0.25)],
			["rest", "Dinçlik", Color(0.6, 0.55, 0.8)], ["focus", "Odak", Color(0.95, 0.85, 0.35)]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		sb.add_child(row)
		var l := _lbl(row, spec[1], 16, C_TEXT)
		l.custom_minimum_size = Vector2(64, 0)
		var pb := ProgressBar.new()
		pb.theme = theme_main
		pb.custom_minimum_size = Vector2(240, 11)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		var f := StyleBoxFlat.new(); f.bg_color = spec[2]; f.set_corner_radius_all(2)
		pb.add_theme_stylebox_override("fill", f)
		row.add_child(pb)
		bars[spec[0]] = pb
	# --- görev (sol üst)
	var qp := VBoxContainer.new()
	_place(qp, Control.PRESET_TOP_LEFT, 30, 24, 580, 170)
	qp.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(qp)
	quest_title = _lbl(qp, "", 26, C_GOLD, true)
	quest_step = _lbl(qp, "", 19, C_TEXT)
	quest_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_dist = _lbl(qp, "", 16, C_DIM)
	# --- sağ üst
	var rt := VBoxContainer.new()
	_place(rt, Control.PRESET_TOP_RIGHT, -440, 22, -28, 200)
	rt.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(rt)
	clock_lbl = _lbl(rt, "", 19); clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_lbl = _lbl(rt, "", 26, Color(0.92, 0.84, 0.46)); money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	honor_lbl = _lbl(rt, "", 16); honor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	wanted_lbl = _lbl(rt, "", 22, Color(1.0, 0.35, 0.25), true); wanted_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	status_lbl = _lbl(rt, "", 15, Color(0.95, 0.75, 0.5)); status_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# --- mühimmat: revolver tamburu
	var ab := VBoxContainer.new()
	_place(ab, Control.PRESET_BOTTOM_RIGHT, -420, -120, -28, -24)
	ab.alignment = BoxContainer.ALIGNMENT_END
	ab.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(ab)
	ammo_box = HBoxContainer.new()
	ammo_box.alignment = BoxContainer.ALIGNMENT_END
	ammo_box.add_theme_constant_override("separation", 6)
	ab.add_child(ammo_box)
	for i in 6:
		var dot := Panel.new()
		dot.custom_minimum_size = Vector2(16, 16)
		var ds := StyleBoxFlat.new(); ds.bg_color = Color(0.85, 0.66, 0.3); ds.set_corner_radius_all(8)
		ds.border_color = Color(0.2, 0.12, 0.06); ds.set_border_width_all(2)
		dot.add_theme_stylebox_override("panel", ds)
		ammo_box.add_child(dot)
	ammo_lbl = _lbl(ab, "", 18, C_TEXT)
	ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	weapon_lbl = _lbl(ab, "", 16, C_DIM)
	weapon_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# --- etkileşim metni
	var pc := CenterContainer.new()
	_place(pc, Control.PRESET_CENTER_BOTTOM, -420, -175, 420, -120)
	pc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(pc)
	prompt_box = PanelContainer.new()
	prompt_box.theme = theme_main
	prompt_box.add_theme_stylebox_override("panel", _sb(Color(0.05, 0.035, 0.025, 0.78), Color(C_BORDER, 0.8), 1, 4, 10))
	pc.add_child(prompt_box)
	prompt_lbl = _lbl(prompt_box, "", 21, Color(1, 0.94, 0.82))
	prompt_box.visible = false
	# --- nişangâh
	crosshair = Control.new()
	_place(crosshair, Control.PRESET_CENTER, 0, 0, 0, 0)
	crosshair.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(crosshair)
	var dot2 := ColorRect.new(); dot2.color = Color(1, 1, 1, 0.9); dot2.size = Vector2(4, 4); dot2.position = Vector2(-2, -2)
	crosshair.add_child(dot2)
	for d in [Vector2(9, 0), Vector2(-15, 0), Vector2(0, 9), Vector2(0, -15)]:
		var r := ColorRect.new(); r.color = Color(1, 1, 1, 0.65)
		r.size = Vector2(6, 2) if d.y == 0 else Vector2(2, 6)
		r.position = d + Vector2(0 if d.y == 0 else -1, -1 if d.y == 0 else 0)
		crosshair.add_child(r)
	hitmark = _lbl(crosshair, "✕", 26, Color(1, 0.3, 0.2))
	hitmark.position = Vector2(-9, -18)
	hitmark.modulate.a = 0.0
	# --- pusula
	compass = Compass.new()
	_place(compass, Control.PRESET_CENTER_TOP, -280, 14, 280, 64)
	compass.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(compass)
	# --- ipucu kutusu
	var tc := CenterContainer.new()
	_place(tc, Control.PRESET_CENTER_TOP, -480, 76, 480, 190)
	tc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(tc)
	tip_box = PanelContainer.new()
	tip_box.theme = theme_main
	tip_box.add_theme_stylebox_override("panel", _sb(Color(0.08, 0.055, 0.035, 0.9), C_ACCENT, 1, 6, 14))
	tc.add_child(tip_box)
	tip_lbl = RichTextLabel.new()
	tip_lbl.bbcode_enabled = true
	tip_lbl.fit_content = true
	tip_lbl.theme = theme_main
	tip_lbl.custom_minimum_size = Vector2(640, 0)
	tip_lbl.add_theme_font_size_override("normal_font_size", 20)
	tip_lbl.add_theme_font_size_override("bold_font_size", 20)
	tip_box.add_child(tip_lbl)
	tip_box.visible = false
	# --- FPS göstergesi (F3)
	fps_lbl = _lbl(self, "", 15, Color(0.7, 1.0, 0.7))
	_place(fps_lbl, Control.PRESET_TOP_LEFT, 8, 4, 600, 24)
	fps_lbl.visible = false
	focus_tint = ColorRect.new()
	focus_tint.color = Color(0.85, 0.6, 0.25, 0.13)
	focus_tint.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	focus_tint.mouse_filter = Control.MOUSE_FILTER_IGNORE
	focus_tint.visible = false
	hud_root.add_child(focus_tint)
	# --- bildirimler
	notif_box = VBoxContainer.new()
	_place(notif_box, Control.PRESET_CENTER_RIGHT, -360, -220, -24, 120)
	notif_box.alignment = BoxContainer.ALIGNMENT_END
	notif_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud_root.add_child(notif_box)

func show_hud(v: bool) -> void:
	hud_root.visible = v

func set_prompt(t: String) -> void:
	if t == "":
		prompt_box.visible = false
		return
	prompt_box.visible = true
	prompt_lbl.text = ("[ E ]  " + t.substr(3)) if t.begins_with("E: ") else t

func _process(delta: float) -> void:
	if fps_lbl.visible:
		fps_lbl.text = "FPS %d  •  çizim %d  •  üçgen %dk  •  VRAM %d MB" % [Engine.get_frames_per_second(),
			Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000,
			Performance.get_monitor(Performance.RENDER_VIDEO_MEM_USED) / 1048576]
	if not hud_root.visible or Game.world == null or Game.world.sky == null:
		return
	var p := Game.player
	if p == null: return
	crosshair.visible = p.aiming and Game.weapon != "olta"
	focus_tint.visible = p.focusing
	_target_t -= delta
	if _target_t <= 0.0:
		_target_t = 0.25
		_target_cache = Events.tracked_target()
		if _target_cache == null: _target_cache = Story.target()
		var t: float = Game.world.sky.current_time
		clock_lbl.text = "Gün %d  •  %02d:%02d  •  %s" % [Game.day, int(t), int(fmod(t, 1.0) * 60.0), Game.world.weather.label()]
		var wd: Dictionary = Weapons.DEFS.get(Game.weapon, {})
		var clip_n: int = p.clip_now()
		var size := int(wd.get("sarjor", 0))
		for i in 6:
			var dot := ammo_box.get_child(i)
			dot.visible = size > 0 and i < mini(size, 6)
			dot.modulate = Color(1, 1, 1, 1) if i < clip_n else Color(0.3, 0.3, 0.3, 0.6)
		if wd.get("tur", "") == "atesli":
			ammo_lbl.text = "%d / %d  •  yedek %d" % [clip_n, size, Game.count(wd.mermi)]
			weapon_lbl.text = "%s  •  durum %%%d" % [wd.ad, int(Game.cond(Game.weapon))]
		else:
			ammo_lbl.text = wd.get("ad", "")
			weapon_lbl.text = ("Yem: %d solucan%s" % [Game.count("solucan"), " + yapay yem" if Game.has_item("yapay_yem") else ""]) if Game.weapon == "olta" else "F: yakın dövüş  •  Q: silah çarkı"
		wanted_lbl.text = Law.level_text()
		var st := []
		if Game.masked: st.append("MASKELİ")
		if Law.bounty > 0: st.append("Ödül: $%d" % Law.bounty)
		if Game.overloaded(): st.append("AĞIR YÜK")
		if Game.rest < 15.0: st.append("BİTKİN")
		status_lbl.text = "  •  ".join(st)
		if _target_cache != null:
			var tg: Vector3 = _target_cache
			quest_dist.text = "%d m" % int(Vector2(tg.x, tg.z).distance_to(Vector2(p.global_position.x, p.global_position.z)))
		else:
			quest_dist.text = ""
		_refresh_stats()
	compass.yaw = p.yaw
	compass.target = _target_cache
	compass.player_pos = p.global_position
	compass.queue_redraw()
	if map_panel.visible:
		map_overlay.queue_redraw()

func _refresh_stats() -> void:
	bars.health.value = Game.health
	bars.hunger.value = Game.hunger
	bars.thirst.value = Game.thirst
	bars.stamina.value = Game.stamina
	bars.warmth.value = Game.warmth
	bars.rest.value = Game.rest
	bars.focus.value = Game.focus
	money_lbl.text = "$%d" % Game.money
	honor_lbl.text = "Onur: %s (%d)" % [Game.honor_title(), Game.honor]
	var pulse := 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.008)
	for k in bars:
		var v: float = bars[k].value
		bars[k].modulate = Color(1, 1, 1) if v > 20 else Color(1, pulse, pulse)

func _refresh_quest() -> void:
	quest_title.text = Story.title()
	var st := Story.step_text()
	quest_step.text = ("• " + st) if st != "" else ""

# ================================================================== Bildirim / afiş / efekt
func _on_notify(text: String, kind: String) -> void:
	var p := PanelContainer.new()
	p.theme = theme_main
	p.add_theme_stylebox_override("panel", _sb(Color(0.06, 0.04, 0.03, 0.85), Color(C_BORDER, 0.6), 1, 4, 10))
	p.mouse_filter = Control.MOUSE_FILTER_IGNORE
	notif_box.add_child(p)
	var col: Color = {"money": Color(0.95, 0.85, 0.4), "warn": Color(1.0, 0.62, 0.42), "honor_up": Color(0.62, 0.86, 1.0), "honor_down": Color(1.0, 0.45, 0.35)}.get(kind, C_TEXT)
	var l := _lbl(p, text, 18, col)
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	l.custom_minimum_size = Vector2(300, 0)
	while notif_box.get_child_count() > 6:
		var old := notif_box.get_child(0)
		notif_box.remove_child(old)
		old.queue_free()
	var tw := create_tween()
	tw.tween_interval(3.6)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	_refresh_quest()

func _build_overlays() -> void:
	vignette = ColorRect.new()
	vignette.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.color = Color(0.6, 0.0, 0.0, 0.0)
	add_child(vignette)
	banner_box = VBoxContainer.new()
	_place(banner_box, Control.PRESET_CENTER_TOP, -520, 180, 520, 340)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_box)
	banner_t = _lbl(banner_box, "", 24, C_GOLD)
	banner_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_s = _lbl(banner_box, "", 56, C_TEXT, true)
	banner_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.modulate.a = 0.0
	fade = ColorRect.new()
	fade.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	fade.color = Color(0, 0, 0, 0)
	fade.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(fade)

func banner(title: String, sub: String) -> void:
	banner_t.text = title
	banner_s.text = sub
	var tw := create_tween()
	tw.tween_property(banner_box, "modulate:a", 1.0, 0.6)
	tw.tween_interval(3.0)
	tw.tween_property(banner_box, "modulate:a", 0.0, 1.0)

func hit_marker() -> void:
	hitmark.modulate.a = 1.0
	create_tween().tween_property(hitmark, "modulate:a", 0.0, 0.4)

func damage_flash() -> void:
	vignette.color.a = 0.32
	create_tween().tween_property(vignette, "color:a", 0.0, 0.7)

func fade_flash() -> void:
	fade.color.a = 1.0
	create_tween().tween_property(fade, "color:a", 0.0, 1.6)

func death_screen() -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 1.0, 1.5)
	tw.tween_callback(func():
		banner("ÖLDÜN", "Kampta uyandın")
		Game.player.respawn(Game.world.locations.spots["player_start"]))
	tw.tween_property(fade, "color:a", 0.0, 2.0)

func chapter_end(_honor: int) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.85, 1.5)
	tw.tween_callback(func(): banner("BÖLÜM 1 TAMAMLANDI", "Onur: %s" % Game.honor_title()))
	tw.tween_interval(5.0)
	tw.tween_property(fade, "color:a", 0.0, 2.0)

# ================================================================== Diyalog
func _build_dialog() -> void:
	dialog_layer = Control.new()
	dialog_layer.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	dialog_layer.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(dialog_layer)
	var vb := VBoxContainer.new()
	_place(vb, Control.PRESET_BOTTOM_WIDE, 0, -460, 0, -40)
	vb.alignment = BoxContainer.ALIGNMENT_END
	vb.mouse_filter = Control.MOUSE_FILTER_IGNORE
	dialog_layer.add_child(vb)
	var cc := CenterContainer.new()
	cc.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vb.add_child(cc)
	dialog_panel = PanelContainer.new()
	dialog_panel.theme = theme_main
	dialog_panel.custom_minimum_size = Vector2(1000, 0)
	cc.add_child(dialog_panel)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(v)
	dialog_name = _lbl(v, "", 28, C_GOLD, true)
	dialog_text = RichTextLabel.new()
	dialog_text.fit_content = true
	dialog_text.bbcode_enabled = true
	dialog_text.theme = theme_main
	dialog_text.custom_minimum_size = Vector2(960, 0)
	dialog_text.add_theme_font_size_override("normal_font_size", 23)
	dialog_text.add_theme_font_size_override("bold_font_size", 21)
	v.add_child(dialog_text)
	dialog_choices = VBoxContainer.new()
	dialog_choices.add_theme_constant_override("separation", 6)
	v.add_child(dialog_choices)
	dialog_panel.visible = false

## choices: [[metin, Callable], ...]
func dialog(speaker: String, text: String, choices: Array) -> void:
	_open_ui()
	dialog_panel.visible = true
	dialog_name.text = speaker
	dialog_text.text = text
	dialog_text.visible_ratio = 0.0
	create_tween().tween_property(dialog_text, "visible_ratio", 1.0, clampf(text.length() / 90.0, 0.3, 2.0))
	for c in dialog_choices.get_children():
		dialog_choices.remove_child(c)
		c.queue_free()
	var i := 1
	for ch in choices:
		var cb: Callable = ch[1]
		var b := _btn(dialog_choices, "%d.  %s" % [i, ch[0]], func():
			dialog_panel.visible = false
			_close_ui()
			cb.call(), 20)
		b.alignment = HORIZONTAL_ALIGNMENT_LEFT
		i += 1
	await get_tree().process_frame
	if dialog_choices.get_child_count() > 0:
		(dialog_choices.get_child(0) as Button).grab_focus()

func show_choices(title: String, text: String, opts: Array) -> void:
	dialog(title, text, opts)

# ================================================================== Envanter
func _build_inventory() -> void:
	var arr := _center_panel(Vector2(1060, 0), 0.45)
	inv_layer = arr[0]
	inv_panel = arr[1]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 12)
	inv_panel.add_child(v)
	var head := HBoxContainer.new()
	v.add_child(head)
	var t := _lbl(head, "Heybe", 36, C_GOLD, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inv_money = _lbl(head, "", 22, Color(0.92, 0.84, 0.46))
	var line := ColorRect.new(); line.color = Color(C_BORDER, 0.7); line.custom_minimum_size = Vector2(0, 2); v.add_child(line)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 20)
	v.add_child(h)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(650, 440)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	h.add_child(sc)
	inv_grid = GridContainer.new()
	inv_grid.columns = 5
	inv_grid.add_theme_constant_override("h_separation", 10)
	inv_grid.add_theme_constant_override("v_separation", 10)
	sc.add_child(inv_grid)
	var right := PanelContainer.new()
	right.add_theme_stylebox_override("panel", _sb(C_BG2, Color(C_BORDER, 0.5), 1, 4, 16))
	right.custom_minimum_size = Vector2(330, 440)
	h.add_child(right)
	var rv := VBoxContainer.new()
	rv.add_theme_constant_override("separation", 10)
	right.add_child(rv)
	inv_icon = TextureRect.new()
	inv_icon.custom_minimum_size = Vector2(0, 128)
	inv_icon.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	inv_icon.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	rv.add_child(inv_icon)
	inv_name = _lbl(rv, "Bir eşya seç", 24, C_GOLD)
	inv_name.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	inv_name.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_desc = _lbl(rv, "", 18, C_TEXT)
	inv_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_desc.size_flags_vertical = Control.SIZE_EXPAND_FILL
	inv_use = _btn(rv, "Kullan", func():
		if _inv_sel != "":
			Game.use_item(_inv_sel)
			_refresh_inventory())
	inv_use.visible = false
	var ks := _lbl(rv, "Kısayollar: 1 yemek • 2 matara • 3 bandaj • 4 kahve", 15, C_DIM)
	ks.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var foot := HBoxContainer.new()
	foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	_btn(foot, "Kapat  (Tab)", func(): toggle_inventory(), 18)

func _item_card(id: String, count: int, on_click: Callable, price_txt := "") -> Button:
	var b := Button.new()
	b.custom_minimum_size = Vector2(118, 134)
	b.theme = theme_main
	b.add_theme_stylebox_override("normal", _sb(Color(0.16, 0.11, 0.08, 0.95), Color(C_BORDER, 0.5), 1, 4, 6))
	b.add_theme_stylebox_override("hover", _sb(Color(0.3, 0.17, 0.09, 0.98), C_ACCENT, 2, 4, 6))
	b.add_theme_stylebox_override("focus", _sb(Color(0.3, 0.17, 0.09, 0.98), C_ACCENT, 2, 4, 6))
	b.add_theme_stylebox_override("pressed", _sb(Color(0.4, 0.2, 0.1, 0.98), C_ACCENT, 2, 4, 6))
	b.pressed.connect(func():
		Audio.play("click", -10.0)
		on_click.call())
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	v.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	b.add_child(v)
	var ic := TextureRect.new()
	ic.texture = _icon(id)
	ic.custom_minimum_size = Vector2(0, 70)
	ic.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	ic.stretch_mode = TextureRect.STRETCH_KEEP_ASPECT_CENTERED
	ic.mouse_filter = Control.MOUSE_FILTER_IGNORE
	v.add_child(ic)
	var nm := _lbl(v, Game.ITEMS[id].ad, 14, C_TEXT)
	nm.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	nm.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	nm.mouse_filter = Control.MOUSE_FILTER_IGNORE
	var bottom_txt := price_txt if price_txt != "" else ("×%d" % count if count > 0 else "")
	if bottom_txt != "":
		var c := _lbl(v, bottom_txt, 15, C_GOLD)
		c.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
		c.mouse_filter = Control.MOUSE_FILTER_IGNORE
	return b

func _on_inventory_changed() -> void:
	if inv_layer and inv_layer.visible:
		_refresh_inventory()

func _refresh_inventory() -> void:
	for c in inv_grid.get_children():
		inv_grid.remove_child(c)
		c.queue_free()
	inv_money.text = "$%d   •   Onur: %s" % [Game.money, Game.honor_title()]
	var keys := Game.inventory.keys()
	keys.sort()
	for id in keys:
		var item_id: String = id
		inv_grid.add_child(_item_card(item_id, Game.inventory[id], func(): _select_item(item_id)))
	if _inv_sel != "" and not Game.has_item(_inv_sel):
		_inv_sel = ""
	_select_item(_inv_sel)

func _select_item(id: String) -> void:
	_inv_sel = id
	if id == "":
		inv_icon.texture = null
		inv_name.text = "Bir eşya seç"
		inv_desc.text = "Hayatta kalma kitin burada. Eşyaya tıkla, ayrıntısını gör."
		inv_use.visible = false
		return
	var info: Dictionary = Game.ITEMS[id]
	inv_icon.texture = _icon(id)
	inv_name.text = "%s  ×%d" % [info.ad, Game.count(id)]
	inv_desc.text = info.acik
	inv_use.visible = info.has("kullan")

func toggle_inventory() -> void:
	if inv_layer.visible:
		inv_layer.visible = false
		_close_ui()
	elif not Game.ui_open:
		_refresh_inventory()
		inv_layer.visible = true
		_open_ui()

# ================================================================== Dükkân
func _build_shop() -> void:
	var arr := _center_panel(Vector2(1100, 0), 0.45)
	shop_layer = arr[0]
	shop_panel = arr[1]

func open_shop(title: String, sells: Array, buys: Dictionary) -> void:
	for c in shop_panel.get_children():
		shop_panel.remove_child(c)
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	shop_panel.add_child(v)
	var head := HBoxContainer.new(); v.add_child(head)
	var t := _lbl(head, title, 36, C_GOLD, true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ml := _lbl(head, "Paran: $%d" % Game.money, 24, Color(0.92, 0.84, 0.46))
	var line := ColorRect.new(); line.color = Color(C_BORDER, 0.7); line.custom_minimum_size = Vector2(0, 2); v.add_child(line)
	_lbl(v, "Satın al  (tıkla)", 20, C_DIM)
	var g := GridContainer.new()
	g.columns = 8
	g.add_theme_constant_override("h_separation", 8)
	g.add_theme_constant_override("v_separation", 8)
	v.add_child(g)
	for id in sells:
		var info: Dictionary = Game.ITEMS[id]
		var bulk: bool = id in ["mermi", "tufek_mermisi", "sacma", "ok", "solucan"]
		var price: int = maxi(1, int(round(info.fiyat * (5 if bulk else 1) * Game.price_mod())))
		var qty := 6 if bulk else 1
		var item_id: String = id
		g.add_child(_item_card(item_id, 0, func(): _buy(item_id, price, qty, ml), "$%d%s" % [price, " (6)" if qty > 1 else ""]))
	if not buys.is_empty():
		_lbl(v, "Sat  (tıkla)", 20, C_DIM)
		var g2 := GridContainer.new()
		g2.columns = 8
		g2.add_theme_constant_override("h_separation", 8)
		v.add_child(g2)
		for id in buys:
			var price2: int = maxi(1, int(round(buys[id] / Game.price_mod())))
			var item_id: String = id
			g2.add_child(_item_card(item_id, 0, func(): _sell(item_id, price2, ml), "+$%d" % price2))
	var foot := HBoxContainer.new(); foot.alignment = BoxContainer.ALIGNMENT_END; v.add_child(foot)
	_btn(foot, "Ayrıl  (Esc)", func(): close_shop(), 18)
	shop_layer.visible = true
	_open_ui()

func _buy(item_id: String, price: int, qty: int, ml: Label) -> void:
	if Game.money >= price:
		Game.add_money(-price)
		Game.add_item(item_id, qty)
		Story.on_event("bought", {"id": item_id})
		ml.text = "Paran: $%d" % Game.money
	else:
		Game.notify.emit("Yeterli paran yok", "warn")

func _sell(item_id: String, price: int, ml: Label) -> void:
	if Game.remove_item(item_id):
		Game.add_money(price)
		ml.text = "Paran: $%d" % Game.money
	else:
		Game.notify.emit("Satacak %s yok" % Game.ITEMS[item_id].ad, "warn")

func close_shop() -> void:
	shop_layer.visible = false
	_close_ui()

# ================================================================== Harita
func _build_map_panel() -> void:
	var arr := _center_panel(Vector2(780, 0), 0.6)
	map_panel = arr[0]
	var p: PanelContainer = arr[1]
	var v := VBoxContainer.new(); p.add_child(v)
	var t := _lbl(v, "Kızıl Vadi Bölgesi — 1899", 26, C_GOLD, true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	map_tex = TextureRect.new()
	map_tex.custom_minimum_size = Vector2(740, 740)
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	v.add_child(map_tex)
	map_overlay = MapOverlay.new()
	map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_tex.add_child(map_overlay)

func build_map(img: Image) -> void:
	map_tex.texture = ImageTexture.create_from_image(img)
	map_overlay.font = font_bold

func toggle_map() -> void:
	if map_panel.visible:
		map_panel.visible = false
		_close_ui()
	elif not Game.ui_open:
		map_panel.visible = true
		_open_ui()

# ================================================================== Duraklatma / ayarlar
func _build_pause() -> void:
	var arr := _center_panel(Vector2(460, 0), 0.55)
	pause_panel = arr[0]
	var p: PanelContainer = arr[1]
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	p.add_child(v)
	_title_row(v, "Duraklatıldı")
	var specs := [["Devam", func(): toggle_pause()], ["Kaydet", func(): panels.slots(true)],
		["Yükle", func(): panels.slots(false)], ["Günlük", func(): toggle_pause(); panels.journal()], ["Ayarlar", func(): _show_settings()],
		["Kontroller", func(): _pause_controls()], ["Ana menüye dön", func(): _to_main_menu()],
		["Masaüstüne çık", func(): get_tree().quit()]]
	for spec in specs:
		var b := _btn(v, spec[0], spec[1], 22)
		b.custom_minimum_size = Vector2(420, 48)

func _pause_load() -> void:
	toggle_pause()
	Game.load_game()

func _pause_controls() -> void:
	toggle_pause()
	dialog("Kontroller", _controls_text(), [["Tamam", func(): pass]])

func _to_main_menu() -> void:
	get_tree().paused = false
	Game.playing = false
	Game.ui_open = false
	Game.in_menu = true
	get_tree().reload_current_scene()

func toggle_pause() -> void:
	if pause_panel.visible:
		pause_panel.visible = false
		settings_layer.visible = false
		get_tree().paused = false
		_close_ui()
	else:
		pause_panel.visible = true
		get_tree().paused = true
		_open_ui()

func _build_settings() -> void:
	var arr := _center_panel(Vector2(680, 0), 0.4)
	settings_layer = arr[0]
	settings_panel = arr[1]
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 14); settings_panel.add_child(v)
	_title_row(v, "Ayarlar")
	var q := OptionButton.new()
	q.theme = theme_main
	q.custom_minimum_size = Vector2(340, 40)
	for n in ["Düşük (en akıcı)", "Orta (önerilen)", "Yüksek", "Ultra", "Sinematik"]:
		q.add_item(n)
	q.selected = int(Game.settings.kalite)
	q.item_selected.connect(func(i):
		Game.settings.kalite = i
		Game.save_settings()
		Game.notify.emit("Grafik kalitesi oyunu yeniden açınca uygulanır", "info"))
	_row(v, "Grafik kalitesi", q)
	var ms := HSlider.new(); ms.min_value = 0.05; ms.max_value = 0.8; ms.step = 0.01; ms.value = float(Game.settings.fare_hassasiyeti)
	ms.theme = theme_main; ms.custom_minimum_size = Vector2(340, 28)
	ms.value_changed.connect(func(x): Game.settings.fare_hassasiyeti = x; Game.save_settings())
	_row(v, "Fare hassasiyeti", ms)
	var vs := HSlider.new(); vs.min_value = 0.0; vs.max_value = 1.0; vs.step = 0.01; vs.value = float(Game.settings.ses)
	vs.theme = theme_main; vs.custom_minimum_size = Vector2(340, 28)
	vs.value_changed.connect(func(x): _set_volume(x))
	_row(v, "Ses", vs)
	var fs := HSlider.new(); fs.min_value = 55; fs.max_value = 95; fs.step = 1; fs.value = float(Game.settings.fov)
	fs.theme = theme_main; fs.custom_minimum_size = Vector2(340, 28)
	fs.value_changed.connect(func(x): Game.settings.fov = x; Game.save_settings())
	_row(v, "Görüş açısı", fs)
	var vsync := CheckButton.new()
	vsync.button_pressed = bool(Game.settings.get("vsync", true))
	vsync.toggled.connect(func(on): _set_vsync(on))
	_row(v, "Dikey senkron (VSync)", vsync)
	var foot := HBoxContainer.new(); foot.alignment = BoxContainer.ALIGNMENT_END; v.add_child(foot)
	_btn(foot, "Kapat", func(): settings_layer.visible = false, 18)

func _set_volume(x: float) -> void:
	Game.settings.ses = x
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.0001)))
	Game.save_settings()

func _set_vsync(on: bool) -> void:
	Game.settings.vsync = on
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if on else DisplayServer.VSYNC_DISABLED)
	Game.save_settings()

func _show_settings() -> void:
	settings_layer.visible = true
	move_child(settings_layer, get_child_count() - 1)

func _row(parent: Node, label: String, ctrl: Control) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _lbl(h, label, 20)
	l.custom_minimum_size = Vector2(270, 0)
	h.add_child(ctrl)

# ================================================================== Girdi
func _open_ui() -> void:
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_ui() -> void:
	Game.ui_open = dialog_panel.visible or inv_layer.visible or shop_layer.visible or map_panel.visible or pause_panel.visible or panels.any_open()
	if not Game.ui_open and Game.playing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if intro_layer.visible:
		if (e is InputEventKey and e.pressed and (e.physical_keycode in [KEY_SPACE, KEY_ENTER, KEY_ESCAPE])) or (e is InputEventMouseButton and e.pressed):
			_intro_skip = true
			get_viewport().set_input_as_handled()
		return
	if main_menu.visible and e.is_action_pressed("pause"):
		if settings_layer.visible: settings_layer.visible = false
		elif menu_sub.visible: menu_sub.visible = false
		get_viewport().set_input_as_handled()
		return
	if e is InputEventKey and e.pressed and not e.echo and e.physical_keycode == KEY_F3:
		fps_lbl.visible = not fps_lbl.visible
	if not Game.playing:
		return
	if e.is_action_pressed("pause"):
		if settings_layer.visible:
			settings_layer.visible = false
		elif inv_layer.visible: toggle_inventory()
		elif map_panel.visible: toggle_map()
		elif shop_layer.visible: close_shop()
		elif panels.close_top(): pass
		elif dialog_panel.visible:
			pass
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("inventory") and not pause_panel.visible and not dialog_panel.visible and not shop_layer.visible:
		toggle_inventory()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("map") and not pause_panel.visible and not dialog_panel.visible and not shop_layer.visible:
		toggle_map()
	elif e.is_action_pressed("journal") and not pause_panel.visible and not dialog_panel.visible and not shop_layer.visible:
		panels.journal()
	elif e.is_action_pressed("craft") and not pause_panel.visible and not dialog_panel.visible and not shop_layer.visible:
		panels.crafting()
	elif e.is_action_pressed("quicksave"):
		Game.save_game(0)
	elif e.is_action_pressed("quickload"):
		Game.load_game(0)
	elif e is InputEventMouseButton and e.pressed and Game.playing and not Game.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif dialog_panel.visible and e is InputEventKey and e.pressed:
		var k: int = e.physical_keycode - KEY_1
		var live := []
		for c in dialog_choices.get_children():
			if not c.is_queued_for_deletion(): live.append(c)
		if k >= 0 and k < live.size():
			(live[k] as Button).pressed.emit()

# ================================================================== İç sınıflar
class Compass extends Control:
	var yaw := 0.0
	var target: Variant = null
	var player_pos := Vector3.ZERO
	func _draw() -> void:
		var w := size.x
		var bg := StyleBoxFlat.new()
		bg.bg_color = Color(0.06, 0.04, 0.03, 0.55)
		bg.set_corner_radius_all(4)
		draw_style_box(bg, Rect2(0, 6, w, 30))
		var f := get_theme_default_font()
		var dirs := {"K": 0.0, "KD": PI * 0.25, "D": PI * 0.5, "GD": PI * 0.75, "G": PI, "GB": PI * 1.25, "B": PI * 1.5, "KB": PI * 1.75}
		var heading := fposmod(-yaw, TAU)
		for tick in 72:
			var a := tick * TAU / 72.0
			var d := wrapf(a - heading, -PI, PI)
			if absf(d) < PI * 0.5:
				var x := w * 0.5 + d / (PI * 0.5) * w * 0.5
				draw_line(Vector2(x, 30), Vector2(x, 34), Color(1, 1, 1, 0.25), 1)
		for k in dirs:
			var a: float = dirs[k]
			var d := wrapf(a - heading, -PI, PI)
			if absf(d) < PI * 0.5:
				var x := w * 0.5 + d / (PI * 0.5) * w * 0.5
				var big := String(k).length() == 1
				var col := Color(0.96, 0.86, 0.66) if big else Color(0.72, 0.64, 0.52)
				var fs := 19 if big else 14
				var tw := f.get_string_size(k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs).x
				draw_string(f, Vector2(x - tw * 0.5, 28), k, HORIZONTAL_ALIGNMENT_LEFT, -1, fs, col)
		if target != null:
			var to := Vector2(target.x - player_pos.x, target.z - player_pos.z)
			var a2 := atan2(to.x, -to.y)
			var d2 := wrapf(a2 - heading, -PI, PI)
			var x2 := w * 0.5 + clampf(d2 / (PI * 0.5), -1.0, 1.0) * w * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x2, 38), Vector2(x2 - 8, 47), Vector2(x2 + 8, 47)]), Color(1.0, 0.72, 0.28))
		draw_line(Vector2(w * 0.5, 4), Vector2(w * 0.5, 10), Color(1, 1, 1, 0.85), 2)

class MapOverlay extends Control:
	var font: Font
	func _draw() -> void:
		if Game.world == null or Game.player == null: return
		var s := size.x
		var sp: Dictionary = Game.world.locations.spots
		var f: Font = font if font else get_theme_default_font()
		for item in [["camp", "Kamp"], ["town", "Dust Hollow"], ["bandit", "Kızıl Kanyon"], ["ranch", "Terk Edilmiş Çiftlik"]]:
			var m := _to_map(sp[item[0]], s)
			draw_circle(m, 7, Color(0.2, 0.1, 0.05))
			draw_circle(m, 5, Color(0.95, 0.85, 0.6))
			draw_string_outline(f, m + Vector2(10, 6), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, 4, Color(0.95, 0.9, 0.8))
			draw_string(f, m + Vector2(10, 6), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 18, Color(0.2, 0.1, 0.05))
		var tg = Story.target()
		if tg != null:
			draw_arc(_to_map(tg, s), 11, 0, TAU, 24, Color(0.9, 0.35, 0.1), 3)
		var pm := _to_map(Game.player.global_position, s)
		var yaw: float = Game.player.yaw
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var side := Vector2(fwd.y, -fwd.x)
		draw_colored_polygon(PackedVector2Array([pm + fwd * 12, pm - fwd * 6 + side * 7, pm - fwd * 6 - side * 7]), Color(0.85, 0.15, 0.1))
	func _to_map(p: Vector3, s: float) -> Vector2:
		return Vector2((p.x + 512.0) / 1024.0 * s, (p.z + 512.0) / 1024.0 * s)
