class_name HUD
extends CanvasLayer
## Tüm arayüz: yükleme ekranı, ana menü, HUD, diyalog, envanter, dükkân, harita, duraklatma, ayarlar.

const C_BG := Color(0.09, 0.065, 0.045, 0.88)
const C_BORDER := Color(0.55, 0.4, 0.24)
const C_TEXT := Color(0.93, 0.87, 0.74)
const C_DIM := Color(0.7, 0.63, 0.52)
const C_RED := Color(0.75, 0.16, 0.12)

var theme_main: Theme
var font_body: FontFile
var font_title: FontFile

var loading: Control
var loading_bar: ProgressBar
var loading_lbl: Label
var main_menu: Control
var hud_root: Control
var bars := {}
var quest_title: Label
var quest_step: Label
var quest_dist: Label
var clock_lbl: Label
var money_lbl: Label
var honor_lbl: Label
var ammo_lbl: Label
var prompt_lbl: Label
var crosshair: Control
var notif_box: VBoxContainer
var banner_box: Control
var banner_t: Label
var banner_s: Label
var vignette: ColorRect
var fade: ColorRect
var compass: Control
var hitmark: Label
var dialog_panel: PanelContainer
var dialog_name: Label
var dialog_text: RichTextLabel
var dialog_choices: VBoxContainer
var inv_panel: PanelContainer
var inv_list: VBoxContainer
var inv_desc: Label
var shop_panel: PanelContainer
var map_panel: Control
var map_tex: TextureRect
var map_overlay: Control
var pause_panel: Control
var settings_panel: PanelContainer
var asset_lbl: Label
var _dialog_open := false

func _init() -> void:
	layer = 10
	process_mode = Node.PROCESS_MODE_ALWAYS

func _ready() -> void:
	_make_theme()
	_build_loading()
	_build_hud()
	_build_dialog()
	_build_inventory()
	_build_shop()
	_build_map_panel()
	_build_pause()
	_build_settings()
	_build_main_menu()
	_build_overlays()
	Game.notify.connect(_on_notify)
	Game.stats_changed.connect(_refresh_stats)
	Game.money_changed.connect(_refresh_stats)
	Game.honor_changed.connect(_refresh_stats)
	Game.inventory_changed.connect(_refresh_inventory)
	Game.quest_changed.connect(_refresh_quest)
	show_hud(false)

# ------------------------------------------------------------------ Tema
func _make_theme() -> void:
	font_body = load("res://assets/fonts/OldStandard-Regular.ttf")
	var bold: FontFile = load("res://assets/fonts/OldStandard-Bold.ttf")
	font_title = load("res://assets/fonts/Rye-Regular.ttf")
	if font_title:
		font_title = font_title.duplicate()
		font_title.fallbacks = [bold]
	theme_main = Theme.new()
	theme_main.default_font = font_body
	theme_main.default_font_size = 20
	var panel := StyleBoxFlat.new()
	panel.bg_color = C_BG
	panel.border_color = C_BORDER
	panel.set_border_width_all(2)
	panel.set_corner_radius_all(4)
	panel.set_content_margin_all(14)
	panel.shadow_color = Color(0, 0, 0, 0.45)
	panel.shadow_size = 10
	theme_main.set_stylebox("panel", "PanelContainer", panel)
	theme_main.set_color("font_color", "Label", C_TEXT)
	theme_main.set_color("font_shadow_color", "Label", Color(0, 0, 0, 0.7))
	theme_main.set_constant("shadow_offset_x", "Label", 1)
	theme_main.set_constant("shadow_offset_y", "Label", 2)
	var bn := StyleBoxFlat.new()
	bn.bg_color = Color(0.2, 0.14, 0.09, 0.92)
	bn.border_color = C_BORDER
	bn.set_border_width_all(1)
	bn.set_corner_radius_all(3)
	bn.set_content_margin_all(10)
	var bh := bn.duplicate()
	bh.bg_color = Color(0.45, 0.22, 0.12, 0.95)
	bh.border_color = Color(0.9, 0.7, 0.4)
	var bp := bh.duplicate()
	bp.bg_color = Color(0.6, 0.28, 0.14)
	for t in ["Button", "OptionButton"]:
		theme_main.set_stylebox("normal", t, bn)
		theme_main.set_stylebox("hover", t, bh)
		theme_main.set_stylebox("focus", t, bh)
		theme_main.set_stylebox("pressed", t, bp)
		theme_main.set_color("font_color", t, C_TEXT)
		theme_main.set_color("font_hover_color", t, Color(1, 0.95, 0.85))
	theme_main.set_color("default_color", "RichTextLabel", C_TEXT)
	var bg_bar := StyleBoxFlat.new()
	bg_bar.bg_color = Color(0, 0, 0, 0.55)
	bg_bar.set_corner_radius_all(2)
	theme_main.set_stylebox("background", "ProgressBar", bg_bar)

