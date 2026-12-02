class_name Bandit
extends CharacterBody3D
## Silahlı NPC. faction:
##  "bandit" — hikâye haydutları (Kızıl Kanyon)
##  "raider" — yol kesiciler / olay haydutları (yaklaşınca saldırır)
##  "bounty" — ödül hedefi (canı azalınca teslim olur, bağlanıp götürülebilir)
##  "law"    — kanun memurları (oyuncu aranıyorsa saldırır)
## Taktik: yan adım, siper için geri çekilme, mesafeye göre yaklaşma, ateş arası.

enum { IDLE, ALERT, DEAD, SURRENDER, CAPTIVE, LEAVING }
var state := IDLE
var hp := 3
var rig: Node3D
var home := Vector3.ZERO
var is_leader := false
var faction := "bandit"
var aggressive := false
var surrender_hp := 0
var display := ""
var on_surrender: Callable
var on_death: Callable
var _cd := 2.0
var _strafe := 1.0
var _strafe_t := 0.0
var muzzle: OmniLight3D
var interact: Interact
var looted := false
var unaware := true

func _ready() -> void:
	match faction:
		"bandit": add_to_group("bandit")
		"law":
			add_to_group("lawman")
			add_to_group("gunman")
		_: add_to_group("gunman")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	var cloth := Color(0.3, 0.27, 0.25)
	var hat := Color(0.08, 0.07, 0.06)
	match faction:
		"law": cloth = Color(0.24, 0.27, 0.34); hat = Color(0.14, 0.12, 0.1)
		"raider": cloth = Color(0.42, 0.16, 0.12)
		"bounty": cloth = Color(0.48, 0.38, 0.22); hat = Color(0.2, 0.12, 0.06)
	if is_leader: cloth = Color(0.5, 0.34, 0.24)
	rig = Rig.human(cloth, hat)
	add_child(rig)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1, 0.7, 0.35); muzzle.omni_range = 6.0; muzzle.light_energy = 0.0
	muzzle.position = Vector3(0, 1.4, -0.6)
	add_child(muzzle)
	if is_leader:
		hp = 4
	if display != "":
		var l := Label3D.new()
		l.text = display; l.font_size = 40; l.pixel_size = 0.004; l.position.y = 2.15
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 8
		l.modulate = Color(1.0, 0.75, 0.5) if faction != "law" else Color(0.75, 0.85, 1.0)
		l.visibility_range_end = 25.0
		add_child(l)
	rotation.y = randf() * TAU

func is_alive() -> bool:
	return state != DEAD

func _hostile(d: float) -> bool:
	match faction:
		"law": return Law.wanted > 0 and d < 70.0
		"raider", "bounty": return aggressive or d < 34.0
		_: return d < 32.0 and (Game.flags.get("bandits_hostile", false) or Game.quest_id == "eski_dostlar")

func _physics_process(delta: float) -> void:
	if not Game.playing or state == DEAD:
		return
	muzzle.light_energy = move_toward(muzzle.light_energy, 0.0, delta * 40.0)
	var p := Game.player
	if p == null: return
	var to := p.global_position - global_position
	var d := to.length()
	match state:
		IDLE:
			Rig.play(rig, "Idle")
			if _hostile(d):
				alert()
			_gravity_move(Vector3.ZERO, delta)
			return
		SURRENDER:
			Rig.play(rig, "Idle")
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 4.0 * delta)
			_gravity_move(Vector3.ZERO, delta)
			return
		CAPTIVE:
			# bağlı esir: oyuncuyu takip eder, çok geride kalırsa yetişir
			if d > 30.0:
				global_position = p.global_position - p.global_basis.z * -3.0 + Vector3(1.5, 0.5, 0)
			var mv := Vector3.ZERO
			if d > 3.2:
				mv = Vector3(to.x, 0, to.z).normalized() * clampf(d * 1.4, 1.5, 9.0)
				rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 8.0 * delta)
			_gravity_move(mv, delta)
			Rig.play(rig, "Walk" if mv.length() > 0.5 and mv.length() < 4.0 else ("Run" if mv.length() >= 4.0 else "Idle"), maxf(mv.length() / 2.0, 0.6))
			return
		LEAVING:
			var away := (global_position - p.global_position)
			away.y = 0
			_gravity_move(away.normalized() * 3.0, delta)
			rotation.y = lerp_angle(rotation.y, atan2(-away.x, -away.z), 4.0 * delta)
			Rig.play(rig, "Walk")
			if d > 140.0: queue_free()
			return
	# ALERT
	if faction == "law" and Law.wanted == 0:
		leave(); return
	unaware = false
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 6.0 * delta)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.0, 2.6)
		_strafe = [-1.0, 1.0, 0.0][randi() % 3]
	var side := global_basis.x * _strafe * 2.4
	var approach := Vector3.ZERO
	var far_d := 40.0 if faction == "law" else 26.0
	if d > far_d: approach = to.normalized() * (5.0 if faction == "law" else 3.5)
	elif d < 9.0: approach = -to.normalized() * 2.0
	var mv2 := side + approach
	mv2.y = 0
	var leash := 30.0 if faction == "bandit" else 140.0
	if home.distance_to(global_position) > leash:
		mv2 = (home - global_position).normalized() * 3.0
	_gravity_move(mv2, delta)
	Rig.play(rig, ("Run" if mv2.length() > 4.0 else "Walk") if mv2.length() > 0.5 else "Idle", 1.2)
	_cd -= delta
	if _cd <= 0.0 and d < 60.0:
		_cd = randf_range(1.3, 2.4)
		_shoot(p, d)

