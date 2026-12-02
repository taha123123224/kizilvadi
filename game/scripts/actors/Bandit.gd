class_name Bandit
extends CharacterBody3D
## Haydut: kampında bekler; oyuncuyu görünce ya da silah sesini duyunca saldırır.

enum { IDLE, ALERT, DEAD, SURRENDER }
var state := IDLE
var hp := 3
var rig: Node3D
var home := Vector3.ZERO
var is_leader := false
var _cd := 2.0
var _strafe := 1.0
var _strafe_t := 0.0
var muzzle: OmniLight3D
var interact: Interact
var looted := false

func _ready() -> void:
	add_to_group("bandit")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	rig = Rig.human(Color(0.42, 0.36, 0.34) if not is_leader else Color(0.6, 0.45, 0.4), Color(0.08, 0.07, 0.06))
	add_child(rig)
	muzzle = OmniLight3D.new()
	muzzle.light_color = Color(1, 0.7, 0.35); muzzle.omni_range = 6.0; muzzle.light_energy = 0.0
	muzzle.position = Vector3(0, 1.4, -0.6)
	add_child(muzzle)
	if is_leader:
		hp = 4
	rotation.y = randf() * TAU

func _physics_process(delta: float) -> void:
	if not Game.playing or state == DEAD:
		return
	muzzle.light_energy = move_toward(muzzle.light_energy, 0.0, delta * 40.0)
	var p := Game.player
	if p == null: return
	var to := p.global_position - global_position
	var d := to.length()
	if state == IDLE:
		Rig.play(rig, "Idle")
		if d < 32.0 and Game.flags.get("bandits_hostile", false):
			alert()
		elif d < 32.0 and Game.quest_id == "eski_dostlar":
			alert()
		_gravity_move(Vector3.ZERO, delta)
		return
	if state == SURRENDER:
		Rig.play(rig, "Idle")
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 4.0 * delta)
		_gravity_move(Vector3.ZERO, delta)
		return
	# ALERT: oyuncuya dön, yan adımlarla hareket et, ateş et
	rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 6.0 * delta)
	_strafe_t -= delta
	if _strafe_t <= 0.0:
		_strafe_t = randf_range(1.0, 2.6)
		_strafe = [-1.0, 1.0, 0.0][randi() % 3]
	var side := global_basis.x * _strafe * 2.4
	var approach := Vector3.ZERO
	if d > 26.0: approach = to.normalized() * 3.5
	elif d < 9.0: approach = -to.normalized() * 2.0
	var mv := side + approach
	mv.y = 0
	if home.distance_to(global_position) > 30.0:
		mv = (home - global_position).normalized() * 3.0
	_gravity_move(mv, delta)
	Rig.play(rig, "Walk" if mv.length() > 0.5 else "Idle", 1.2)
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
	# görüş hattı kontrolü
	var space := get_world_3d().direct_space_state
	var q := PhysicsRayQueryParameters3D.create(global_position + Vector3(0, 1.5, 0), p.global_position + Vector3(0, 1.2, 0))
	q.exclude = [get_rid()]
	var hit := space.intersect_ray(q)
	if hit and hit.collider != p:
		return
	var chance := clampf(0.75 - d / 70.0, 0.12, 0.7)
	if p.velocity.length() > 5.0: chance *= 0.6
	if randf() < chance:
		p.take_damage(randf_range(7.0, 13.0))

func alert() -> void:
	if state == IDLE:
		state = ALERT
		_cd = randf_range(0.8, 2.0)

func take_damage(n: int, _from = null) -> void:
	if state == DEAD: return
	if state == SURRENDER:
		return
	alert()
	hp -= n
	if is_leader and hp <= 1:
		state = SURRENDER
		Story.on_event("leader_surrender", {"node": self})
		return
	if hp <= 0:
		die()

func die() -> void:
	state = DEAD
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap: ap.pause()
	var tw := create_tween()
	tw.tween_property(rig, "rotation:x", PI / 2.0, 0.45).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(rig, "position:y", 0.25, 0.45)
	$CollisionShape3D.disabled = true
	Game.bandits_killed += 1
	interact = Interact.make(self, global_position + Vector3(0, 0.5, 0), "Üstünü ara", _loot, 2.4)
	Story.on_event("bandit_killed", {"leader": is_leader})

func _loot() -> void:
	if looted: return
	looted = true
	interact.enabled = false
	Game.add_money(randi_range(2, 7))
	Game.add_item("mermi", randi_range(2, 5))
	if randf() < 0.4:
		Game.add_item("kuru_et", 1)