func _panel(parent: Node) -> PanelContainer:
	var p := PanelContainer.new()
	p.theme = theme_main
	parent.add_child(p)
	return p

func _lbl(parent: Node, txt: String, size := 20, col := C_TEXT, title := false) -> Label:
	var l := Label.new()
	l.text = txt
	l.add_theme_font_size_override("font_size", size)
	l.add_theme_color_override("font_color", col)
	if title and font_title:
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

func _full(c: Control) -> void:
	c.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)

# ------------------------------------------------------------------ Yükleme
func _build_loading() -> void:
	loading = ColorRect.new()
	(loading as ColorRect).color = Color(0.06, 0.04, 0.03)
	_full(loading)
	add_child(loading)
	var v := VBoxContainer.new()
	v.set_anchors_and_offsets_preset(Control.PRESET_CENTER)
	v.custom_minimum_size = Vector2(700, 200)
	v.position = Vector2(-350, -80)
	v.alignment = BoxContainer.ALIGNMENT_CENTER
	loading.add_child(v)
	var t := _lbl(v, "KIZIL VADİ", 72, Color(0.85, 0.35, 0.18), true)
	t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_lbl = _lbl(v, "", 20, C_DIM)
	loading_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	loading_bar = ProgressBar.new()
	loading_bar.theme = theme_main
	loading_bar.custom_minimum_size = Vector2(700, 10)
	loading_bar.show_percentage = false
	var fill := StyleBoxFlat.new(); fill.bg_color = Color(0.75, 0.32, 0.15)
	loading_bar.add_theme_stylebox_override("fill", fill)
	v.add_child(loading_bar)

func show_loading(msg: String) -> void:
	loading.visible = true
	loading_lbl.text = msg

func set_loading(msg: String, p: float) -> void:
	loading_lbl.text = msg
	loading_bar.value = p * 100.0

func hide_loading() -> void:
	var tw := create_tween()
	tw.tween_property(loading, "modulate:a", 0.0, 0.8)
	tw.tween_callback(func(): loading.visible = false)

# ------------------------------------------------------------------ Ana menü
func _build_main_menu() -> void:
	main_menu = Control.new()
	_full(main_menu)
	main_menu.visible = false
	add_child(main_menu)
	var grad := TextureRect.new()
	var gt := GradientTexture2D.new()
	var g := Gradient.new()
	g.set_color(0, Color(0.05, 0.03, 0.02, 0.92)); g.set_color(1, Color(0.05, 0.03, 0.02, 0.0))
	gt.gradient = g; gt.fill_from = Vector2(0, 0); gt.fill_to = Vector2(1, 0)
	grad.texture = gt
	grad.stretch_mode = TextureRect.STRETCH_SCALE
	grad.set_anchors_and_offsets_preset(Control.PRESET_LEFT_WIDE)
	grad.custom_minimum_size = Vector2(820, 0)
	grad.size = Vector2(820, 900)
	main_menu.add_child(grad)
	var v := VBoxContainer.new()
	v.position = Vector2(90, 150)
	v.custom_minimum_size = Vector2(460, 0)
	v.add_theme_constant_override("separation", 12)
	main_menu.add_child(v)
	_lbl(v, "KIZIL VADİ", 96, Color(0.88, 0.38, 0.18), true)
	_lbl(v, "Bölüm 1 — Kül ve Toz", 28, C_DIM)
	var sp := Control.new(); sp.custom_minimum_size = Vector2(0, 30); v.add_child(sp)
	_btn(v, "Yeni Oyun", func(): Game.world.start_new_game(), 26)
	var cont := _btn(v, "Devam Et", func(): Game.world.continue_game(), 26)
	cont.disabled = not Game.has_save()
	_btn(v, "Ayarlar", func(): settings_panel.visible = true, 26)
	_btn(v, "Çıkış", func(): get_tree().quit(), 26)
	asset_lbl = _lbl(main_menu, "", 16, C_DIM)
	asset_lbl.position = Vector2(90, 800)
	var c := _lbl(main_menu, "WASD hareket • Shift koş • Sağ tık nişan • Sol tık ateş • E etkileşim • H atı çağır • Tab envanter • M harita • 1-4 hızlı kullanım • Esc menü", 15, C_DIM)
	c.position = Vector2(90, 830)

