class_name Panels
extends Node
## İkinci seviye arayüz panelleri: günlük, üretim, silah çarkı, kayıt yuvaları, at bakımı,
## ahır, silahçı, ödül panosu, blackjack, düello ve balıkçılık göstergesi.
## Her panel açılırken yeniden kurulur (her zaman güncel) ve kapanınca silinir.

var hud: HUD
var layers := {}
var stack: Array = []
# balıkçılık
var fish_box: VBoxContainer
var fish_prog: ProgressBar
var fish_tens: ProgressBar
var fish_lbl: Label
# düello
var _duel_cb: Callable
var _duel_state := ""
var _duel_t := 0.0
var _duel_lbl: Label
# blackjack
var _bj := {}

func build() -> void:
	fish_box = VBoxContainer.new()
	hud._place(fish_box, Control.PRESET_CENTER_BOTTOM, -300, -250, 300, -185)
	fish_box.mouse_filter = Control.MOUSE_FILTER_IGNORE
	hud.hud_root.add_child(fish_box)
	fish_lbl = hud._lbl(fish_box, "", 20, HUD.C_GOLD)
	fish_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	fish_prog = _bar(fish_box, Color(0.35, 0.65, 0.85))
	fish_tens = _bar(fish_box, Color(0.9, 0.3, 0.2))
	fish_prog.visible = false; fish_tens.visible = false

func _bar(parent: Node, col: Color) -> ProgressBar:
	var pb := ProgressBar.new()
	pb.theme = hud.theme_main
	pb.custom_minimum_size = Vector2(600, 14)
	pb.show_percentage = false
	var f := StyleBoxFlat.new(); f.bg_color = col; f.set_corner_radius_all(3)
	pb.add_theme_stylebox_override("fill", f)
	parent.add_child(pb)
	return pb

# ================================================================== Panel yığını
func _open(id: String, size: Vector2, title: String, dim := 0.5) -> VBoxContainer:
	if layers.has(id): _close(id)
	var arr: Array = hud._center_panel(size, dim)
	layers[id] = arr
	stack.append(id)
	var v := VBoxContainer.new()
	v.add_theme_constant_override("separation", 10)
	(arr[1] as PanelContainer).add_child(v)
	if title != "": hud._title_row(v, title)
	(arr[0] as Control).visible = true
	hud._open_ui()
	return v

func _close(id: String) -> void:
	if not layers.has(id): return
	(layers[id][0] as Node).queue_free()
	layers.erase(id)
	stack.erase(id)
	if id == "wheel" and not (Game.player and Game.player.focusing):
		Engine.time_scale = 1.0
	hud._close_ui()

func any_open() -> bool:
	return not layers.is_empty() or _duel_state != ""

func close_top() -> bool:
	if stack.is_empty(): return false
	_close(stack.back())
	return true

func _foot(v: Node, id: String) -> HBoxContainer:
	var foot := HBoxContainer.new(); foot.alignment = BoxContainer.ALIGNMENT_END
	v.add_child(foot)
	hud._btn(foot, "Kapat  (Esc)", func(): _close(id), 18)
	return foot

func _scroll(v: Node, h := 520.0) -> VBoxContainer:
	var sc := ScrollContainer.new()
	sc.custom_minimum_size = Vector2(0, h)
	sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
	v.add_child(sc)
	var inner := VBoxContainer.new()
	inner.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	inner.add_theme_constant_override("separation", 8)
	sc.add_child(inner)
	return inner

func _rich(parent: Node, text: String, size := 19) -> RichTextLabel:
	var rt := RichTextLabel.new()
	rt.bbcode_enabled = true
	rt.fit_content = true
	rt.theme = hud.theme_main
	rt.size_flags_horizontal = Control.SIZE_EXPAND_FILL
	rt.add_theme_font_size_override("normal_font_size", size)
	rt.add_theme_font_size_override("bold_font_size", size)
	rt.text = text
	parent.add_child(rt)
	return rt

func _row(parent: Node, text: String, btn_text: String, cb: Callable, disabled := false) -> void:
	var h := HBoxContainer.new()
	h.add_theme_constant_override("separation", 12)
	parent.add_child(h)
	var rt := _rich(h, text, 18)
	rt.custom_minimum_size = Vector2(620, 0)
	if btn_text != "":
		var b := hud._btn(h, btn_text, cb, 18)
		b.custom_minimum_size = Vector2(190, 40)
		b.disabled = disabled

