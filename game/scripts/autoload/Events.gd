extends Node
## Dünya olay yöneticisi: rastgele karşılaşmalar (tekrarı önleyen kuyruk ile), ödül ilanları,
## hazine haritaları, efsanevi av ve kamp sabahı. Senaryo görevlerinden bağımsız çalışır.

const TYPES := ["yarali", "pusu", "satici", "soygun", "kayip", "duello"]
const NAMES := [["\"Kör\" Tom Fenwick", "at hırsızlığı"], ["Ike Dorsey", "posta arabası soygunu"], ["Mags Kettleby", "sahte para"],
	["Rufus \"Çakal\" Teague", "cinayet"], ["Wes Harlan", "banka soygunu"], ["Delia Crowe", "kaçakçılık"],
	["Elias Booker", "sığır hırsızlığı"], ["Hollis Pratt", "firar"], ["Jeb Calloway", "yol kesicilik"]]
## Saklanma yerleri (arazi yüksekliğine oturtulur)
const HIDEOUTS := [Vector2(-330, -260), Vector2(380, -330), Vector2(-420, 300), Vector2(260, 420), Vector2(-120, 420), Vector2(420, 60)]
const TREASURE_SPOTS := [Vector2(-300, 40), Vector2(90, 300), Vector2(330, -150), Vector2(-60, -400), Vector2(-440, -60)]
const LEGEND_POS := Vector2(-300, -330)
const LEGEND_FISH := Vector2(0, 0)   # Fishing.gd nehir üzerinde kendi konumunu kullanır

var _t := 150.0
var recent: Array = []
var active := {}
var board: Array = []
var board_day := -1
var bounty := {}
var bounty_node: Node = null
var treasure := {}
var treasure_node: Node = null
var legend := "yok"
var legend_node: Node = null
var _tick := 0.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func reset() -> void:
	_t = 150.0; recent = []; _clear_active(); board = []; board_day = -1
	bounty = {}; treasure = {}; legend = "yok"
	for n in [bounty_node, treasure_node, legend_node]:
		if n and is_instance_valid(n): n.queue_free()
	bounty_node = null; treasure_node = null; legend_node = null

func to_dict() -> Dictionary:
	var b := bounty.duplicate()
	if b.has("pos"): b.pos = [b.pos.x, b.pos.y, b.pos.z]
	if b.get("durum", "") == "esir": b.durum = "aktif"   # esir kayıtta tutulmaz
	var t := treasure.duplicate()
	if t.has("pos"): t.pos = [t.pos.x, t.pos.y, t.pos.z]
	return {"board": _board_ser(), "board_day": board_day, "bounty": b, "treasure": t, "legend": legend}

func _board_ser() -> Array:
	var a := []
	for e in board:
		var c: Dictionary = e.duplicate(); c.pos = [e.pos.x, e.pos.y, e.pos.z]; a.append(c)
	return a

func from_dict(d: Dictionary) -> void:
	reset()
	board_day = int(d.get("board_day", -1))
	for e in d.get("board", []):
		var c: Dictionary = e.duplicate(); c.pos = Vector3(e.pos[0], e.pos[1], e.pos[2]); board.append(c)
	bounty = d.get("bounty", {})
	if bounty.has("pos"): bounty.pos = Vector3(bounty.pos[0], bounty.pos[1], bounty.pos[2])
	treasure = d.get("treasure", {})
	if treasure.has("pos"): treasure.pos = Vector3(treasure.pos[0], treasure.pos[1], treasure.pos[2])
	legend = str(d.get("legend", "yok"))

func _g(v: Vector2) -> Vector3:
	return Vector3(v.x, Game.world.terrain.height_at(v.x, v.y), v.y)

# ================================================================== Döngü
func _process(delta: float) -> void:
	if not Game.playing or Game.world == null or Game.player == null or Game.ui_open: return
	var pp: Vector3 = Game.player.global_position
	_tick -= delta
	if _tick <= 0.0:
		_tick = 1.0
		_update_persistent(pp)
	if not active.is_empty():
		_update_active(pp, delta)
		return
	_t -= delta
	if _t <= 0.0:
		_t = randf_range(100.0, 200.0)
		if _can_spawn(pp) and randf() < 0.75:
			_spawn_random(pp)

func _can_spawn(pp: Vector3) -> bool:
	if Law.wanted > 0: return false
	if Game.quest_id in ["uyanis", "ates"]: return false
	if Game.quest_id == "eski_dostlar" and Game.quest_step <= 2: return false
	var sp: Dictionary = Game.world.locations.spots
	if pp.distance_to(sp.town) < 160.0 or pp.distance_to(sp.camp) < 90.0 or pp.distance_to(sp.bandit) < 130.0:
		return false
	return true