func show_main_menu() -> void:
	main_menu.visible = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE
	var t := AssetDB.ph_texture_count
	var m := AssetDB.ph_model_count
	if t == 0 and m == 0:
		asset_lbl.text = "⚠ Poly Haven assetleri yüklü değil: tools/ASSETLERI_INDIR.bat dosyasını çalıştır, sonra Godot'yu yeniden aç."
		asset_lbl.add_theme_color_override("font_color", Color(1.0, 0.7, 0.35))
	else:
		asset_lbl.text = "Poly Haven: %d/%d doku seti, %d model yüklü" % [t, AssetDB.TEXTURES.size(), m]

func hide_main_menu() -> void:
	main_menu.visible = false

# ------------------------------------------------------------------ HUD
func _build_hud() -> void:
	hud_root = Control.new()
	_full(hud_root)
	hud_root.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(hud_root)
	# durum çubukları (sol alt)
	var sb := VBoxContainer.new()
	sb.position = Vector2(28, -210)
	sb.set_anchors_preset(Control.PRESET_BOTTOM_LEFT)
	sb.add_theme_constant_override("separation", 6)
	hud_root.add_child(sb)
	for spec in [["health", "Sağlık", Color(0.78, 0.18, 0.14)], ["hunger", "Tokluk", Color(0.82, 0.55, 0.2)],
			["thirst", "Su", Color(0.3, 0.58, 0.8)], ["stamina", "Enerji", Color(0.85, 0.82, 0.55)], ["warmth", "Isı", Color(0.9, 0.45, 0.25)]]:
		var row := HBoxContainer.new()
		row.add_theme_constant_override("separation", 10)
		sb.add_child(row)
		var l := _lbl(row, spec[1], 17, C_TEXT)
		l.custom_minimum_size = Vector2(64, 0)
		var pb := ProgressBar.new()
		pb.theme = theme_main
		pb.custom_minimum_size = Vector2(220, 12)
		pb.size_flags_vertical = Control.SIZE_SHRINK_CENTER
		pb.show_percentage = false
		var f := StyleBoxFlat.new(); f.bg_color = spec[2]; f.set_corner_radius_all(2)
		pb.add_theme_stylebox_override("fill", f)
		row.add_child(pb)
		bars[spec[0]] = pb
	# görev kutusu (sol üst)
	var qp := VBoxContainer.new()
	qp.position = Vector2(30, 26)
	hud_root.add_child(qp)
	quest_title = _lbl(qp, "", 26, Color(0.95, 0.72, 0.4), true)
	quest_step = _lbl(qp, "", 19, C_TEXT)
	quest_step.custom_minimum_size = Vector2(480, 0)
	quest_step.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	quest_dist = _lbl(qp, "", 16, C_DIM)
	# sağ üst
	var rt := VBoxContainer.new()
	rt.set_anchors_preset(Control.PRESET_TOP_RIGHT)
	rt.position = Vector2(-300, 24)
	rt.custom_minimum_size = Vector2(270, 0)
	hud_root.add_child(rt)
	clock_lbl = _lbl(rt, "", 20); clock_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	money_lbl = _lbl(rt, "", 24, Color(0.9, 0.82, 0.45)); money_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	honor_lbl = _lbl(rt, "", 17); honor_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# mühimmat (sağ alt)
	ammo_lbl = _lbl(hud_root, "", 22)
	ammo_lbl.set_anchors_preset(Control.PRESET_BOTTOM_RIGHT)
	ammo_lbl.position = Vector2(-260, -70)
	ammo_lbl.custom_minimum_size = Vector2(230, 0)
	ammo_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_RIGHT
	# etkileşim metni
	prompt_lbl = _lbl(hud_root, "", 22, Color(1, 0.94, 0.8))
	prompt_lbl.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	prompt_lbl.position = Vector2(-300, -140)
	prompt_lbl.custom_minimum_size = Vector2(600, 0)
	prompt_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	# nişangâh
	crosshair = Control.new()
	crosshair.set_anchors_preset(Control.PRESET_CENTER)
	hud_root.add_child(crosshair)
	var dot := ColorRect.new(); dot.color = Color(1, 1, 1, 0.85); dot.size = Vector2(4, 4); dot.position = Vector2(-2, -2)
	crosshair.add_child(dot)
	for d in [Vector2(10, 0), Vector2(-16, 0), Vector2(0, 10), Vector2(0, -16)]:
		var r := ColorRect.new(); r.color = Color(1, 1, 1, 0.6)
		r.size = Vector2(6, 2) if d.y == 0 else Vector2(2, 6)
		r.position = d + Vector2(-1 if d.y != 0 else 0, -1 if d.y == 0 else 0)
		crosshair.add_child(r)
	hitmark = _lbl(crosshair, "✕", 26, Color(1, 0.3, 0.2))
	hitmark.position = Vector2(-9, -18)
	hitmark.modulate.a = 0.0
	# pusula
	compass = Compass.new()
	compass.set_anchors_preset(Control.PRESET_CENTER_TOP)
	compass.position = Vector2(-260, 18)
	compass.size = Vector2(520, 40)
	hud_root.add_child(compass)
	# bildirimler
	notif_box = VBoxContainer.new()
	notif_box.set_anchors_preset(Control.PRESET_CENTER_RIGHT)
	notif_box.position = Vector2(-340, -60)
	notif_box.custom_minimum_size = Vector2(310, 0)
	notif_box.alignment = BoxContainer.ALIGNMENT_END
	hud_root.add_child(notif_box)

