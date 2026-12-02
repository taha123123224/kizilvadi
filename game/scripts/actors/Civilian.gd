class_name Civilian
extends CharacterBody3D
## Kasaba sakini: günlük rutin (sabah evden çıkar, gün içinde dolaşır / alışveriş yapar,
## akşam salonda sosyalleşir, gece evine girer), yağmurda saçak altına kaçar,
## silah sesinde kaçar, suç görürse tanık olur, oyuncuyu hatırlar.

enum { ROUTINE, FLEE, DEAD }
var state := ROUTINE
var rig: Node3D
var hp := 2
var home_door := Vector3.ZERO
var waypoints: Array = []      # gün içi dolaşma noktaları
var social_spot := Vector3.ZERO
var porches: Array = []
var speed := 1.3
var display := ""
var female := false
var cloth := Color.WHITE
var memory := ""               # "selam", "kiskirt", "soygun"
var _goal := Vector3.ZERO
var _hidden := false
var _think := 0.0
var _flee_from := Vector3.ZERO
var _flee_t := 0.0
var _idle_t := 0.0
var interact: Interact
var looted := false

func _ready() -> void:
	add_to_group("civilian")
	add_to_group("witness")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.33; cap.height = 1.75
	cs.shape = cap; cs.position.y = 0.88
	add_child(cs)
	rig = Rig.human(cloth, Color(0.18 + randf() * 0.2, 0.12, 0.08), not female, female)
	add_child(rig)
	interact = Interact.make(self, global_position + Vector3(0, 1.0, 0), "Konuş: " + display, _talk, 2.4)
	_goal = global_position
	_think = randf() * 2.0

func is_alive() -> bool:
	return state != DEAD

func _hour() -> float:
	return Game.world.get_time() if Game.world else 12.0

func _pick_goal() -> void:
	var h := _hour()
	var raining: bool = Game.world.weather.is_raining()
	if h >= 23.0 or h < 6.5:
		_goal = home_door; return
	if raining and not porches.is_empty():
		var best: Vector3 = porches[0]
		for p in porches:
			if p.distance_to(global_position) < best.distance_to(global_position): best = p
		_goal = best; return
	if h >= 19.5:
		_goal = social_spot + Vector3(randf_range(-3, 3), 0, randf_range(-2, 2)); return
	if _idle_t > 0.0: return
	_goal = waypoints[randi() % waypoints.size()] if not waypoints.is_empty() else home_door

func _physics_process(delta: float) -> void:
	if not Game.playing or state == DEAD or Game.world == null: return
	var pp: Vector3 = Game.player.global_position
	var dp := global_position.distance_to(pp)
	# uzaktayken düşünme sıklığını azalt (performans)
	if dp > 160.0 and state == ROUTINE:
		_think -= delta
		if _think > 0.0: return
		_think = 1.0
	if state == FLEE:
		_flee_t -= delta
		var away := global_position - _flee_from
		away.y = 0
		_walk_dir(away.normalized(), 5.5, delta)
		if _flee_t <= 0.0: state = ROUTINE
		return
	_think -= delta
	if _think <= 0.0:
		_think = 2.0
		_pick_goal()
	_idle_t -= delta
	var to := _goal - global_position
	to.y = 0
	var night_home := _goal == home_door and (_hour() >= 23.0 or _hour() < 6.5)
	if to.length() > 0.8:
		if _hidden: _set_hidden(false)
		_walk_dir(to.normalized(), speed, delta)
	else:
		if night_home:
			if not _hidden: _set_hidden(true)
			return
		if _idle_t <= 0.0 and _goal != social_spot:
			_idle_t = randf_range(4.0, 12.0)
		Rig.play(rig, "Idle")
		if dp < 5.0:
			var tp := pp - global_position
			rotation.y = lerp_angle(rotation.y, atan2(-tp.x, -tp.z), 4.0 * delta)

