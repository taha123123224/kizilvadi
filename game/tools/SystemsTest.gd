extends Node
## v1.3 sistem testi: silahlar, üretim, balıkçılık, kanun, olaylar, ödül avı, at, kumar,
## kayıt yuvaları, NPC programı, bitkiler, uyku, paneller. Her adım PASS/FAIL yazar.
## Çalıştırma: godot --path . -- --autostart --systest

var fails := 0
var passes := 0

func ok(cond: bool, name: String) -> void:
	if cond:
		passes += 1; print("[SYS] PASS  ", name)
	else:
		fails += 1; print("[SYS] FAIL  ", name)

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _choose(i: int) -> void:
	var live := []
	for c in Game.world.hud.dialog_choices.get_children():
		if not c.is_queued_for_deletion(): live.append(c)
	if i < live.size(): live[i].pressed.emit()

func _tp(pos: Vector3) -> void:
	var t: Terrain = Game.world.terrain
	Game.player.respawn_at(Vector3(pos.x, t.height_at(pos.x, pos.z) + 0.4, pos.z))

func _ready() -> void:
	await _wait(1.0)
	while Game.world.hud.intro_layer.visible:
		Game.world.hud._intro_skip = true
		await _wait(0.4)
	var w = Game.world
	var p: Player = Game.player
	var sp: Dictionary = w.locations.spots
	Game.quest_id = "serbest"; Game.quest_step = 0
	w.sky.current_time = 10.0
	Game.money = 300
	await _wait(1.0)

	# ---------------- silahlar
	Game.give_weapon("karabina")
	p.equip("karabina")
	Game.add_item("tufek_mermisi", 20, true)
	Game.clip["karabina"] = 0
	p._start_reload()
	await _wait(2.8)
	ok(p.clip_now() == 10, "karabina doldurma (10 mermi)")
	var c0 := Game.cond("karabina")
	p._fire(Weapons.DEFS.karabina)
	ok(p.clip_now() == 9 and Game.cond("karabina") < c0, "ateş: şarjör ve yıpranma")
	Game.weapon_cond["karabina"] = 20.0
	var jams := 0
	for i in 60:
		p._jammed = false
		Game.weapon_cond["karabina"] = 20.0
		p._fire(Weapons.DEFS.karabina)
		Game.clip["karabina"] = 5
		if p._jammed: jams += 1
	ok(jams > 0, "bakımsız silah tutukluk yapar (%d/60)" % jams)
	Game.add_item("silah_yagi", 1, true)
	Game.use_item("silah_yagi")
	ok(Game.cond("karabina") == 100.0, "silah yağı durumu yeniler")
	p._cycle(1)
	ok(Game.weapon != "karabina", "fare tekerleği ile silah değişimi")
	p._toggle_focus()
	p.equip("revolver"); p._toggle_focus()
	ok(p.focusing and Engine.time_scale < 0.5, "odak: yavaş zaman")
	p._toggle_focus()
	ok(Engine.time_scale == 1.0, "odak kapanır")

	# ---------------- üretim
	Game.add_item("cig_et", 2, true); Game.add_item("adacayi", 1, true)
	var before := Game.count("kuru_et")
	var r: Dictionary = Crafting.RECIPES[2]
	ok(Crafting.missing(r, false) != "", "ateşsiz pişirme engellenir")
	ok(Crafting.craft(r, true) and Game.count("kuru_et") == before + 3, "kurutulmuş et üretimi")
	Game.add_item("odun", 1, true)
	var arrows := Game.count("ok")
	Crafting.craft(Crafting.RECIPES[6], false)
	ok(Game.count("ok") == arrows + 6, "ok üretimi")

	# ---------------- balıkçılık
	var rz := 40.0
	var rx := Terrain.river_x(rz)
	_tp(Vector3(rx + 9.0, 0, rz))
	p.yaw = PI / 2.0     # batıya (-x) bak
	p.cam_yaw.rotation.y = p.yaw
	Game.give_weapon("olta")
	p.equip("olta")
	Game.add_item("solucan", 3, true)
	await _wait(0.3)
	Input.action_press("aim")
	await _wait(0.3)
	p.fishing.cast()
	ok(p.fishing.state == Fishing.WAIT, "olta suya atıldı")
	p.fishing._t = 0.0
	await _wait(0.2)
	ok(p.fishing.state == Fishing.BITE, "balık vurdu")
	p.fishing.state = Fishing.REEL
	p.fishing.progress = 90.0; p.fishing.tension = 0.0
	Input.action_press("shoot")
	for i in 40:
		await _wait(0.1)
		p.fishing.tension = 0.0
		if p.fishing.state == Fishing.IDLE: break
	Input.action_release("shoot")
	Input.action_release("aim")
	var fishes := Game.count("alabalik") + Game.count("levrek") + Game.count("yayin") + Game.count("efsane_balik")
	ok(fishes >= 1 and Game.stat("balik") >= 1, "balık tutuldu (%d)" % fishes)

	# ---------------- bitkiler
	var herbs := 0
	for it in get_tree().get_nodes_in_group("interactable"):
		if it.prompt.begins_with("Topla:"): herbs += 1
	ok(herbs >= 40, "dünyada toplanabilir bitki (%d)" % herbs)
	for it in get_tree().get_nodes_in_group("interactable"):
		if it.prompt.begins_with("Topla:"):
			it.activate(); break
	ok(Game.stat("bitki") >= 1, "bitki toplandı")

	# ---------------- NPC programı
	w.sky.current_time = 23.6
	await _wait(3.5)
	var store: NPC = w.npc_node("store")
	await _wait(4.0)
	ok(not store.is_available(), "gece mağazacı evine girdi")
	w.sky.current_time = 9.5
	await _wait(5.0)
	ok(store.is_available(), "sabah mağazacı işinde")

	# ---------------- kanun
	p.equip("revolver")
	var civ: Civilian = null
	for cv in get_tree().get_nodes_in_group("civilian"):
		if cv.visible and cv.is_alive(): civ = cv; break
	ok(civ != null, "kasaba sakinleri var")
	if civ:
		_tp(civ.global_position + Vector3(2, 0, 0))
		await _wait(0.3)
		Game.masked = false
		civ.take_damage(5, p)
		await _wait(7.0)
		ok(Law.wanted >= 2 and Law.bounty >= 25, "cinayet: tanık + aranma (seviye %d, $%d)" % [Law.wanted, Law.bounty])
		await _wait(1.0)
		var lm := get_tree().get_nodes_in_group("lawman")
		ok(lm.size() > 0, "kanun memurları geldi (%d)" % lm.size())
		if lm.size() > 0:
			_tp(lm[0].global_position + Vector3(3, 0, 0))
			await _wait(0.3)
			Game.money = 300
			var ok_s := Law.surrender()
			ok(ok_s and Law.wanted == 0 and Law.bounty == 0, "teslim olma ve ödül ödeme")

	# ---------------- olaylar
	var ep: Vector3 = sp.town + Vector3(-260, 0, 60)
	ep.y = w.terrain.height_at(ep.x, ep.z)
	_tp(ep + Vector3(0, 0, 6))
	for ty in Events.TYPES:
		Events.start_event(ty, ep)
		await _wait(0.4)
		ok(not Events.active.is_empty() and Events.active.nodes.size() > 0, "olay oluştu: " + ty)
		if ty == "kayip":
			var wd: Wanderer = Events.active.nodes[0]
			wd.on_talk.call(wd); await _wait(0.3); _choose(0)
			ok(wd.follow != null, "kayıp yolcu takip ediyor")
			var m0 := Game.money
			_tp(sp.town + Vector3(0, 0, 3))
			await _wait(1.5)
			_choose(0)
			ok(Game.money > m0, "kayıp yolcu kasabaya ulaştı, ödül")
			_tp(ep + Vector3(0, 0, 6))
		if ty == "soygun":
			for n in Events.active.nodes:
				if n is Bandit: n.take_damage(10, p)
			await _wait(0.2)
			var vic: Wanderer = Events.active.nodes[0]
			var m1 := Game.money
			vic.on_talk.call(vic); await _wait(0.3); _choose(0)
			ok(Game.money > m1, "soyulan yolcu kurtarıldı")
		if ty == "yarali":
			Game.add_item("bandaj", 1, true)
			var inj: Wanderer = Events.active.nodes[0]
			var h0 := Game.honor
			inj.on_talk.call(inj); await _wait(0.3); _choose(0); await _wait(0.3); _choose(0)
			ok(Game.honor > h0, "yaralıya yardım onur verir")
	Events._clear_active()

	# ---------------- ödül avı
	Events.refresh_board()
	ok(Events.board.size() == 3, "ödül panosu 3 ilan")
	Events.accept_bounty(0)
	var bpos: Vector3 = Events.bounty.pos
	_tp(bpos + Vector3(30, 0, 30))
	await _wait(1.5)
	var tgt: Bandit = Events.bounty_node
	ok(tgt != null, "ödül hedefi oluştu")
	if tgt:
		for g in get_tree().get_nodes_in_group("gunman"):
			if g != tgt: g.take_damage(10, p)
		tgt.take_damage(2, p)
		ok(tgt.state == Bandit.SURRENDER, "hedef teslim oldu")
		tgt.interact.activate()
		ok(tgt.state == Bandit.CAPTIVE, "hedef bağlandı")
		_tp(w.npc_pos("sheriff") + Vector3(2, 0, 2))
		await _wait(0.6)
		var m2 := Game.money
		var rew := Events.deliver_bounty()
		ok(rew > 0 and Game.money > m2, "ödül teslim edildi ($%d)" % rew)

	# ---------------- at
	w.horse.set_breed("mustang")
	ok(Game.horse.irk == "mustang", "at ırkı değişti")
	Game.add_horse_bond(30)
	ok(Game.horse_bond_level() >= 2, "at bağ seviyesi")

	# ---------------- blackjack
	var panels: Panels = w.hud.panels
	panels.blackjack()
	var m3 := Game.money
	panels._bj_start(5)
	if not panels._bj.bitti: panels._bj_stand()
	ok(panels._bj.bitti and absi(Game.money - m3) <= 8, "blackjack eli oynandı (%s)" % panels._bj.mesaj)
	panels.close_top()

	# ---------------- paneller
	for f in ["journal", "crafting", "weapon_wheel", "stable", "gunsmith", "bounty_board", "horse_menu"]:
		panels.call(f)
		await _wait(0.2)
		ok(panels.any_open(), "panel açıldı: " + f)
		panels.close_top()
		await _wait(0.1)
	ok(not panels.any_open() and Engine.time_scale == 1.0, "tüm paneller kapandı")

	# ---------------- uyku
	Game.rest = 10.0
	w.sleep_until_morning(true)
	ok(Game.rest == 100.0, "otelde uyku dinçliği doldurur")

	# ---------------- kayıt yuvaları
	Game.money = 123
	Game.give_weapon("yay")
	ok(Game.save_game(2), "yuva 2'ye kayıt")
	Game.money = 1
	Game.weapons = ["yumruk"]
	Game.load_game(2)
	await _wait(0.5)
	ok(Game.money == 123 and Game.has_weapon("yay") and Game.horse.irk == "mustang", "yuva 2 yüklendi (para, silah, at)")
	ok(not Game.slot_info(2).is_empty(), "yuva bilgisi okunur")

	# ---------------- başarımlar
	Game.check_achievements()
	ok(Game.achievements.has("ilk_balik"), "başarım: ilk balık")

	print("[SYS] SONUÇ: %d geçti, %d kaldı" % [passes, fails])
	get_tree().quit()
