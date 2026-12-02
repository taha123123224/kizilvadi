extends Node3D
## Karakter + animasyon aktarım testi
func _ready() -> void:
	var env := WorldEnvironment.new(); env.environment = Environment.new()
	env.environment.background_mode = Environment.BG_COLOR; env.environment.background_color = Color(0.5, 0.55, 0.6)
	env.environment.ambient_light_source = Environment.AMBIENT_SOURCE_COLOR; env.environment.ambient_light_color = Color(0.6, 0.6, 0.6)
	add_child(env)
	var sun := DirectionalLight3D.new(); sun.rotation_degrees = Vector3(-40, 30, 0); add_child(sun)
	var cam := Camera3D.new(); cam.position = Vector3(0, 1.1, 4.2); add_child(cam); cam.look_at(Vector3(0, 0.95, 0))
	var anims := ["Idle", "Walk", "Jog_Fwd", "Sprint"]
	for i in anims.size():
		var r := Rig.human(Color(1, 1, 1), Color(0.25, 0.17, 0.1))
		add_child(r)
		r.position = Vector3(-2.4 + i * 1.6, 0, 0)
		r.rotation.y = 0.6
		Rig.play(r, "ual/" + anims[i])
	await get_tree().create_timer(1.3).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/chartest.png")
	get_tree().quit()