const G := "[color=#f2bd6b]"
const E := "[/color]"

# ================================================================== Günlük
func journal() -> void:
	if layers.has("journal"): _close("journal"); return
	var v := _open("journal", Vector2(1120, 0), "Günlük")
	var tabs := TabContainer.new()
	tabs.theme = hud.theme_main
	tabs.custom_minimum_size = Vector2(1080, 590)
	v.add_child(tabs)
	for spec in [["Görevler", _j_quests()], ["Karakter", _j_character()], ["Kayıtlar", _j_stats()], ["Başarımlar", _j_ach()]]:
		var sc := ScrollContainer.new()
		sc.name = spec[0]
		sc.horizontal_scroll_mode = ScrollContainer.SCROLL_MODE_DISABLED
		tabs.add_child(sc)
		var m := MarginContainer.new()
		m.size_flags_horizontal = Control.SIZE_EXPAND_FILL
		m.add_theme_constant_override("margin_left", 16); m.add_theme_constant_override("margin_top", 12)
		m.add_theme_constant_override("margin_right", 16)
		sc.add_child(m)
		_rich(m, spec[1])
	_foot(v, "journal")

func _dir_text(p: Vector3) -> String:
	var t: Vector3 = Game.world.locations.spots.town
	var d := Vector2(p.x - t.x, p.z - t.z)
	var a := fposmod(atan2(d.x, -d.y), TAU)
	var names := ["kuzeyinde", "kuzeydoğusunda", "doğusunda", "güneydoğusunda", "güneyinde", "güneybatısında", "batısında", "kuzeybatısında"]
	return "Dust Hollow'un ~%d m %s" % [int(d.length() / 10.0) * 10, names[int(round(a / (TAU / 8.0))) % 8]]

func _j_quests() -> String:
	var s := "%sANA HİKÂYE — Bölüm 1: Kül ve Toz%s\n" % [G, E]
	s += "[b]%s[/b]\n  • %s\n\n" % [Story.title(), Story.step_text()]
	s += "%sYAN İŞLER%s\n" % [G, E]
	var any := false
	var b: Dictionary = Events.bounty
	if not b.is_empty():
		any = true
		var st: String = {"aktif": "Peşindesin — konum pusulada", "teslim": "Teslim oldu — bağla", "esir": "Esir — şerife götür", "olu": "Öldü — ödül kanıtını şerife götür (yarı ödül)"}.get(b.get("durum", ""), "")
		s += "[b]Ödül Avı: %s[/b] ($%d, suçu: %s)\n  • %s\n  • Yer: %s\n\n" % [b.ad, b.odul, b.suc, st, _dir_text(b.pos)]
	if not Events.treasure.is_empty():
		any = true
		s += "[b]Hazine Haritası[/b]\n  • Haritadaki işaret: %s. Büyük bir kayalığın yanında toprak kazılmış.\n\n" % _dir_text(Events.treasure.pos)
	if Events.legend == "ipucu":
		any = true
		s += "[b]Efsane: Ak Geyik[/b]\n  • Avcılar onu %s gördü. Çok ürkek: çömelerek yaklaş, tüfek ya da yayla tek atış.\n\n" % _dir_text(Events._g(Events.LEGEND_POS))
	if not Game.flags.get("efsane_balik", false) and Game.stat("balik") >= 3:
		any = true
		var fs: Vector2 = Fishing.legend_spot()
		s += "[b]Efsane: Kızıl Turna[/b]\n  • Balıkçılara göre nehrin %s kıvrımında yaşıyor. Yapay yem, yağmur ya da şafak vakti.\n\n" % _dir_text(Vector3(fs.x, 0, fs.y))
	if not Events.active.is_empty() and Events.active.tur == "kayip" and not Events.active.bitti:
		any = true
		s += "[b]Kayıp Yolcu[/b]\n  • Yolcuyu Dust Hollow'a götür.\n\n"
	if not any:
		s += "[color=#a89a80]Şu an yan iş yok. Şerif ofisinin önündeki ilan panosuna bak, yollarda insanlara yardım et.[/color]\n\n"
	s += "%sKAMP%s\n  • Kamp seviyesi: %d/3  •  Erzak: %d  (sonraki seviye: %s)\n" % [G, E, Game.camp_level, Game.camp_supply,
		["3", "8", "15", "—"][Game.camp_level]]
	s += "  • Ezra'ya para ya da yiyecek bağışla. Kamp geliştikçe sabahları erzak payı alırsın.\n"
	return s

