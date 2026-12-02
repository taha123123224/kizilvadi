extends Node
## Kanun sistemi: suç → tanık → aranma seviyesi → kanun memurları → kaçış / teslim / hapis / ödül ödeme.
## Bandana takılıyken işlenen suçlarda kimlik tanınmaz: kovalamaca olur ama başına kalıcı ödül yazılmaz.

signal changed

const CRIMES := {
	"saldiri": {"ad": "Saldırı", "odul": 5, "onur": -3, "seviye": 1},
	"soygun":  {"ad": "Soygun", "odul": 15, "onur": -8, "seviye": 1},
	"cinayet": {"ad": "Cinayet", "odul": 25, "onur": -15, "seviye": 2},
	"memur":   {"ad": "Kanun Memuru Öldürmek", "odul": 40, "onur": -20, "seviye": 3},
}
const WITNESS_RANGE := 45.0
const REPORT_TIME := 6.0
const ESCAPE_RANGE := 170.0
const ESCAPE_TIME := 35.0

var bounty := 0
var wanted := 0
var last_seen := Vector3.ZERO
var history := {}          # suç türü -> sayı
var pending: Array = []    # [{t, kind, witnesses:[Node], masked}]
var _lost_t := 0.0
var _reinforce_t := 0.0
var _recognize_t := -1.0

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_PAUSABLE

func reset() -> void:
	bounty = 0; wanted = 0; history = {}; pending = []; _lost_t = 0.0; _recognize_t = -1.0
	changed.emit()

func to_dict() -> Dictionary:
	return {"bounty": bounty, "history": history}

func from_dict(d: Dictionary) -> void:
	reset()
	bounty = int(d.get("bounty", 0))
	history = d.get("history", {})
	changed.emit()

func level_text() -> String:
	return ["", "ARANIYOR", "ARANIYOR ★★", "ÖLÜ YA DA DİRİ ★★★"][clampi(wanted, 0, 3)]

## Suç bildir. victim: suçun işlendiği kişi (tanık sayılmaz). self_witness: kurban kanun memuruysa kendisi tanıktır.
func report(kind: String, pos: Vector3, victim: Node = null, self_witness := false) -> void:
	if not CRIMES.has(kind): return
	var c: Dictionary = CRIMES[kind]
	Game.add_honor(c.onur)
	history[kind] = int(history.get(kind, 0)) + 1
	var ws: Array = []
	if self_witness and victim and is_instance_valid(victim):
		ws.append(victim)
	for n in get_tree().get_nodes_in_group("witness"):
		if n == victim or not is_instance_valid(n): continue
		if n.has_method("is_alive") and not n.is_alive(): continue
		if (n as Node3D).global_position.distance_to(pos) < WITNESS_RANGE and (n as Node3D).visible:
			ws.append(n)
	for n in get_tree().get_nodes_in_group("lawman"):
		if is_instance_valid(n) and n != victim and (n as Node3D).global_position.distance_to(pos) < 90.0:
			ws.append(n)
	if ws.is_empty():
		Game.notify.emit("%s — kimse görmedi" % c.ad, "warn")
		return
	for w in ws:
		if w.has_method("witnessed"): w.witnessed(pos)
	var instant := self_witness or kind == "memur"
	pending.append({"t": 0.0 if instant else REPORT_TIME, "kind": kind, "witnesses": ws, "masked": Game.masked, "pos": pos})
	if not instant:
		Game.notify.emit("Tanık var! Kanuna haber vermeye koşuyor...", "warn")

func _process(delta: float) -> void:
	if not Game.playing or Game.player == null: return
	var pp: Vector3 = Game.player.global_position
	# tanık raporları
	for i in range(pending.size() - 1, -1, -1):
		var r: Dictionary = pending[i]
		r.t -= delta
		if r.t > 0.0: continue
		pending.remove_at(i)
		var alive := false
		for w in r.witnesses:
			if is_instance_valid(w) and (not w.has_method("is_alive") or w.is_alive()):
				alive = true
		if not alive:
			Game.notify.emit("Tanık susturuldu. Suç bildirilmedi.", "warn")
			continue
		_commit(r.kind, r.masked, r.pos)
	# kasabada tanınma: başında ödül varken maskesiz dolaşmak
	if wanted == 0 and bounty >= 20 and not Game.masked and Game.world and Game.world.in_town(pp):
		if _recognize_t < 0.0:
			_recognize_t = 12.0
			Game.notify.emit("Şerif yardımcıları sana bakıyor... Şerif ofisinde ödülü öde ya da kasabadan çık!", "warn")
		_recognize_t -= delta
		if _recognize_t <= 0.0:
			_recognize_t = -1.0
			_set_wanted(1, pp)
			Game.world.hud.banner("TANINDIN", "Başındaki ödül: $%d" % bounty)
	elif _recognize_t >= 0.0 and (Game.world == null or not Game.world.in_town(pp)):
		_recognize_t = -1.0
	if wanted <= 0: return
	# kovalamaca
	var seen := false
	for n in get_tree().get_nodes_in_group("lawman"):
		if is_instance_valid(n) and n.state != Bandit.DEAD and n.global_position.distance_to(pp) < 85.0:
			seen = true
	if seen:
		last_seen = pp
		_lost_t = 0.0
	else:
		_lost_t += delta
	if pp.distance_to(last_seen) > ESCAPE_RANGE or _lost_t > ESCAPE_TIME:
		_escape()
		return
	_reinforce_t -= delta
	if _reinforce_t <= 0.0:
		_reinforce_t = 18.0
		var alive_n := 0
		for n in get_tree().get_nodes_in_group("lawman"):
			if is_instance_valid(n) and n.state != Bandit.DEAD: alive_n += 1
		var want := 1 + wanted * 2
		if alive_n < want and Game.world:
			Game.world.spawn_lawmen(mini(want - alive_n, 3), pp)