func _gravity_move(v: Vector3, delta: float) -> void:
	velocity.x = v.x; velocity.z = v.z
	velocity.y = -2.0 if is_on_floor() else velocity.y - 20.0 * delta
	move_and_slide()

func _shoot(p: Node3D, d: float) -> void:
	muzzle.light_energy = 5.0
	Audio.play_3d("gunshot", global_position + Vector3(0, 1.4, 0), 2.0, 200.0, 0.9)
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit and hit.collider != p:
		return
	var chance := clampf(0.75 - d / 70.0, 0.12, 0.7)
	if p.velocity.length() > 5.0: chance *= 0.6
	if p.get("crouching"): chance *= 0.8
	if Engine.time_scale < 0.9: chance *= 0.5
	if randf() < chance:
		p.take_damage(randf_range(7.0, 13.0))

func alert() -> void:
	if state == IDLE:
		state = ALERT
		_cd = randf_range(0.8, 2.0)

func leave() -> void:
	if state == DEAD or state == CAPTIVE: return
	state = LEAVING

func witnessed(_pos: Vector3) -> void:
	pass

func take_damage(n: int, from = null) -> void:
	if state == DEAD or state == SURRENDER or state == CAPTIVE:
		return
	if faction == "law" and Law.wanted == 0 and from == Game.player:
		Law.report("saldiri", global_position, self, true)
	alert()
	hp -= n
	if is_leader and hp <= 1 and faction == "bandit":
		state = SURRENDER
		Story.on_event("leader_surrender", {"node": self})
		return
	if surrender_hp > 0 and hp <= surrender_hp and hp > 0:
		state = SURRENDER
		Game.notify.emit("%s teslim oldu! (E: Bağla)" % (display if display != "" else "Haydut"), "info")
		interact = Interact.make(self, global_position + Vector3(0, 1.0, 0), "Bağla ve götür", _capture, 3.0)
		if on_surrender.is_valid(): on_surrender.call(self)
		return
	if hp <= 0:
		die()

func _capture() -> void:
	state = CAPTIVE
	interact.enabled = false
	$CollisionShape3D.disabled = true
	Game.notify.emit("Esiri şerife götür", "info")

## Sessiz infaz (çömelmiş + habersiz)
func stealth_kill() -> void:
	hp = 0
	die()

func die() -> void:
	if state == DEAD: return
	var was_law := faction == "law"
	state = DEAD
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap: ap.pause()
	var tw := create_tween()
	tw.tween_property(rig, "rotation:x", PI / 2.0, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(rig, "position:y", 0.25, 0.45)
	$CollisionShape3D.disabled = true
	if was_law:
		Law.report("memur", global_position, self, true)
	else:
		Game.bandits_killed += 1
	interact = Interact.make(self, global_position + Vector3(0, 0.5, 0), "Üstünü ara", _loot, 2.4)
	if on_death.is_valid(): on_death.call(self)
	if faction == "bandit":
		Story.on_event("bandit_killed", {"leader": is_leader})
	# ceset bir süre sonra kaybolur (hikâye haydutları hariç)
	if faction != "bandit":
		var t2 := create_tween()
		t2.tween_interval(180.0)
		t2.tween_callback(queue_free)

func _loot() -> void:
	if looted: return
	looted = true
	interact.enabled = false
	Game.add_money(randi_range(2, 7))
	Game.add_item("mermi", randi_range(2, 5))
	if faction == "law":
		Game.add_item("tufek_mermisi", randi_range(3, 6))
	elif faction == "bounty":
		Game.add_item("av_kaniti", 1)
	if randf() < 0.4:
		Game.add_item("kuru_et", 1)
	if randf() < 0.15:
		Game.add_item(["cep_saati", "altin_yuzuk", "hazine_haritasi"][randi() % 3], 1)
	if randf() < 0.3 and faction == "raider":
		Game.add_item("sacma", randi_range(2, 4))