func _j_character() -> String:
	var s := "%sWADE CALLAHAN%s\n" % [G, E]
	s += "Onur: [b]%s[/b] (%d)    •    Dust Hollow itibarı: %d    •    Kanun gözünde: %d\n" % [Game.honor_title(), Game.honor, Game.rep.get("dust_hollow", 0), Game.rep.get("kanun", 0)]
	s += "Fiyat çarpanı: ×%.2f\n" % Game.price_mod()
	s += "Sağlık %d  •  Tokluk %d  •  Su %d  •  Enerji %d  •  Isı %d  •  Dinçlik %d  •  Odak %d\n" % [Game.health, Game.hunger, Game.thirst, Game.stamina, Game.warmth, Game.rest, Game.focus]
	s += "Yük: %.1f / %.0f kg%s\n\n" % [Game.carry_weight(), Game.CAPACITY, "  [color=#ff7060](AĞIR — yavaşsın)[/color]" if Game.overloaded() else ""]
	s += "%sKANUN%s\n" % [G, E]
	s += "Başındaki ödül: $%d    •    Durum: %s\n" % [Law.bounty, Law.level_text() if Law.wanted > 0 else "Aranmıyor"]
	if not Law.history.is_empty():
		var h := []
		for k in Law.history: h.append("%s ×%d" % [Law.CRIMES[k].ad, Law.history[k]])
		s += "Suç kaydı: %s\n" % ", ".join(h)
	s += "\n%sSİLAHLAR%s\n" % [G, E]
	for id in Weapons.ORDER:
		if not Game.has_weapon(id): continue
		var d: Dictionary = Weapons.DEFS[id]
		var extra := ""
		if d.tur == "atesli": extra = "  •  şarjör %d/%d  •  durum %%%d" % [int(Game.clip.get(id, 0)), d.sarjor, int(Game.cond(id))]
		s += "%s%s%s\n" % ["▶ " if id == Game.weapon else "   ", d.ad, extra]
	var hb: Dictionary = Game.BREEDS[Game.horse.irk]
	s += "\n%sAT%s\n%s (%s)  •  Bağ seviyesi %d/4  •  Sağlık %d  •  Kir %%%d\n" % [G, E, Game.horse.ad, hb.ad, Game.horse_bond_level(), int(Game.horse.saglik), int(Game.horse.kir)]
	s += "Hız %.1f  •  Dayanıklılık kaybı %.1f/sn\n" % [hb.hiz + Game.horse_bond_level() * 0.4, maxf(2.0, hb.dayan - Game.horse_bond_level() * 0.6)]
	return s

func _j_stats() -> String:
	var rows := [["Geçen gün", Game.day], ["Avlanan geyik", Game.deer_killed], ["Etkisiz haydut", Game.bandits_killed],
		["Tutulan balık", int(Game.stat("balik"))], ["En büyük balık", "%.2f kg" % Game.stat("en_buyuk_balik")],
		["Toplanan bitki", int(Game.stat("bitki"))], ["Üretilen eşya", int(Game.stat("uretim"))], ["Yüzülen post", int(Game.stat("post"))],
		["Karşılaşılan olay", int(Game.stat("olay"))], ["Yardım edilen kişi", int(Game.stat("yardim"))],
		["Tamamlanan ödül", int(Game.stat("odul"))], ["Kumar net kazancı", "$%d" % int(Game.stat("kumar_kazanc"))],
		["At sırtında yol", "%.1f km" % (Game.stat("at_yol") / 1000.0)]]
	var s := "[table=2]"
	for r in rows:
		s += "[cell]%s      [/cell][cell][b]%s[/b][/cell]" % [r[0], str(r[1])]
	return s + "[/table]"