func _commit(kind: String, masked: bool, pos: Vector3) -> void:
	var c: Dictionary = CRIMES[kind]
	if not masked:
		bounty += int(c.odul)
		Game.add_rep("dust_hollow", -int(c.odul) / 3)
		Game.add_rep("kanun", -int(c.odul) / 2)
		Game.notify.emit("%s bildirildi. Başındaki ödül: $%d" % [c.ad, bounty], "honor_down")
	else:
		Game.notify.emit("%s bildirildi — maskeliydin, kimliğin bilinmiyor" % c.ad, "warn")
	_set_wanted(maxi(wanted, int(c.seviye)), pos)

func _set_wanted(level: int, pos: Vector3) -> void:
	var was := wanted
	wanted = clampi(level, 0, 3)
	last_seen = pos
	_lost_t = 0.0
	if wanted > was:
		_reinforce_t = 0.0
		Audio.play("whistle", -2.0, 0.7)
		if Game.world: Game.world.alert_civilians(pos, 60.0)
	changed.emit()

func _escape() -> void:
	wanted = 0
	pending.clear()
	_dismiss_lawmen()
	Game.notify.emit("Kanundan kurtuldun." + (" Başındaki ödül: $%d" % bounty if bounty > 0 else ""), "info")
	changed.emit()

func _dismiss_lawmen() -> void:
	for n in get_tree().get_nodes_in_group("lawman"):
		if is_instance_valid(n): n.leave()

func near_lawman(r := 30.0) -> bool:
	if Game.player == null: return false
	for n in get_tree().get_nodes_in_group("lawman"):
		if is_instance_valid(n) and n.state != Bandit.DEAD and n.global_position.distance_to(Game.player.global_position) < r:
			return true
	return false

## Teslim ol: parası yetiyorsa ödül ödenir, yetmezse hapis (her 20$ için 1 gün).
func surrender() -> bool:
	if wanted <= 0:
		return false
	if not near_lawman(35.0):
		Game.notify.emit("Teslim olmak için bir kanun memuruna yaklaş", "warn")
		return false
	var hud = Game.world.hud
	var debt := bounty
	var paid := mini(Game.money, debt)
	Game.add_money(-paid)
	var days := int(ceil(float(debt - paid) / 20.0))
	wanted = 0; bounty = 0; pending.clear()
	_dismiss_lawmen()
	Game.add_honor(2)
	var sp: Vector3 = Game.world.locations.spots.sheriff_door
	Game.player.respawn_at(sp + Vector3(0, 0.4, 2.0))
	if days > 0:
		Game.day += days
		Game.world.skip_time(-1.0)
		Game.hunger = maxf(30.0, Game.hunger - 20.0); Game.thirst = maxf(30.0, Game.thirst - 20.0)
		hud.dialog("Şerif Amos Reed", "%d gün hapis yattın. Ödülün tamamını ödeyemedin ama borcun kapandı. Kasabamda bir daha sorun çıkarma." % days, [["...", func(): pass]])
	else:
		hud.dialog("Şerif Amos Reed", "$%d ödül ödendi. Kayıtların temiz — şimdilik." % paid, [["Anlaşıldı.", func(): pass]])
	changed.emit()
	return true

func pay_bounty() -> bool:
	if bounty <= 0: return false
	if Game.money < bounty:
		Game.notify.emit("Ödülü ödemek için $%d gerekli" % bounty, "warn")
		return false
	Game.add_money(-bounty)
	bounty = 0
	_recognize_t = -1.0
	Game.add_rep("kanun", 5)
	changed.emit()
	return true

func on_player_death() -> void:
	if wanted > 0 or bounty > 0:
		var take := mini(Game.money, bounty)
		Game.money -= take
		bounty -= take
		wanted = 0
		pending.clear()
		_dismiss_lawmen()
		changed.emit()