func show_hud(v: bool) -> void:
	hud_root.visible = v

func set_prompt(t: String) -> void:
	prompt_lbl.text = t

func _process(_delta: float) -> void:
	if not hud_root.visible or Game.world == null or Game.world.sky == null:
		return
	var t: float = Game.world.sky.current_time
	clock_lbl.text = "Gün %d  •  %02d:%02d  •  %s" % [Game.day, int(t), int(fmod(t, 1.0) * 60.0), Game.world.weather.label()]
	var p := Game.player
	if p:
		crosshair.visible = p.aiming
		ammo_lbl.text = "Revolver  %d / %d" % [p.cylinder, Game.count("mermi")]
		var tg = Story.target()
		compass.yaw = p.yaw
		compass.target = tg
		compass.player_pos = p.global_position
		compass.queue_redraw()
		if tg != null:
			quest_dist.text = "%d m" % int(Vector2(tg.x, tg.z).distance_to(Vector2(p.global_position.x, p.global_position.z)))
		else:
			quest_dist.text = ""
	if map_panel.visible:
		map_overlay.queue_redraw()

func _refresh_stats() -> void:
	bars.health.value = Game.health
	bars.hunger.value = Game.hunger
	bars.thirst.value = Game.thirst
	bars.stamina.value = Game.stamina
	bars.warmth.value = Game.warmth
	money_lbl.text = "$%d" % Game.money
	honor_lbl.text = "Onur: %s (%d)" % [Game.honor_title(), Game.honor]
	for k in bars:
		var v: float = bars[k].value
		bars[k].modulate = Color(1, 1, 1) if v > 20 else Color(1, 0.6 + 0.4 * sin(Time.get_ticks_msec() * 0.01), 0.6)

func _refresh_quest() -> void:
	quest_title.text = Story.title()
	quest_step.text = "• " + Story.step_text() if Story.step_text() != "" else ""

# ------------------------------------------------------------------ Bildirim / afiş / efekt
func _on_notify(text: String, kind: String) -> void:
	var p := _panel(notif_box)
	var l := _lbl(p, text, 18, {"money": Color(0.95, 0.85, 0.4), "warn": Color(1.0, 0.6, 0.4), "honor_up": Color(0.6, 0.85, 1.0), "honor_down": Color(1.0, 0.45, 0.35)}.get(kind, C_TEXT))
	l.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	var tw := create_tween()
	tw.tween_interval(3.5)
	tw.tween_property(p, "modulate:a", 0.0, 0.6)
	tw.tween_callback(p.queue_free)
	_refresh_quest()