func _find_spot(pp: Vector3) -> Variant:
	var fwd: Vector3 = -Game.player.cam.global_basis.z
	var base := atan2(fwd.x, fwd.z)
	var t: Terrain = Game.world.terrain
	for i in 25:
		var a := base + randf_range(-1.0, 1.0)
		var r := randf_range(70.0, 110.0)
		var x := pp.x + sin(a) * r
		var z := pp.z + cos(a) * r
		if absf(x) > 470 or absf(z) > 470: continue
		if t.river_distance(x, z) < 14.0 or t.normal_at(x, z).y < 0.88: continue
		return Vector3(x, t.height_at(x, z), z)
	return null

func _spawn_random(pp: Vector3) -> void:
	var pool: Array = []
	for ty in TYPES:
		if not recent.has(ty): pool.append(ty)
	if pool.is_empty():
		recent.clear(); pool = TYPES.duplicate()
	var ty: String = pool[randi() % pool.size()]
	var pos = _find_spot(pp)
	if pos == null: return
	start_event(ty, pos)

func start_event(ty: String, pos: Vector3) -> void:
	_clear_active()
	recent.append(ty)
	if recent.size() > 3: recent.pop_front()
	active = {"tur": ty, "pos": pos, "nodes": [], "t": 300.0, "bitti": false}
	match ty:
		"yarali":
			var w := _wanderer("Yaralı Yolcu", pos, Color(0.55, 0.45, 0.3), _talk_injured)
			w.pose = "Crouch"; w.pose_speed = 0.0
		"pusu":
			for i in 3:
				var b := _gunman("raider", pos + Vector3(randf_range(-8, 8), 0, randf_range(-8, 8)))
				b.aggressive = false
		"satici":
			_wanderer("Gezgin Satıcı Abe", pos, Color(0.36, 0.3, 0.42), _talk_merchant)
			var crate := AssetDB.prop("wooden_crate_02")
			Game.world.add_child(crate)
			crate.global_position = pos + Vector3(1.4, 0, 0.6)
			active.nodes.append(crate)
		"soygun":
			var v := _wanderer("Soyulan Yolcu", pos, Color(0.6, 0.55, 0.45), _talk_victim)
			v.friendly_fire_is_crime = true
			for i in 2:
				var b := _gunman("raider", pos + Vector3(randf_range(-4, 4), 0, randf_range(3, 6)))
				b.aggressive = true
				b.on_death = func(_n): _check_robbery()
			Game.notify.emit("Uzaktan bağırışlar geliyor: \"Yardım edin! Soyuluyorum!\"", "warn")
		"kayip":
			_wanderer("Kayıp Yolcu", pos, Color(0.45, 0.4, 0.5), _talk_lost, randf() < 0.5)
		"duello":
			var d := _wanderer("Kumarbaz Dalton", pos, Color(0.15, 0.15, 0.17), _talk_duel)
			d.friendly_fire_is_crime = false
	Game.stat_add("olay")

func _wanderer(nm: String, pos: Vector3, col: Color, talk: Callable, female := false) -> Wanderer:
	var w := Wanderer.new()
	w.display = nm; w.cloth = col; w.on_talk = talk; w.female = female
	Game.world.add_child(w)
	w.global_position = pos
	active.nodes.append(w)
	return w

func _gunman(faction: String, pos: Vector3, nm := "") -> Bandit:
	var b := Bandit.new()
	b.faction = faction
	b.display = nm
	b.home = pos
	Game.world.add_child(b)
	b.global_position = Vector3(pos.x, Game.world.terrain.height_at(pos.x, pos.z) + 0.4, pos.z)
	active.nodes.append(b)
	return b

func _clear_active() -> void:
	if active.is_empty(): return
	for n in active.get("nodes", []):
		if is_instance_valid(n) and not (n is Bandit and n.state == Bandit.CAPTIVE):
			n.queue_free()
	active = {}