func _j_ach() -> String:
	var s := "%d / %d başarım\n\n" % [Game.achievements.size(), Game.ACHIEVEMENTS.size()]
	for id in Game.ACHIEVEMENTS:
		var a: Array = Game.ACHIEVEMENTS[id]
		if Game.achievements.has(id):
			s += "%s✔ %s%s — %s\n" % [G, a[0], E, a[1]]
		else:
			s += "[color=#7d725f]✖ %s — %s[/color]\n" % [a[0], a[1]]
	return s

# ================================================================== Üretim
func crafting() -> void:
	if layers.has("craft"): _close("craft"); return
	var near_fire: bool = Game.world.near_lit_fire(Game.player.global_position)
	var v := _open("craft", Vector2(1000, 0), "Üretim ve Yemek")
	hud._lbl(v, "Kamp ateşi: %s" % ("yanıyor — pişirme tarifleri açık" if near_fire else "yakında yanan ateş yok (pişirme kapalı)"), 18, HUD.C_DIM)
	var inner := _scroll(v, 480)
	for r in Crafting.RECIPES:
		var miss := Crafting.missing(r, near_fire)
		var txt := "[b]%s[/b]%s\n[color=#a89a80]%s[/color]%s" % [r.ad, "  🔥" if r.ates else "", Crafting.input_text(r),
			("\n[color=#ff8060]%s[/color]" % miss) if miss != "" else ""]
		var rr: Dictionary = r
		_row(inner, txt, "Üret", func():
			if Crafting.craft(rr, Game.world.near_lit_fire(Game.player.global_position)):
				crafting(); crafting(), miss != "")
	_foot(v, "craft")

# ================================================================== Silah çarkı
func weapon_wheel() -> void:
	if layers.has("wheel"): _close("wheel"); return
	var v := _open("wheel", Vector2(760, 0), "Silah Çarkı", 0.25)
	if not Game.player.focusing: Engine.time_scale = 0.25
	var g := GridContainer.new()
	g.columns = 3
	g.add_theme_constant_override("h_separation", 10)
	g.add_theme_constant_override("v_separation", 10)
	v.add_child(g)
	for id in Weapons.ORDER:
		if not Game.has_weapon(id): continue
		var d: Dictionary = Weapons.DEFS[id]
		var t: String = d.ad
		if d.tur == "atesli":
			t += "\n%d/%d  •  %d yedek\nDurum %%%d" % [int(Game.clip.get(id, 0)), d.sarjor, Game.count(d.mermi), int(Game.cond(id))]
		elif id == "olta":
			t += "\n%d solucan" % Game.count("solucan")
		else:
			t += "\nYakın dövüş (F)"
		var wid: String = id
		var b := hud._btn(g, t, func():
			Game.player.equip(wid)
			_close("wheel"), 17)
		b.custom_minimum_size = Vector2(235, 96)
		if id == Game.weapon: b.modulate = Color(1.15, 1.0, 0.75)
	_foot(v, "wheel")

# ================================================================== Kayıt yuvaları
func slots(save_mode: bool) -> void:
	if hud.pause_panel.visible: hud.toggle_pause()
	var v := _open("slots", Vector2(820, 0), "Oyunu Kaydet" if save_mode else "Kayıt Yükle", 0.6)
	for i in Game.SLOTS:
		var info := Game.slot_info(i)
		var nm := "Otomatik kayıt" if i == 0 else "Yuva %d" % i
		var txt := "[b]%s[/b]\n" % nm
		txt += ("[color=#a89a80]Gün %d  •  %s  •  $%d  •  %s[/color]" % [info.gun, info.gorev, info.para, info.tarih]) if not info.is_empty() else "[color=#7d725f]Boş[/color]"
		var slot := i
		if save_mode:
			_row(v, txt, "Buraya kaydet", func():
				Game.save_game(slot)
				_close("slots"))
		else:
			_row(v, txt, "Yükle", func():
				_close("slots")
				if Game.playing: Game.load_game(slot)
				else: Game.world.continue_game(slot), info.is_empty())
	_foot(v, "slots")