func _build_overlays() -> void:
	vignette = ColorRect.new()
	_full(vignette)
	vignette.mouse_filter = Control.MOUSE_FILTER_IGNORE
	vignette.color = Color(0.6, 0.0, 0.0, 0.0)
	add_child(vignette)
	banner_box = VBoxContainer.new()
	banner_box.set_anchors_preset(Control.PRESET_CENTER_TOP)
	banner_box.position = Vector2(-400, 150)
	banner_box.custom_minimum_size = Vector2(800, 0)
	banner_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	add_child(banner_box)
	banner_t = _lbl(banner_box, "", 26, Color(0.95, 0.72, 0.4))
	banner_t.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_s = _lbl(banner_box, "", 54, C_TEXT, true)
	banner_s.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	banner_box.modulate.a = 0.0
	fade = ColorRect.new()
	_full(fade)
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

func chapter_end(honor: int) -> void:
	var tw := create_tween()
	tw.tween_property(fade, "color:a", 0.85, 1.5)
	tw.tween_callback(func(): banner("BÖLÜM 1 TAMAMLANDI", "Onur: %s" % Game.honor_title()))
	tw.tween_interval(5.0)
	tw.tween_property(fade, "color:a", 0.0, 2.0)

# ------------------------------------------------------------------ Diyalog
func _build_dialog() -> void:
	dialog_panel = _panel(self)
	dialog_panel.set_anchors_preset(Control.PRESET_CENTER_BOTTOM)
	dialog_panel.position = Vector2(-470, -330)
	dialog_panel.custom_minimum_size = Vector2(940, 0)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	dialog_panel.add_child(v)
	dialog_name = _lbl(v, "", 28, Color(0.95, 0.68, 0.38), true)
	dialog_text = RichTextLabel.new()
	dialog_text.fit_content = true
	dialog_text.bbcode_enabled = true
	dialog_text.custom_minimum_size = Vector2(900, 0)
	dialog_text.add_theme_font_size_override("normal_font_size", 22)
	dialog_text.add_theme_color_override("default_color", C_TEXT)
	v.add_child(dialog_text)
	dialog_choices = VBoxContainer.new()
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
		c.queue_free()
	var i := 1
	for ch in choices:
		var cb: Callable = ch[1]
		var b := _btn(dialog_choices, "%d. %s" % [i, ch[0]], func():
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

# ------------------------------------------------------------------ Envanter
func _build_inventory() -> void:
	inv_panel = _panel(self)
	inv_panel.set_anchors_preset(Control.PRESET_CENTER)
	inv_panel.position = Vector2(-430, -300)
	inv_panel.custom_minimum_size = Vector2(860, 600)
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 18)
	inv_panel.add_child(h)
	var left := VBoxContainer.new()
	left.custom_minimum_size = Vector2(480, 0)
	h.add_child(left)
	_lbl(left, "Heybe", 34, Color(0.95, 0.68, 0.38), true)
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(480, 470)
	left.add_child(sc)
	inv_list = VBoxContainer.new()
	inv_list.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	sc.add_child(inv_list)
	var right := VBoxContainer.new()
	right.custom_minimum_size = Vector2(320, 0)
	h.add_child(right)
	_lbl(right, "Hayatta Kalma Kiti", 22, C_DIM)
	inv_desc = _lbl(right, "Bir eşyanın üstüne gel.", 19)
	inv_desc.autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	inv_desc.custom_minimum_size = Vector2(320, 0)
	var sp := Control.new(); sp.size_flags_vertical = Control.SIZE_EXPAND_FILL; right.add_child(sp)
	_lbl(right, "Kısayollar: 1 yiyecek • 2 matara • 3 bandaj/tonik • 4 kahve", 16, C_DIM).autowrap_mode = TextServer.AUTOWRAP_WORD_SMART
	_btn(right, "Kapat (Tab)", func(): toggle_inventory())
	inv_panel.visible = false

func _refresh_inventory() -> void:
	if inv_list == null: return
	for c in inv_list.get_children():
		c.queue_free()
	var keys := Game.inventory.keys()
	keys.sort()
	for id in keys:
		var info: Dictionary = Game.ITEMS[id]
		var row := HBoxContainer.new()
		inv_list.add_child(row)
		var l := _lbl(row, "%s  ×%d" % [info.ad, Game.inventory[id]], 20)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		l.mouse_filter = Control.MOUSE_FILTER_PASS
		l.mouse_entered.connect(func(): inv_desc.text = info.ad + "\n\n" + info.acik)
		if info.has("kullan"):
			var item_id: String = id
			_btn(row, "Kullan", func():
				Game.use_item(item_id)
				_refresh_inventory(), 17)
	if Story.has_method("on_event"):
		Story.on_event("inventory", {})

