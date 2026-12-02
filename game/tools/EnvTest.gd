extends Node
## Çevre ve performans testi: farklı bölgelerde ekran görüntüsü + çizim/üçgen sayısı
func _ready() -> void:
	var w = Game.world
	while not w.ready_done:
		await get_tree().process_frame
	w.start_new_game()
	await get_tree().create_timer(1.0).timeout
	w.hud._intro_skip = true
	await get_tree().create_timer(3.0).timeout
	var p: Player = Game.player
	var spots := [["orman", Vector3(-300, 0, 60), PI * 0.25, 9.5], ["ova", Vector3(-60, 0, 150), PI * 0.8, 10.0],
		["nehir", Vector3(70, 0, 260), -PI * 0.4, 16.5], ["col", Vector3(300, 0, 150), PI * 1.1, 17.2],
		["kasaba", Vector3(60, 0, -30), -PI / 2.0, 11.0], ["kamp", Vector3(-175, 0, 140), PI * 0.9, 18.0]]
	for s in spots:
		var pos: Vector3 = s[1]
		pos.y = w.terrain.height_at(pos.x, pos.z) + 0.5
		p.global_position = pos
		p.yaw = s[2]; p.pitch = -0.08
		w.sky.current_time = s[3]
		w.grass.update_around(pos)
		await get_tree().create_timer(2.0).timeout
		await RenderingServer.frame_post_draw
		print("[Env] %s  çizim=%d  üçgen=%dk  nesne=%d" % [s[0], Performance.get_monitor(Performance.RENDER_TOTAL_DRAW_CALLS_IN_FRAME),
			Performance.get_monitor(Performance.RENDER_TOTAL_PRIMITIVES_IN_FRAME) / 1000, Performance.get_monitor(Performance.RENDER_TOTAL_OBJECTS_IN_FRAME)])
		get_viewport().get_texture().get_image().save_png("/tmp/env_%s.png" % s[0])
	get_tree().quit()