# ================================================================== At bakımı
func horse_menu() -> void:
	var v := _open("horse", Vector2(760, 0), Game.horse.ad)
	var h: Horse = Game.world.horse
	var hb: Dictionary = Game.BREEDS[Game.horse.irk]
	_rich(v, "%s  •  Bağ seviyesi [b]%d[/b]/4\nEnerji %d  •  Sağlık %d  •  Kir %%%d\n[color=#a89a80]Bağ arttıkça atın daha hızlı ve dayanıklı olur, ıslığını daha uzaktan duyar.[/color]" % [
		hb.ad, Game.horse_bond_level(), int(h.stamina), int(Game.horse.saglik), int(Game.horse.kir)])
	var last: float = Game.flags.get("brush_t", -99.0)
	var now: float = Game.day * 24.0 + Game.world.get_time()
	_row(v, "Fırçala — kiri temizler, bağ +3 (saatte bir)", "Fırçala", func():
		Game.horse.kir = 0.0
		if now - last >= 1.0:
			Game.add_horse_bond(3.0)
			Game.flags["brush_t"] = now
		Audio.play("step", -8.0, 1.6)
		horse_menu(), not Game.has_item("firca"))
	_row(v, "Havuç ver — enerji +40, bağ +2  (%d)" % Game.count("havuc"), "Havuç ver", func():
		Game.remove_item("havuc"); h.stamina = minf(100.0, h.stamina + 40.0); Game.add_horse_bond(2.0)
		Audio.play("eat", -6.0, 0.8); horse_menu(), not Game.has_item("havuc"))
	_row(v, "Yulaf ver — enerji ve sağlık tam, bağ +4  (%d)" % Game.count("yulaf"), "Yulaf ver", func():
		Game.remove_item("yulaf"); h.stamina = 100.0; Game.horse.saglik = 100.0; Game.add_horse_bond(4.0)
		Audio.play("eat", -6.0, 0.8); horse_menu(), not Game.has_item("yulaf"))
	_row(v, "Okşa — bağ +0.5", "Okşa", func():
		Game.add_horse_bond(0.5); Audio.play("neigh", -10.0, 1.1); horse_menu())
	_foot(v, "horse")

# ================================================================== Ahır
func stable() -> void:
	var v := _open("stable", Vector2(900, 0), "Dust Hollow Ahırı")
	_rich(v, "Atın: [b]%s[/b] (%s)  •  Paran: $%d" % [Game.horse.ad, Game.BREEDS[Game.horse.irk].ad, Game.money])
	for id in Game.BREEDS:
		var b: Dictionary = Game.BREEDS[id]
		var owned: bool = Game.owned_horses.has(id)
		var txt := "[b]%s[/b]\n[color=#a89a80]Azami hız %.1f  •  Dayanıklılık kaybı %.1f/sn[/color]" % [b.ad, b.hiz, b.dayan]
		var bid: String = id
		if owned:
			_row(v, txt, "Bin" if Game.horse.irk != id else "Şu an seninle", func():
				Game.world.horse.set_breed(bid); stable(), Game.horse.irk == id)
		else:
			var price := int(round(b.fiyat * Game.price_mod()))
			_row(v, txt, "Satın al $%d" % price, func():
				if Game.money < price: Game.notify.emit("Yeterli paran yok", "warn"); return
				Game.add_money(-price)
				Game.owned_horses.append(bid)
				Game.world.horse.set_breed(bid)
				Game.world.hud.banner("YENİ AT", b.ad)
				stable())
	var foot := _foot(v, "stable")
	hud._btn(foot, "Yem ve bakım malzemesi", func():
		_close("stable")
		hud.open_shop("Ahır", ["havuc", "yulaf", "firca"], {}), 18)