func toggle_inventory() -> void:
	if inv_panel.visible:
		inv_panel.visible = false
		_close_ui()
	elif not Game.ui_open:
		_refresh_inventory()
		inv_panel.visible = true
		_open_ui()

# ------------------------------------------------------------------ Dükkân
func _build_shop() -> void:
	shop_panel = _panel(self)
	shop_panel.set_anchors_preset(Control.PRESET_CENTER)
	shop_panel.position = Vector2(-430, -300)
	shop_panel.custom_minimum_size = Vector2(860, 600)
	shop_panel.visible = false

func open_shop(title: String, sells: Array, buys: Dictionary) -> void:
	for c in shop_panel.get_children():
		c.queue_free()
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 8)
	shop_panel.add_child(v)
	var head := HBoxContainer.new(); v.add_child(head)
	var t := _lbl(head, title, 34, Color(0.95, 0.68, 0.38), true)
	t.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	var ml := _lbl(head, "Paran: $%d" % Game.money, 24, Color(0.9, 0.82, 0.45))
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 30); v.add_child(h)
	var buy := VBoxContainer.new(); buy.custom_minimum_size = Vector2(400, 0); h.add_child(buy)
	_lbl(buy, "Satın al", 24, C_DIM)
	for id in sells:
		var info: Dictionary = Game.ITEMS[id]
		var price: int = info.fiyat * (5 if id == "mermi" else 1)
		var qty := 6 if id == "mermi" else 1
		var row := HBoxContainer.new(); buy.add_child(row)
		var l := _lbl(row, "%s%s  — $%d" % [info.ad, " (6'lı)" if qty > 1 else "", price], 19)
		l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		var item_id: String = id
		_btn(row, "Al", func():
			if Game.money >= price:
				Game.add_money(-price)
				Game.add_item(item_id, qty)
				Story.on_event("bought", {"id": item_id})
				ml.text = "Paran: $%d" % Game.money
			else:
				Game.notify.emit("Yeterli paran yok", "warn"), 17)
	if not buys.is_empty():
		var sell := VBoxContainer.new(); sell.custom_minimum_size = Vector2(360, 0); h.add_child(sell)
		_lbl(sell, "Sat", 24, C_DIM)
		for id in buys:
			var price2: int = buys[id]
			var row := HBoxContainer.new(); sell.add_child(row)
			var l := _lbl(row, "%s  — $%d" % [Game.ITEMS[id].ad, price2], 19)
			l.size_flags_horizontal = Control.SIZE_EXPAND_FILL
			var item_id: String = id
			_btn(row, "Sat", func():
				if Game.remove_item(item_id):
					Game.add_money(price2)
					ml.text = "Paran: $%d" % Game.money
				else:
					Game.notify.emit("Satacak %s yok" % Game.ITEMS[item_id].ad, "warn"), 17)
	_btn(v, "Ayrıl", func():
		shop_panel.visible = false
		_close_ui())
	shop_panel.visible = true
	_open_ui()

# ------------------------------------------------------------------ Harita
func _build_map_panel() -> void:
	map_panel = ColorRect.new()
	(map_panel as ColorRect).color = Color(0, 0, 0, 0.6)
	_full(map_panel)
	add_child(map_panel)
	var p := _panel(map_panel)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-380, -420)
	var v := VBoxContainer.new(); p.add_child(v)
	_lbl(v, "Kızıl Vadi Bölgesi — 1899", 26, Color(0.95, 0.68, 0.38), true)
	map_tex = TextureRect.new()
	map_tex.custom_minimum_size = Vector2(720, 720)
	map_tex.expand_mode = TextureRect.EXPAND_IGNORE_SIZE
	map_tex.stretch_mode = TextureRect.STRETCH_SCALE
	v.add_child(map_tex)
	map_overlay = MapOverlay.new()
	map_overlay.set_anchors_and_offsets_preset(Control.PRESET_FULL_RECT)
	map_tex.add_child(map_overlay)
	map_panel.visible = false

func build_map(img: Image) -> void:
	map_tex.texture = ImageTexture.create_from_image(img)
	map_overlay.font = font_body

func toggle_map() -> void:
	if map_panel.visible:
		map_panel.visible = false
		_close_ui()
	elif not Game.ui_open:
		map_panel.visible = true
		_open_ui()