func _walk_dir(dir: Vector3, spd: float, delta: float) -> void:
	var np := global_position + dir * spd * delta
	np.y = Game.world.terrain.height_at(np.x, np.z)
	global_position = np
	rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
	Rig.play(rig, "Run" if spd > 3.0 else "Walk", spd / (4.4 if spd > 3.0 else 1.4))

func _set_hidden(h: bool) -> void:
	_hidden = h
	visible = not h
	interact.enabled = not h
	$CollisionShape3D.disabled = h

## Yakında silah sesi / suç
func scare(from: Vector3) -> void:
	if state == DEAD or _hidden: return
	state = FLEE
	_flee_from = from
	_flee_t = randf_range(6.0, 10.0)

func witnessed(pos: Vector3) -> void:
	scare(pos)

func take_damage(n: int, from = null) -> void:
	if state == DEAD: return
	hp -= n
	if from == Game.player:
		memory = "saldiri"
		if hp > 0:
			Law.report("saldiri", global_position, null)
	if hp <= 0:
		_die(from == Game.player)
	else:
		scare(from.global_position if from else global_position)

func _die(by_player: bool) -> void:
	state = DEAD
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap: ap.pause()
	var tw := create_tween()
	tw.tween_property(rig, "rotation:x", PI / 2.0, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(rig, "position:y", 0.25, 0.45)
	$CollisionShape3D.disabled = true
	interact.prompt = "Üstünü ara"
	interact.action = _loot
	if by_player:
		Law.report("cinayet", global_position, self)
	Game.world.alert_civilians(global_position, 40.0)
	# ölen sakin ertesi gün yerine yenisi gelir (kasaba boş kalmasın)
	var t2 := create_tween()
	t2.tween_interval(240.0)
	t2.tween_callback(queue_free)

func _loot() -> void:
	if looted: return
	looted = true
	interact.enabled = false
	Game.add_money(randi_range(1, 6))
	if randf() < 0.25: Game.add_item("cep_saati", 1)

func _greeting() -> String:
	if memory == "saldiri" or memory == "soygun":
		return "Sen... Bana saldıran adamsın! Uzak dur!"
	if Law.wanted > 0:
		return "Şerif! Şerif, burada aranan biri var!"
	if Game.masked:
		return "Yüzünü neden saklıyorsun bayım? Gözüm üzerinde."
	if Game.honor >= 40:
		return ["Bay Callahan! Kasabamızın sizin gibilere ihtiyacı var.", "Herkes kanyondaki işinizi konuşuyor. Sağ olun."][randi() % 2]
	if Game.honor <= -30:
		return ["Lütfen... Sorun istemiyorum.", "Çocuklarımı senin gibilerden uzak tutuyorum."][randi() % 2]
	if memory == "selam":
		return "Yine sen! İyi günler dostum."
	if Game.world.weather.is_raining():
		return "Bu yağmur hiç dinmeyecek mi..."
	return ["İyi günler.", "Sıcak bir gün, değil mi?", "Demiryolu gelirse burası çok değişecek.", "Salonda bu gece kart oynanıyor, duydum."][randi() % 4]

func _talk() -> void:
	if state == DEAD: return
	var hud = Game.world.hud
	hud.dialog(display, _greeting(), [
		["Selam ver", func():
			if memory == "": Game.add_rep("dust_hollow", 1)
			if memory != "saldiri": memory = "selam"],
		["Kışkırt", func():
			memory = "kiskirt" if memory != "saldiri" else memory
			Game.add_rep("dust_hollow", -1)
			hud.dialog(display, ["Bana mı dedin? Yürü git!", "Ne bakıyorsun? Defol!", "Şerife söyleyeceğim seni!"][randi() % 3], [["...", func(): pass]])],
		["Soy (silah çek)", func(): _rob()],
		["Ayrıl", func(): pass],
	])

func _rob() -> void:
	memory = "soygun"
	Game.add_money(randi_range(2, 9))
	if randf() < 0.3: Game.add_item("altin_yuzuk", 1)
	Law.report("soygun", global_position, null)
	scare(Game.player.global_position)