# ================================================================== Silahçı
func gunsmith() -> void:
	var v := _open("gun", Vector2(940, 0), "Silahçı Hendricks")
	_rich(v, "Paran: $%d" % Game.money)
	for id in Weapons.ORDER:
		var d: Dictionary = Weapons.DEFS[id]
		if int(d.fiyat) <= 0 and id != "revolver": continue
		var wid: String = id
		if Game.has_weapon(id):
			if d.tur == "atesli":
				_row(v, "[b]%s[/b]\n[color=#a89a80]Durum %%%d[/color]" % [d.ad, int(Game.cond(id))], "Bakım $2", func():
					if Game.money < 2: return
					Game.add_money(-2); Game.weapon_cond[wid] = 100.0; gunsmith(), Game.cond(id) >= 99.0)
		else:
			var price := int(round(int(d.fiyat) * Game.price_mod()))
			var info := ""
			if d.tur == "atesli": info = "Hasar %d  •  Şarjör %d  •  Menzil %d m%s" % [d.hasar, d.sarjor, int(d.menzil), "  •  sessiz" if d.get("sessiz", false) else ""]
			_row(v, "[b]%s[/b]\n[color=#a89a80]%s[/color]" % [d.ad, info], "Satın al $%d" % price, func():
				if Game.money < price: Game.notify.emit("Yeterli paran yok", "warn"); return
				Game.add_money(-price)
				Game.give_weapon(wid)
				gunsmith())
	var foot := _foot(v, "gun")
	hud._btn(foot, "Mühimmat", func():
		_close("gun")
		hud.open_shop("Silahçı — Mühimmat", ["mermi", "tufek_mermisi", "sacma", "ok", "silah_yagi", "solucan", "yapay_yem"], {}), 18)

# ================================================================== Ödül panosu
func bounty_board() -> void:
	Events.refresh_board()
	var v := _open("board", Vector2(900, 0), "ARANIYOR — Ölü ya da Diri")
	if not Events.bounty.is_empty():
		_rich(v, "[color=#ff9060]Zaten %s peşindesin. Önce onu bitir.[/color]" % Events.bounty.ad)
	if Events.board.is_empty():
		_rich(v, "[color=#a89a80]Panoda yeni ilan yok. Yarın tekrar bak.[/color]")
	for i in Events.board.size():
		var e: Dictionary = Events.board[i]
		var idx := i
		_row(v, "[b]%s[/b] — %s\n[color=#a89a80]Ödül: $%d (diri)  •  $%d (ölü)  •  %s[/color]" % [e.ad, e.suc, e.odul, e.odul / 2, _dir_text(e.pos)],
			"İlanı al", func():
				Events.accept_bounty(idx)
				_close("board"), not Events.bounty.is_empty())
	_foot(v, "board")

# ================================================================== Blackjack
func blackjack() -> void:
	_bj = {"bahis": 0, "oyuncu": [], "krupiye": [], "deste": [], "bitti": true, "mesaj": "Bahsini seç."}
	_bj_draw()

func _bj_card() -> int:
	if _bj.deste.is_empty():
		for s in 4:
			for v in range(1, 14): _bj.deste.append(v)
		_bj.deste.shuffle()
	return _bj.deste.pop_back()

func _bj_val(hand: Array) -> int:
	var t := 0
	var aces := 0
	for c in hand:
		var v: int = mini(c, 10)
		if c == 1: aces += 1; v = 11
		t += v
	while t > 21 and aces > 0:
		t -= 10; aces -= 1
	return t

func _bj_str(hand: Array, hide_second := false) -> String:
	var names := {1: "A", 11: "J", 12: "Q", 13: "K"}
	var a := []
	for i in hand.size():
		if hide_second and i == 1: a.append("🂠"); continue
		a.append(str(names.get(hand[i], hand[i])))
	return "  ".join(a)

func _bj_draw() -> void:
	var v := _open("bj", Vector2(760, 0), "Blackjack — Salon")
	var live: bool = not _bj.bitti
	_rich(v, "Krupiye: [b]%s[/b]%s" % [_bj_str(_bj.krupiye, live), ("  (%d)" % _bj_val(_bj.krupiye)) if not live and not _bj.krupiye.is_empty() else ""], 24)
	_rich(v, "Sen: [b]%s[/b]%s" % [_bj_str(_bj.oyuncu), ("  (%d)" % _bj_val(_bj.oyuncu)) if not _bj.oyuncu.is_empty() else ""], 24)
	_rich(v, "%s%s%s   •   Paran: $%d" % [G, _bj.mesaj, E, Game.money])
	var h := HBoxContainer.new(); h.add_theme_constant_override("separation", 10); v.add_child(h)
	if live:
		hud._btn(h, "Kart çek", func(): _bj_hit(), 20)
		hud._btn(h, "Dur", func(): _bj_stand(), 20)
	else:
		for bet in [1, 5, 10, 25]:
			var bb: int = bet
			var b := hud._btn(h, "Bahis $%d" % bet, func(): _bj_start(bb), 20)
			b.disabled = Game.money < bet
	_foot(v, "bj")