# ------------------------------------------------------------------ Duraklatma / ayarlar
func _build_pause() -> void:
	pause_panel = ColorRect.new()
	(pause_panel as ColorRect).color = Color(0, 0, 0, 0.55)
	_full(pause_panel)
	add_child(pause_panel)
	var p := _panel(pause_panel)
	p.set_anchors_preset(Control.PRESET_CENTER)
	p.position = Vector2(-200, -230)
	p.custom_minimum_size = Vector2(400, 0)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 10); p.add_child(v)
	_lbl(v, "Duraklatıldı", 36, Color(0.95, 0.68, 0.38), true).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	_btn(v, "Devam", func(): toggle_pause())
	_btn(v, "Kaydet", func(): Game.save_game())
	_btn(v, "Son kaydı yükle", func():
		toggle_pause()
		Game.load_game())
	_btn(v, "Ayarlar", func(): settings_panel.visible = true)
	_btn(v, "Masaüstüne çık", func(): get_tree().quit())
	pause_panel.visible = false

func toggle_pause() -> void:
	if pause_panel.visible:
		pause_panel.visible = false
		settings_panel.visible = false
		get_tree().paused = false
		_close_ui()
	else:
		pause_panel.visible = true
		get_tree().paused = true
		_open_ui()

func _build_settings() -> void:
	settings_panel = _panel(self)
	settings_panel.set_anchors_preset(Control.PRESET_CENTER)
	settings_panel.position = Vector2(-280, -220)
	settings_panel.custom_minimum_size = Vector2(560, 0)
	var v := VBoxContainer.new(); v.add_theme_constant_override("separation", 12); settings_panel.add_child(v)
	_lbl(v, "Ayarlar", 34, Color(0.95, 0.68, 0.38), true)
	var q := OptionButton.new()
	q.theme = theme_main
	for n in ["Düşük (RX 6500 XT: akıcı)", "Orta (önerilen)", "Yüksek", "Ultra (SDFGI, SSR)"]:
		q.add_item(n)
	q.selected = int(Game.settings.kalite)
	q.item_selected.connect(func(i):
		Game.settings.kalite = i
		Game.save_settings()
		Game.notify.emit("Grafik kalitesi yeniden başlatınca uygulanır", "info"))
	_row(v, "Grafik kalitesi", q)
	var ms := HSlider.new(); ms.min_value = 0.05; ms.max_value = 0.8; ms.step = 0.01; ms.value = float(Game.settings.fare_hassasiyeti)
	ms.custom_minimum_size = Vector2(260, 24)
	ms.value_changed.connect(func(x): Game.settings.fare_hassasiyeti = x; Game.save_settings())
	_row(v, "Fare hassasiyeti", ms)
	var vs := HSlider.new(); vs.min_value = 0.0; vs.max_value = 1.0; vs.step = 0.01; vs.value = float(Game.settings.ses)
	vs.custom_minimum_size = Vector2(260, 24)
	vs.value_changed.connect(func(x):
		Game.settings.ses = x
		AudioServer.set_bus_volume_db(0, linear_to_db(maxf(x, 0.0001)))
		Game.save_settings())
	_row(v, "Ses", vs)
	var fs := HSlider.new(); fs.min_value = 55; fs.max_value = 95; fs.step = 1; fs.value = float(Game.settings.fov)
	fs.custom_minimum_size = Vector2(260, 24)
	fs.value_changed.connect(func(x): Game.settings.fov = x; Game.save_settings())
	_row(v, "Görüş açısı (FOV)", fs)
	_btn(v, "Kapat", func(): settings_panel.visible = false)
	settings_panel.visible = false

func _row(parent: Node, label: String, ctrl: Control) -> void:
	var h := HBoxContainer.new()
	parent.add_child(h)
	var l := _lbl(h, label, 20)
	l.custom_minimum_size = Vector2(220, 0)
	h.add_child(ctrl)

# ------------------------------------------------------------------ Girdi
func _open_ui() -> void:
	Game.ui_open = true
	Input.mouse_mode = Input.MOUSE_MODE_VISIBLE

func _close_ui() -> void:
	Game.ui_open = dialog_panel.visible or inv_panel.visible or shop_panel.visible or map_panel.visible or pause_panel.visible
	if not Game.ui_open and Game.playing:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED

func _unhandled_input(e: InputEvent) -> void:
	if not Game.playing:
		return
	if e.is_action_pressed("pause"):
		if settings_panel.visible:
			settings_panel.visible = false
		elif inv_panel.visible: toggle_inventory()
		elif map_panel.visible: toggle_map()
		elif shop_panel.visible:
			shop_panel.visible = false; _close_ui()
		elif dialog_panel.visible:
			pass
		else:
			toggle_pause()
		get_viewport().set_input_as_handled()
	elif e.is_action_pressed("inventory") and not pause_panel.visible:
		toggle_inventory()
	elif e.is_action_pressed("map") and not pause_panel.visible:
		toggle_map()
	elif e.is_action_pressed("quicksave"):
		Game.save_game()
	elif e.is_action_pressed("quickload"):
		Game.load_game()
	elif e is InputEventMouseButton and e.pressed and Game.playing and not Game.ui_open:
		Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	elif dialog_panel.visible and e is InputEventKey and e.pressed:
		var k: int = e.physical_keycode - KEY_1
		if k >= 0 and k < dialog_choices.get_child_count():
			(dialog_choices.get_child(k) as Button).pressed.emit()

# ================================================================== İç sınıflar
class Compass extends Control:
	var yaw := 0.0
	var target: Variant = null
	var player_pos := Vector3.ZERO
	func _draw() -> void:
		var w := size.x
		draw_rect(Rect2(0, 8, w, 26), Color(0.08, 0.06, 0.04, 0.55))
		var f := get_theme_default_font()
		var dirs := {"K": 0.0, "KD": PI * 0.25, "D": PI * 0.5, "GD": PI * 0.75, "G": PI, "GB": PI * 1.25, "B": PI * 1.5, "KB": PI * 1.75}
		var heading := fposmod(-yaw, TAU)
		for k in dirs:
			var a: float = dirs[k]
			var d := wrapf(a - heading, -PI, PI)
			if absf(d) < PI * 0.5:
				var x := w * 0.5 + d / (PI * 0.5) * w * 0.5
				var col := Color(0.95, 0.85, 0.65) if k.length() == 1 else Color(0.7, 0.62, 0.5)
				draw_string(f, Vector2(x - 8, 28), k, HORIZONTAL_ALIGNMENT_LEFT, -1, 18 if k.length() == 1 else 14, col)
		if target != null:
			var to := Vector2(target.x - player_pos.x, target.z - player_pos.z)
			var a2 := atan2(to.x, -to.y)
			var d2 := wrapf(a2 - heading, -PI, PI)
			var x2 := w * 0.5 + clampf(d2 / (PI * 0.5), -1.0, 1.0) * w * 0.5
			draw_colored_polygon(PackedVector2Array([Vector2(x2, 36), Vector2(x2 - 7, 44), Vector2(x2 + 7, 44)]), Color(1.0, 0.75, 0.3))
		draw_line(Vector2(w * 0.5, 6), Vector2(w * 0.5, 12), Color(1, 1, 1, 0.8), 2)

class MapOverlay extends Control:
	var font: Font
	func _draw() -> void:
		if Game.world == null or Game.player == null: return
		var s := size.x
		var sp: Dictionary = Game.world.locations.spots
		var to_map := func(p: Vector3) -> Vector2:
			return Vector2((p.x + 512.0) / 1024.0 * s, (p.z + 512.0) / 1024.0 * s)
		var f: Font = font if font else get_theme_default_font()
		for item in [["camp", "Kamp"], ["town", "Dust Hollow"], ["bandit", "Kızıl Kanyon"], ["ranch", "Terk Edilmiş Çiftlik"]]:
			var m: Vector2 = to_map.call(sp[item[0]])
			draw_circle(m, 6, Color(0.2, 0.1, 0.05))
			draw_circle(m, 4, Color(0.95, 0.85, 0.6))
			draw_string(f, m + Vector2(9, 5), item[1], HORIZONTAL_ALIGNMENT_LEFT, -1, 17, Color(0.15, 0.08, 0.04))
		var tg = Story.target()
		if tg != null:
			var tm: Vector2 = to_map.call(tg)
			draw_arc(tm, 10, 0, TAU, 24, Color(0.9, 0.35, 0.1), 3)
		var p: Vector3 = Game.player.global_position
		var pm: Vector2 = to_map.call(p)
		var yaw: float = Game.player.yaw
		var fwd := Vector2(-sin(yaw), -cos(yaw))
		var side := Vector2(fwd.y, -fwd.x)
		draw_colored_polygon(PackedVector2Array([pm + fwd * 11, pm - fwd * 6 + side * 6, pm - fwd * 6 - side * 6]), Color(0.85, 0.15, 0.1))