func _update_active(pp: Vector3, delta: float) -> void:
	active.t -= delta
	var far: bool = pp.distance_to(active.pos) > 260.0
	if active.tur == "kayip" and not active.bitti and not active.nodes.is_empty() and is_instance_valid(active.nodes[0]) and active.nodes[0].follow:
		far = false   # eşlik edilen yolcu oyuncuyla birlikte gelir
	if far or (active.t <= 0.0 and pp.distance_to(active.pos) > 80.0):
		_clear_active()
		return
	match active.tur:
		"pusu":
			if not active.bitti:
				var alive := 0
				for n in active.nodes:
					if is_instance_valid(n) and n is Bandit and n.state != Bandit.DEAD: alive += 1
				if alive == 0:
					active.bitti = true
					Game.notify.emit("Pusu atlatıldı. Cesetleri arayabilirsin.", "info")
		"kayip":
			var w: Wanderer = active.nodes[0] if not active.nodes.is_empty() and is_instance_valid(active.nodes[0]) else null
			if w and w.follow and Game.world.in_town(w.global_position) and not active.bitti:
				active.bitti = true
				w.follow = null
				Game.world.hud.dialog(w.display, "Dust Hollow! Tanrı seni korusun yabancı. Al şunu, az ama yürekten.", [["Kendine iyi bak.", func():
					_reward(12, 5)
					active.t = 20.0]])

func _reward(money: int, honor: int) -> void:
	Game.add_money(money)
	if honor != 0: Game.add_honor(honor)
	Game.add_rep("dust_hollow", 2)
	Game.stat_add("yardim")

func on_wanderer_died(w: Node, _by_player: bool) -> void:
	if active.get("tur", "") in ["soygun", "kayip"] and active.nodes.has(w):
		active.bitti = true
		Game.notify.emit("Yolcu hayatını kaybetti", "warn")

## Pusulada gösterilecek olay/ödül/hazine hedefi
func tracked_target() -> Variant:
	if not active.is_empty() and active.tur == "kayip" and not active.bitti:
		var w = active.nodes[0] if not active.nodes.is_empty() else null
		if w and is_instance_valid(w) and w.follow:
			return Game.world.locations.spots.town
	if bounty.get("durum", "") in ["esir", "olu"]:
		return Game.world.npc_pos("sheriff")
	if bounty.get("durum", "") == "aktif":
		return bounty.pos
	return null

# ================================================================== Olay diyalogları
func _talk_injured(w: Wanderer) -> void:
	var hud = Game.world.hud
	var med := ""
	for id in ["bandaj", "bitki_iksiri", "tonik"]:
		if Game.has_item(id): med = id; break
	var opts := []
	if med != "":
		opts.append(["%s ver" % Game.ITEMS[med].ad, func():
			Game.remove_item(med)
			w.pose = "Idle"; w.pose_speed = 1.0
			var gift := randi() % 3
			var txt := "Hayatımı kurtardın. Al, bunu hak ettin."
			if gift == 0: Game.add_item("cep_saati", 1)
			elif gift == 1: Game.add_item("hazine_haritasi", 1); txt = "Bu haritayı ölen bir madenciden almıştım... Sende kalsın."
			else: Game.add_money(randi_range(8, 15))
			_reward(0, 6)
			hud.dialog(w.display, txt, [["Yolun açık olsun.", func(): _send_away(w)]])])
	opts.append(["Soy", func():
		Game.add_money(randi_range(3, 10))
		Law.report("soygun", w.global_position, null)
		_send_away(w)])
	opts.append(["Kendi başının çaresine bak", func(): Game.add_honor(-1)])
	hud.dialog(w.display, "Bayım... Atım beni attı, bacağım kırıldı sanırım. Kanamayı durduracak bir şeyin var mı?", opts)

func _send_away(w: Wanderer) -> void:
	w.interact.enabled = false
	var tw := w.create_tween()
	var dest := w.global_position + Vector3(randf_range(-40, 40), 0, randf_range(-40, 40))
	tw.tween_property(w, "global_position", Vector3(dest.x, Game.world.terrain.height_at(dest.x, dest.z), dest.z), 20.0)
	tw.tween_callback(w.queue_free)
	w.pose = "Walk"; w.pose_speed = 1.0
	active.bitti = true

func _talk_merchant(_w: Wanderer) -> void:
	Game.world.hud.open_shop("Gezgin Satıcı Abe", ["yapay_yem", "hazine_haritasi", "odak_iksiri", "silah_yagi", "bandana", "yulaf", "solucan"],
		{"cep_saati": 16, "altin_yuzuk": 20, "altin_kulce": 55, "efsane_post": 95, "efsane_balik": 85, "deri_iyi": 20})

func _check_robbery() -> void:
	if active.is_empty() or active.tur != "soygun": return
	for n in active.nodes:
		if is_instance_valid(n) and n is Bandit and n.state != Bandit.DEAD: return
	Game.notify.emit("Yolcu kurtuldu! Onunla konuş.", "info")