func _bj_start(bet: int) -> void:
	Game.add_money(-bet)
	_bj.bahis = bet; _bj.bitti = false
	_bj.oyuncu = [_bj_card(), _bj_card()]
	_bj.krupiye = [_bj_card(), _bj_card()]
	_bj.mesaj = "Kart çek ya da dur."
	if _bj_val(_bj.oyuncu) == 21:
		_bj_finish(int(bet * 2.5), "BLACKJACK! $%d kazandın." % int(bet * 1.5))
		return
	_bj_draw()

func _bj_hit() -> void:
	_bj.oyuncu.append(_bj_card())
	if _bj_val(_bj.oyuncu) > 21:
		_bj_finish(0, "Battın (%d). $%d kaybettin." % [_bj_val(_bj.oyuncu), _bj.bahis]); return
	_bj_draw()

func _bj_stand() -> void:
	while _bj_val(_bj.krupiye) < 17:
		_bj.krupiye.append(_bj_card())
	var p := _bj_val(_bj.oyuncu)
	var d := _bj_val(_bj.krupiye)
	if d > 21 or p > d: _bj_finish(_bj.bahis * 2, "Kazandın! +$%d" % _bj.bahis)
	elif p == d: _bj_finish(_bj.bahis, "Berabere. Bahsin iade edildi.")
	else: _bj_finish(0, "Krupiye kazandı (%d). -$%d" % [d, _bj.bahis])

func _bj_finish(payout: int, msg: String) -> void:
	_bj.bitti = true
	if payout > 0: Game.add_money(payout)
	Game.stat_add("kumar_kazanc", payout - _bj.bahis)
	_bj.mesaj = msg
	_bj_draw()

# ================================================================== Düello
func duel(cb: Callable) -> void:
	_duel_cb = cb
	_duel_state = "bekle"
	_duel_t = randf_range(1.8, 4.2)
	var v := _open("duel", Vector2(620, 0), "Düello", 0.35)
	_duel_lbl = hud._lbl(v, "Elin tabancanın üstünde... Bekle...", 30, HUD.C_TEXT, true)
	_duel_lbl.horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER
	hud._lbl(v, "\"ÇEK!\" yazısı çıkınca hemen SOL TIK. Erken çekersen kaybedersin.", 18, HUD.C_DIM).horizontal_alignment = HORIZONTAL_ALIGNMENT_CENTER

func _process(delta: float) -> void:
	if _duel_state == "": return
	_duel_t -= delta
	if _duel_state == "bekle" and _duel_t <= 0.0:
		_duel_state = "cek"
		_duel_t = 0.5
		_duel_lbl.text = "ÇEK!"
		_duel_lbl.add_theme_color_override("font_color", Color(1, 0.35, 0.2))
	elif _duel_state == "cek" and _duel_t <= 0.0:
		_duel_end(false, "Çok yavaştın!")

func _input(e: InputEvent) -> void:
	if _duel_state == "" or not (e is InputEventMouseButton and e.pressed and e.button_index == MOUSE_BUTTON_LEFT): return
	get_viewport().set_input_as_handled()
	if _duel_state == "bekle": _duel_end(false, "Erken çektin!")
	elif _duel_state == "cek": _duel_end(true, "Daha hızlıydın!")

func _duel_end(win: bool, msg: String) -> void:
	_duel_state = ""
	Game.notify.emit(msg, "info" if win else "warn")
	_close("duel")
	if _duel_cb.is_valid(): _duel_cb.call(win)

# ================================================================== Balıkçılık göstergesi
func fish_hint(t: String) -> void:
	fish_lbl.text = t

func fish_ui(on: bool) -> void:
	fish_prog.visible = on
	fish_tens.visible = on

func fish_progress(p: float, t: float, surge: bool) -> void:
	fish_prog.value = p
	fish_tens.value = t
	fish_tens.modulate = Color(1.4, 0.7, 0.6) if t > 75.0 or surge else Color(1, 1, 1)
