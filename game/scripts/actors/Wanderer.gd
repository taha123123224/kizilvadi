class_name Wanderer
extends CharacterBody3D
## Dinamik olay karakteri (yaralı yolcu, gezgin satıcı, soyulan yolcu, kayıp yolcu, düellocu).
## Davranış Events tarafından belirlenir; burada yürüme/takip/ölüm ve etkileşim var.

var display := "Yolcu"
var cloth := Color(0.5, 0.42, 0.32)
var female := false
var rig: Node3D
var interact: Interact
var on_talk: Callable
var follow: Node3D = null
var dead := false
var pose := "Idle"
var pose_speed := 1.0
var hp := 2
var friendly_fire_is_crime := true

func _ready() -> void:
	add_to_group("wanderer")
	add_to_group("witness")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.33; cap.height = 1.75
	cs.shape = cap; cs.position.y = 0.88
	add_child(cs)
	rig = Rig.human(cloth, Color(0.2, 0.14, 0.09), not female, female)
	add_child(rig)
	var l := Label3D.new()
	l.text = display; l.font_size = 40; l.pixel_size = 0.004; l.position.y = 2.15
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED; l.outline_size = 8
	l.modulate = Color(0.95, 0.9, 0.75); l.visibility_range_end = 16.0
	add_child(l)
	interact = Interact.make(self, global_position + Vector3(0, 1.0, 0), "Konuş: " + display, func(): if on_talk.is_valid(): on_talk.call(self), 2.8)
	Rig.play(rig, pose)

func is_alive() -> bool:
	return not dead

func witnessed(_p: Vector3) -> void:
	pass

func _physics_process(delta: float) -> void:
	if dead or not Game.playing: return
	var p := Game.player
	if p == null: return
	var to := p.global_position - global_position
	to.y = 0
	var d := to.length()
	if follow:
		if d > 45.0:
			var back: Vector3 = p.global_position + p.global_basis.z * 4.0
			global_position = Vector3(back.x, Game.world.terrain.height_at(back.x, back.z), back.z)
			return
		if d > 3.5:
			var spd := clampf(d * 1.2, 1.4, 8.5)
			var np := global_position + to.normalized() * spd * delta
			np.y = Game.world.terrain.height_at(np.x, np.z)
			global_position = np
			rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 8.0 * delta)
			Rig.play(rig, "Run" if spd > 3.5 else "Walk", spd / (4.4 if spd > 3.5 else 1.4))
			return
		Rig.play(rig, "Idle")
		return
	Rig.play(rig, pose, pose_speed)
	if d < 6.0:
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 3.0 * delta)

func take_damage(n: int, from = null) -> void:
	if dead: return
	hp -= n
	if hp <= 0:
		die(from == Game.player)

func die(by_player := false) -> void:
	if dead: return
	dead = true
	follow = null
	var ap: AnimationPlayer = rig.get_meta("anim")
	if ap: ap.pause()
	var tw := create_tween()
	tw.tween_property(rig, "rotation:x", PI / 2.0, 0.45)
	tw.parallel().tween_property(rig, "position:y", 0.25, 0.45)
	$CollisionShape3D.disabled = true
	interact.prompt = "Üstünü ara"
	interact.action = func():
		interact.enabled = false
		Game.add_money(randi_range(1, 8))
	if by_player and friendly_fire_is_crime:
		Law.report("cinayet", global_position, self)
	Events.on_wanderer_died(self, by_player)
	var t2 := create_tween()
	t2.tween_interval(150.0)
	t2.tween_callback(queue_free)