func _talk_victim(w: Wanderer) -> void:
	var hud = Game.world.hud
	for n in active.nodes:
		if is_instance_valid(n) and n is Bandit and n.state != Bandit.DEAD:
			hud.dialog(w.display, "Önce şu haydutları hallet!", [["...", func(): pass]])
			return
	if active.bitti:
		hud.dialog(w.display, "Tekrar teşekkürler dostum.", [["...", func(): pass]]); return
	active.bitti = true
	hud.dialog(w.display, "Seni Tanrı gönderdi! Her şeyimi alacaklardı. Al, cüzdanımdaki para senin.", [
		["Teşekkürler.", func(): _reward(randi_range(8, 14), 8); _send_away(w)],
		["Paranı tut, sağ salim git.", func(): _reward(0, 12); _send_away(w)],
	])

func _talk_lost(w: Wanderer) -> void:
	var hud = Game.world.hud
	if w.follow:
		hud.dialog(w.display, "Peşindeyim, devam et!", [["...", func(): pass]]); return
	hud.dialog(w.display, "Yolumu kaybettim... İki gündür dolaşıyorum. Dust Hollow ne tarafta biliyor musun?", [
		["Beni takip et, götüreyim.", func():
			w.follow = Game.player
			active.t = 600.0
			Game.notify.emit("Yolcuyu Dust Hollow'a götür (pusula)", "info")],
		["Doğuya git, kasabayı görürsün.", func(): Game.add_honor(1); _send_away(w)],
	])

func _talk_duel(w: Wanderer) -> void:
	var hud = Game.world.hud
	hud.dialog(w.display, "Silahını çabuk çektiğini söylüyorlar. Ben daha hızlıyım. $10'una düello?", [
		["Kabul (bahis $10)", func():
			if Game.money < 10:
				hud.dialog(w.display, "Parasız adamla düello olmaz.", [["...", func(): pass]]); return
			hud.panels.duel(func(win: bool):
				if win:
					Audio.play("gunshot")
					w.die(false)
					Game.add_money(10)
					Game.notify.emit("Düelloyu kazandın", "info")
				else:
					Audio.play("gunshot", 0.0, 0.85)
					Game.add_money(-10)
					Game.player.take_damage(Game.health - 12.0)
					hud.dialog(w.display, "Yavaşsın evlat. Paranı aldım, canını bağışladım.", [["...", func(): _send_away(w)]])
				active.bitti = true)],
		["Reddet", func(): hud.dialog(w.display, "Korkak.", [["...", func(): _send_away(w)]])],
	])

# ================================================================== Ödül ilanları
func refresh_board() -> void:
	if board_day == Game.day and not board.is_empty(): return
	board_day = Game.day
	board = []
	var names := NAMES.duplicate(); names.shuffle()
	var spots := HIDEOUTS.duplicate(); spots.shuffle()
	for i in 3:
		board.append({"ad": names[i][0], "suc": names[i][1], "odul": randi_range(3, 9) * 5, "pos": _g(spots[i]), "hp": 3})

func accept_bounty(i: int) -> void:
	if not bounty.is_empty() and bounty.get("durum", "") != "bitti":
		Game.notify.emit("Zaten bir ödül peşindesin", "warn"); return
	bounty = board[i].duplicate()
	bounty.durum = "aktif"
	board.remove_at(i)
	Game.world.hud.banner("ÖDÜL AVI", "%s — $%d" % [bounty.ad, bounty.odul])

func _spawn_bounty() -> void:
	var b := Bandit.new()
	b.faction = "bounty"; b.display = bounty.ad; b.surrender_hp = 1; b.home = bounty.pos
	b.on_surrender = func(_n): bounty.durum = "teslim"
	b.on_death = func(_n): bounty.durum = "olu"
	Game.world.add_child(b)
	b.global_position = bounty.pos + Vector3(0, 0.4, 0)
	bounty_node = b
	for i in 2:
		var g := Bandit.new()
		g.faction = "raider"; g.home = bounty.pos
		Game.world.add_child(g)
		var o := Vector3(randf_range(-7, 7), 0, randf_range(-7, 7))
		g.global_position = bounty.pos + o + Vector3(0, 0.6, 0)

