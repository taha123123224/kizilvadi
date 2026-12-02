class_name Animal
extends CharacterBody3D
## Geyik: otlar, dolaşır, tehlikede kaçar. Vurulunca yere düşer ve postu yüzülebilir.

enum { GRAZE, WALK, FLEE, DEAD }
var state := GRAZE
var hp := 2
var rig: Node3D
var _t := 0.0
var _heading := 0.0
var _speed := 0.0
var _flee_from := Vector3.ZERO
var interact: Interact
var skinned := false
var legendary := false
var hits := 0
var best_quality := 1

func _ready() -> void:
	add_to_group("animal")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var bs := BoxShape3D.new(); bs.size = Vector3(0.6, 1.1, 1.6)
	cs.shape = bs
	cs.position.y = 0.85
	add_child(cs)
	rig = Rig.horse(Color(0.93, 0.92, 0.88) if legendary else Color(0.78, 0.55, 0.36), 1.6 if legendary else 1.35)
	add_child(rig)
	if legendary:
		hp = 6
		add_to_group("legendary")
		var l := Label3D.new()
		l.text = "Efsanevi Ak Geyik"; l.font_size = 44; l.pixel_size = 0.004; l.position.y = 2.4
		l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 8; l.modulate = Color(1, 0.9, 0.6)
		l.visibility_range_end = 40.0
		add_child(l)
	_antlers()
	_heading = randf() * TAU
	_t = randf_range(2, 6)

func _antlers() -> void:
	var m := Fallback.mat(Color(0.75, 0.68, 0.55), 0.7)
	var model: Node3D = rig.get_meta("model")
	var b := Rig._aabb(rig)
	# başın yaklaşık konumu: modelin en yüksek ve en önde kısmı
	var head := Vector3(0, b.position.y + b.size.y * 0.95, b.position.z + b.size.z * 0.1)
	for side in [-1, 1]:
		for k in 3:
			var mi := MeshInstance3D.new()
			var c := CylinderMesh.new(); c.top_radius = 0.008; c.bottom_radius = 0.02; c.height = 0.32 - k * 0.07
			mi.mesh = c; mi.material_override = m
			mi.position = head + Vector3(side * (0.07 + k * 0.05), 0.12 + k * 0.08, k * 0.03)
			mi.rotation = Vector3(-0.3, 0, side * (0.5 + k * 0.2))
			rig.add_child(mi)

func _physics_process(delta: float) -> void:
	if state == DEAD or not Game.playing:
		return
	_t -= delta
	match state:
		GRAZE:
			_speed = move_toward(_speed, 0.0, 3.0 * delta)
			if _t <= 0.0:
				state = WALK; _t = randf_range(3, 7); _heading += randf_range(-1.2, 1.2)
		WALK:
			_speed = move_toward(_speed, 1.3, 2.0 * delta)
			if _t <= 0.0:
				state = GRAZE; _t = randf_range(4, 10)
		FLEE:
			var away := global_position - _flee_from
			_heading = lerp_angle(_heading, atan2(-away.x, -away.z), 3.0 * delta)
			_speed = move_toward(_speed, 11.0, 10.0 * delta)
			if _t <= 0.0:
				state = WALK; _t = 3.0
	# oyuncuya yaklaşırsa ürker (eğilerek/yürüyerek yaklaşmak daha kolay)
	var p := Game.player
	if p and state != FLEE:
		var d := global_position.distance_to(p.global_position)
		var spook := 14.0 if p.velocity.length() < 3.0 else 30.0
		if p.get("crouching"): spook = 7.0
		if p.mounted: spook = 38.0
		if legendary: spook *= 1.5
		if d < spook:
			startle(p.global_position)
	# su veya dik yamaçtan kaçın
	var nx := global_position - Vector3(sin(_heading), 0, cos(_heading)) * 3.0
	var t: Terrain = Game.world.terrain
	if t.river_distance(nx.x, nx.z) < 10.0 or t.normal_at(nx.x, nx.z).y < 0.75:
		_heading += PI * 0.6
	rotation.y = lerp_angle(rotation.y, _heading, 4.0 * delta)
	var fwd := -global_basis.z
	velocity = Vector3(fwd.x * _speed, -2.0 if is_on_floor() else velocity.y - 20.0 * delta, fwd.z * _speed)
	move_and_slide()
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap:
		ap.speed_scale = 0.0 if _speed < 0.2 else clampf(_speed / 8.0, 0.25, 1.4)

func startle(from: Vector3) -> void:
	if state == DEAD: return
	state = FLEE
	_flee_from = from
	_t = randf_range(6, 10)

func take_damage(n: int, from = null) -> void:
	if state == DEAD: return
	hits += 1
	if from == Game.player and Game.player.has_method("weapon_quality"):
		best_quality = Game.player.weapon_quality() - (hits - 1)
	hp -= n
	if hp <= 0:
		_die()
	elif from:
		startle(from.global_position)

func _die() -> void:
	state = DEAD
	_speed = 0.0
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap: ap.speed_scale = 0.0
	var tw := create_tween()
	tw.tween_property(rig, "rotation:z", PI / 2.0, 0.6).set_trans(Tween.TRANS_QUAD)
	tw.parallel().tween_property(rig, "position:y", 0.35, 0.6)
	$CollisionShape3D.disabled = true
	interact = Interact.make(self, global_position + Vector3(0, 0.6, 0), "Postunu yüz", _skin, 2.8)
	if not legendary: Game.deer_killed += 1
	Game.world.last_kill_pos = global_position
	Story.on_event("deer_killed", {})

func _skin() -> void:
	if skinned: return
	skinned = true
	interact.enabled = false
	Game.add_item("cig_et", 3 if legendary else 2)
	if legendary:
		Game.add_item("efsane_post", 1)
		Events.legend_hunted()
	else:
		var q := clampi(best_quality, 0, 2)
		Game.add_item(["deri_kotu", "deri", "deri_iyi"][q], 1)
		if q == 2: Game.unlock("temiz_atis")
	Game.stat_add("post")
	Story.on_event("deer_skinned", {})
	var tw := create_tween()
	tw.tween_interval(40.0)
	tw.tween_callback(queue_free)
