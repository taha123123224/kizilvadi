class_name NPC
extends CharacterBody3D
## Konuşulabilir karakter. Yakına gelince oyuncuya döner; E ile Story.talk(npc_id) çağrılır.

var npc_id := ""
var display_name := ""
var rig: Node3D
var interact: Interact
var home := Vector3.ZERO
var face_yaw := 0.0

func setup(id: String, nm: String, cloth: Color, hat: Color, pos: Vector3, yaw := 0.0) -> void:
	npc_id = id
	display_name = nm
	home = pos
	face_yaw = yaw

func _ready() -> void:
	add_to_group("npc")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	global_position = home
	rotation.y = face_yaw
	var l := Label3D.new()
	l.text = display_name
	l.font_size = 42
	l.pixel_size = 0.004
	l.position.y = 2.15
	l.billboard = BaseMaterial3D.BILLBOARD_ENABLED
	l.outline_size = 8
	l.modulate = Color(0.95, 0.9, 0.75)
	l.visibility_range_end = 14.0
	add_child(l)
	interact = Interact.make(self, global_position + Vector3(0, 1.0, 0), "Konuş: " + display_name, func(): Story.talk(npc_id), 2.8)

func set_look(cloth: Color, hat: Color, with_hat := true, female := false) -> void:
	rig = Rig.human(cloth, hat, with_hat, female)
	add_child(rig)

func _physics_process(delta: float) -> void:
	var p := Game.player
	if p and p.global_position.distance_to(global_position) < 6.0:
		var to := p.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-to.x, -to.z), 4.0 * delta)
	else:
		rotation.y = lerp_angle(rotation.y, face_yaw, 2.0 * delta)
