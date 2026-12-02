class_name NPC
extends CharacterBody3D
## Konuşulabilir ana karakter. Günlük programı (schedule) vardır: saate göre iş yerine gider,
## mola verir, gece evine/çadırına girer. Oyuncuya yaklaşınca döner. E ile Story.talk(npc_id).
## Hikâye karakterleri ölümsüzdür ama saldırıyı hatırlar ve suç olarak bildirir.

var npc_id := ""
var display_name := ""
var rig: Node3D
var interact: Interact
var home := Vector3.ZERO
var face_yaw := 0.0
## [[başlangıç_saati, konum, yön, "gizli"|""], ...] saate göre sıralı
var schedule: Array = []
var _goal := Vector3.ZERO
var _goal_yaw := 0.0
var _goal_hidden := false
var _hidden := false
var _think := 0.0
var _hurt_t := 0.0

func setup(id: String, nm: String, _cloth: Color, _hat: Color, pos: Vector3, yaw := 0.0) -> void:
	npc_id = id
	display_name = nm
	home = pos
	face_yaw = yaw

func _ready() -> void:
	add_to_group("npc")
	add_to_group("witness")
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap; cs.position.y = 0.9
	add_child(cs)
	global_position = home
	rotation.y = face_yaw
	_goal = home; _goal_yaw = face_yaw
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

func is_alive() -> bool:
	return true

func is_available() -> bool:
	return not _hidden

func witnessed(_pos: Vector3) -> void:
	pass

func take_damage(_n: int, from = null) -> void:
	if from != Game.player or _hurt_t > 0.0: return
	_hurt_t = 3.0
	var mem: Dictionary = Game.flags.get("npc_mem", {})
	mem[npc_id] = "saldiri"
	Game.flags["npc_mem"] = mem
	Law.report("saldiri", global_position, null)
	Game.notify.emit("%s sana saldırdığını unutmayacak" % display_name, "honor_down")

func _current_entry() -> Array:
	if schedule.is_empty(): return []
	var h: float = Game.world.get_time() if Game.world else 12.0
	var cur: Array = schedule[schedule.size() - 1]
	for e in schedule:
		if h >= float(e[0]): cur = e
	return cur

func _physics_process(delta: float) -> void:
	_hurt_t -= delta
	var p := Game.player
	_think -= delta
	if _think <= 0.0 and Game.playing:
		_think = 1.5
		var e := _current_entry()
		if not e.is_empty():
			_goal = e[1]; _goal_yaw = float(e[2]); _goal_hidden = e.size() > 3 and e[3] == "gizli"
	var to := _goal - global_position
	to.y = 0
	if to.length() > 0.7 and Game.playing:
		if _hidden: _set_hidden(false)
		var dir := to.normalized()
		var np := global_position + dir * 1.5 * delta
		np.y = Game.world.terrain.height_at(np.x, np.z) if Game.world else np.y
		global_position = np
		rotation.y = lerp_angle(rotation.y, atan2(-dir.x, -dir.z), 8.0 * delta)
		if rig: Rig.play(rig, "Walk", 1.05)
		return
	if _goal_hidden and not _hidden:
		_set_hidden(true)
	elif not _goal_hidden and _hidden:
		_set_hidden(false)
	if rig: Rig.play(rig, "Idle")
	if p and p.global_position.distance_to(global_position) < 6.0:
		var tp := p.global_position - global_position
		rotation.y = lerp_angle(rotation.y, atan2(-tp.x, -tp.z), 4.0 * delta)
	else:
		rotation.y = lerp_angle(rotation.y, _goal_yaw, 2.0 * delta)

func _set_hidden(h: bool) -> void:
	_hidden = h
	visible = not h
	interact.enabled = not h
	$CollisionShape3D.disabled = h