## Şerif diyaloğunda çağrılır: teslim et. Döner: verilen ödül (0 = teslim edilecek bir şey yok)
func deliver_bounty() -> int:
	if bounty.is_empty(): return 0
	if bounty_node and is_instance_valid(bounty_node) and bounty_node.state == Bandit.CAPTIVE \
			and bounty_node.global_position.distance_to(Game.player.global_position) < 15.0:
		var r: int = bounty.odul
		bounty_node.queue_free()
		_finish_bounty(r, 4)
		return r
	if bounty.get("durum", "") == "olu" and Game.has_item("av_kaniti"):
		Game.remove_item("av_kaniti")
		var r2: int = int(bounty.odul / 2)
		_finish_bounty(r2, 0)
		return r2
	return 0

func _finish_bounty(money: int, honor: int) -> void:
	Game.add_money(money)
	if honor: Game.add_honor(honor)
	Game.add_rep("kanun", 4)
	Game.stat_add("odul")
	bounty = {}
	bounty_node = null

# ================================================================== Kalıcı hedefler
func _update_persistent(pp: Vector3) -> void:
	# ödül hedefi: yaklaşınca oluştur
	if bounty.get("durum", "") == "aktif" and (bounty_node == null or not is_instance_valid(bounty_node)):
		if pp.distance_to(bounty.pos) < 220.0: _spawn_bounty()
	if bounty_node and is_instance_valid(bounty_node) and bounty_node.state == Bandit.CAPTIVE:
		bounty.durum = "esir"
	# hazine haritası
	if Game.has_item("hazine_haritasi") and treasure.is_empty():
		var s: Vector2 = TREASURE_SPOTS[randi() % TREASURE_SPOTS.size()]
		treasure = {"pos": _g(s), "bulundu": false}
		Game.notify.emit("Hazine haritasını inceledin — yeri günlükte ve haritada (J / M)", "info")
	if not treasure.is_empty() and not treasure.bulundu and (treasure_node == null or not is_instance_valid(treasure_node)) and pp.distance_to(treasure.pos) < 160.0:
		treasure_node = Interact.make(Game.world, treasure.pos + Vector3(0, 0.6, 0), "Toprağı kaz ve ara", _dig, 3.0)
		var mark := AssetDB.prop("treasure_chest")
		treasure_node.add_child(mark)
		mark.position = Vector3(0, -0.45, 0)
	# efsanevi ak geyik
	if legend == "yok" and Game.deer_killed >= 3:
		legend = "ipucu"
		Game.world.hud.banner("EFSANE", "Ak Geyik kuzeybatı ormanlarında görülmüş")
	if legend == "ipucu" and (legend_node == null or not is_instance_valid(legend_node)) and pp.distance_to(_g(LEGEND_POS)) < 230.0:
		var a := Animal.new()
		a.legendary = true
		Game.world.add_child(a)
		var lp := _g(LEGEND_POS)
		a.global_position = lp + Vector3(0, 0.4, 0)
		legend_node = a

func _dig() -> void:
	if treasure.bulundu: return
	treasure.bulundu = true
	Game.remove_item("hazine_haritasi")
	Game.add_item("altin_kulce", randi_range(1, 2))
	Game.add_money(randi_range(20, 40))
	if randf() < 0.5: Game.add_item("altin_yuzuk", 1)
	Game.world.hud.banner("HAZİNE", "Gömülü sandığı buldun")
	if treasure_node and is_instance_valid(treasure_node): treasure_node.queue_free()
	treasure = {}

func legend_hunted() -> void:
	legend = "avlandi"
	Game.unlock("efsane_av")

# ================================================================== Kamp
func camp_morning() -> void:
	match Game.camp_level:
		1: Game.add_item("kahve", 1)
		2: Game.add_item("kahve", 1); Game.add_item("guvec", 1)
		3: Game.add_item("kahve", 1); Game.add_item("guvec", 1); Game.add_item("mermi", 6); Game.add_item("bandaj", 1)
	if Game.camp_level > 0:
		Game.notify.emit("Kamp erzağından payını aldın", "info")

func donate(kind: String) -> void:
	match kind:
		"para":
			if Game.money < 10: Game.notify.emit("$10 gerekli", "warn"); return
			Game.add_money(-10); Game.camp_supply += 2
		"et":
			for id in ["pismis_et", "pismis_balik", "kuru_et", "cig_et", "alabalik", "levrek", "yayin"]:
				if Game.has_item(id):
					Game.remove_item(id); Game.camp_supply += 1
					break
	Game.add_honor(1)
	var lv := 0
	for th in [3, 8, 15]:
		if Game.camp_supply >= th: lv += 1
	if lv > Game.camp_level:
		Game.camp_level = lv
		Game.world.hud.banner("KAMP GELİŞTİ", "Seviye %d" % lv)
