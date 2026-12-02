class_name Horse
extends CharacterBody3D
## Oyuncunun atı: ıslıkla (H) gelir, E ile binilir, Shift ile dörtnala koşar.

const MODEL_YAW := 0.0     # model yanlış yöne bakıyorsa PI yap
var rig: Node3D
var ridden := false
var target: Node3D = null
var stamina := 100.0
var speed := 0.0
var _hoof_t := 0.0
var _turn := 0.0
var interact: Interact

func _ready() -> void:
	add_to_group("horse")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var bs := BoxShape3D.new(); bs.size = Vector3(0.7, 1.3, 2.1)
	cs.shape = bs
	cs.position.y = 1.0
	add_child(cs)
	rig = Rig.horse(Color(0.62, 0.42, 0.28), 1.75)
	rig.rotation.y = MODEL_YAW
	add_child(rig)
	_saddle()
	interact = Interact.make(self, global_position + Vector3(0, 1.0, 0), "Ata bin", _on_mount, 2.6)
	floor_max_angle = deg_to_rad(48)

func _saddle() -> void:
	var s := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = Vector3(0.62, 0.14, 0.75)
	s.mesh = b
	s.material_override = Fallback.mat(Color(0.25, 0.14, 0.08), 0.6)
	s.position = Vector3(0, 1.3, 0.1)
	add_child(s)
	var blanket := MeshInstance3D.new()
	var bb := BoxMesh.new(); bb.size = Vector3(0.75, 0.04, 0.95)
	blanket.mesh = bb
	blanket.material_override = Fallback.mat(Color(0.55, 0.15, 0.1), 0.95)
	blanket.position = Vector3(0, 1.24, 0.1)
	add_child(blanket)

func _on_mount() -> void:
	var p := Game.player
	if p: p.mount(self)

func saddle_position() -> Vector3:
	return global_position + global_basis.y * 0.42 + global_basis.z * 0.1

func call_to(t: Node3D) -> void:
	if ridden: return
	target = t
	if global_position.distance_to(t.global_position) > 150.0:
		# çok uzaktaysa yakına ışınla (görünmeden)
		var p := t.global_position - t.global_basis.z * -25.0 + Vector3(18, 0, 18)
		global_position = Vector3(p.x, Game.world.terrain.height_at(p.x, p.z) + 0.2, p.z)
	Audio.play_3d("neigh", global_position, -2.0, 120.0)

func drive(input: Vector2, cam_yaw: float, gallop: bool, delta: float) -> void:
	var want := 0.0
	if input.y < -0.1: want = 6.5
	if input.y < -0.1 and gallop and stamina > 2.0: want = 14.0
	if input.y > 0.1: want = -2.0
	speed = move_toward(speed, want, (9.0 if want > speed else 12.0) * delta)
	if gallop and want > 10.0:
		stamina = maxf(0.0, stamina - 8.0 * delta)
	else:
		stamina = minf(100.0, stamina + 6.0 * delta)
	# yön: kamera yönüne doğru dön + A/D ile dümen
	var steer := -input.x * 1.8
	if input.length() > 0.1 and absf(speed) > 0.5:
		var desired := cam_yaw + steer * 0.4
		rotation.y = lerp_angle(rotation.y, desired, 2.2 * delta)
	elif absf(speed) <= 0.5:
		rotation.y += steer * delta
	_move(delta)

func _physics_process(delta: float) -> void:
	if not Game.playing:
		return
	interact.enabled = not ridden
	if not ridden:
		if target and is_instance_valid(target):
			var to := target.global_position - global_position
			to.y = 0
			var d := to.length()
			if d > 4.0:
				speed = move_toward(speed, 8.0 if d > 20.0 else 3.5, 6.0 * delta)
				rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 3.0 * delta)
			else:
				speed = move_toward(speed, 0.0, 8.0 * delta)
				if absf(speed) < 0.1: target = null
		else:
			speed = move_toward(speed, 0.0, 6.0 * delta)
		_move(delta)

func _move(delta: float) -> void:
	var fwd := -global_basis.z
	velocity.x = fwd.x * speed
	velocity.z = fwd.z * speed
	if is_on_floor():
		velocity.y = -1.0
	else:
		velocity.y -= 20.0 * delta
	move_and_slide()
	# eğime göre gövdeyi yatır
	var n: Vector3 = Game.world.terrain.normal_at(global_position.x, global_position.z)
	var pitch_t := asin(clampf(n.dot(-fwd) * -1.0, -0.5, 0.5))
	rig.rotation.x = lerpf(rig.rotation.x, -pitch_t, 5.0 * delta)
	# animasyon: hıza göre galop, dururken durdur
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap:
		if absf(speed) < 0.3:
			ap.speed_scale = move_toward(ap.speed_scale, 0.0, delta * 3.0)
		else:
			ap.speed_scale = clampf(absf(speed) / 9.0, 0.35, 1.5)
	if absf(speed) > 1.0 and is_on_floor():
		_hoof_t -= delta * absf(speed)
		if _hoof_t <= 0.0:
			_hoof_t = 1.6
			Audio.play_3d("hoof", global_position, -6.0, 50.0)
	if global_position.y < -60.0:
		global_position = Game.world.locations.spots["horse_camp"] + Vector3(0, 2, 0)
