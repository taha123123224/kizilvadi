extends Node
## Arayüz görsel testi: farklı çözünürlükte menü/envanter/duraklatma ekran görüntüleri
var out := "/tmp/ui_"
func _ready() -> void:
	var w = Game.world
	while not w.ready_done:
		await get_tree().process_frame
	await _wait(2.5)
	await _shot("1_menu")
	w.hud._menu_page("Kontroller", w.hud._controls_text())
	await _shot("2_kontroller")
	w.hud.menu_sub.visible = false
	w.start_new_game()
	await _wait(2.0)
	await _shot("3_intro")
	w.hud._intro_skip = true
	await _wait(3.0)
	w.sky.current_time = 9.5
	var p: Player = Game.player
	p.yaw = 2.6
	await _wait(5.5)
	await _shot("4_oyun_ipucu")
	w.hud.toggle_inventory()
	w.hud._select_item("bandaj")
	await _shot("5_envanter")
	w.hud.toggle_inventory()
	w.hud.toggle_pause()
	await _shot("6_duraklat")
	w.hud.toggle_pause()
	Story.talk("ezra")
	await _shot("7_diyalog")
	w.hud.dialog_panel.visible = false; w.hud._close_ui()
	# nişan pozu
	p.global_position = w.locations.spots.town + Vector3(-20, 0.5, 2)
	p.yaw = -PI / 2.0; p.pitch = -0.05
	w.sky.current_time = 11.0
	await _wait(1.0)
	Input.action_press("aim")
	await _wait(1.0)
	await _shot("8_nisan")
	Input.action_release("aim")
	await _wait(0.6)
	p.global_position = w.locations.spots.town + Vector3(-45, 0.5, 0)
	p.yaw = -PI / 2.0; p.pitch = -0.12
	await _wait(2.0)
	await _shot("9_kasaba")
	Story.talk("store")
	await _shot("10_dukkan")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(0.8).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png(out + n + ".png")
	print("[UI] ", n)
