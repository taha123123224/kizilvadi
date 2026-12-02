extends Node
## Geliştirici testi: oyunu otomatik oynatır, hikâye akışını dener, ekran görüntüsü alır.
## Çalıştırma: godot --path . -- --autostart --test

var shots := []
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	while Game.world.hud.intro_layer.visible:
		Game.world.hud._intro_skip = true
		await get_tree().create_timer(0.5).timeout
	var w = Game.world
	var p: Player = Game.player
	print("[Test] oyuncu: ", p.global_position, " zemin: ", w.terrain.height_at(p.global_position.x, p.global_position.z))
	w.sky.current_time = 9.0
	await _wait(2.0)
	print("[Test] 2 sn sonra oyuncu: ", p.global_position, " on_floor=", p.is_on_floor())
	await _shot("01_kamp")
	# Görev 1
	Story.talk("ezra"); await _wait(0.5); _choose(0); await _wait(0.5); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	Game.use_item("bandaj")
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	# odun topla
	for i in 3:
		var f = w.nearest_firewood()
		p.global_position = f + Vector3(0, 0.6, 0)
		await _wait(0.4)
		var it = _nearest_interact()
		if it: it.activate()
		await _wait(0.2)
	print("[Test] odun=", Game.count("odun"), " görev: ", Game.quest_id, " ", Game.quest_step)
	p.global_position = w.locations.spots.camp + Vector3(2, 0.5, 2)
	await _wait(0.4)
	w.locations.camp_fire._on_interact()
	print("[Test] ateş: ", w.locations.camp_fire.lit, " görev: ", Game.quest_id, " ", Game.quest_step)
	Story.talk("ezra"); await _wait(0.3); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step, " mermi=", Game.count("mermi"))
	await _shot("02_kamp_ates")
	# av
	var deer = null
	for a in get_tree().get_nodes_in_group("animal"):
		deer = a; break
	if deer:
		p.global_position = deer.global_position + Vector3(5, 1, 0)
		p.yaw = PI / 2.0
		w.sky.current_time = 10.0
		await _wait(0.5)
		await _shot("03_geyik")
		deer.take_damage(2, p)
		await _wait(1.0)
		deer.interact.activate()
	print("[Test] et=", Game.count("cig_et"), " deri=", Game.count("deri"), " görev: ", Game.quest_id, " ", Game.quest_step)
	p.global_position = w.locations.spots.camp + Vector3(2, 0.5, 2)
	await _wait(0.3)
	w.locations.camp_fire._cook()
	Story.talk("ezra"); await _wait(0.3); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	# at
	p.horse.call_to(p)
	await _wait(3.0)
	print("[Test] at mesafe: ", p.horse.global_position.distance_to(p.global_position))
	p.horse.global_position = p.global_position + Vector3(0, 0, -5)
	p.horse.rotation.y = PI / 2.0
	p.yaw = 0.0; p.pitch = -0.1
	await _wait(0.6)
	await _shot("04a_at_yan")
	p.mount(p.horse)
	await _wait(0.5)
	await _shot("04_at")
	p.dismount()
	# kasaba
	p.global_position = w.locations.spots.town + Vector3(-30, 0.5, 0)
	w.sky.current_time = 11.0
	p.yaw = -PI / 2.0
	await _wait(1.0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	await _shot("05_kasaba")
	Story.talk("store"); await _wait(0.3)
	Game.add_money(20)
	Game.add_item("tonik", 0)
	Story.on_event("bought", {"id": "tonik"})
	w.hud.close_shop()
	Story.talk("sheriff"); await _wait(0.3); _choose(0); await _wait(0.3); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step, " onur=", Game.honor)
	# haydutlar
	p.global_position = w.locations.spots.bandit + Vector3(30, 1, 0)
	w.sky.current_time = 16.5
	p.yaw = PI / 2.0
	await _wait(1.5)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step, " sağlık=", Game.health)
	await _shot("06_haydut")
	Game.health = 100
	for b in get_tree().get_nodes_in_group("bandit"):
		if not b.is_leader: b.take_damage(5, p)
	for b in get_tree().get_nodes_in_group("bandit"):
		if b.is_leader:
			b.take_damage(1, p); b.take_damage(1, p); b.take_damage(1, p)
	await _wait(0.3)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	Story.talk("jesse"); await _wait(0.3); _choose(1); await _wait(0.3); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	Story.open_chest()
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step, " para=", Game.money)
	Story.talk("ezra"); await _wait(0.3); _choose(0)
	print("[Test] görev: ", Game.quest_id, " ", Game.quest_step)
	print("[Test] kaydet: ", Game.save_game(), " yükle: ", Game.load_game())
	# gece + fırtına
	w.weather.set_state(Weather.STORM, true)
	w.sky.current_time = 22.0
	p.global_position = w.locations.spots.town + Vector3(0, 0.5, 6)
	await _wait(1.0)
	await _shot("07_gece_firtina")
	w.weather.set_state(Weather.FOG, true)
	w.sky.current_time = 6.5
	p.global_position = w.locations.spots.camp + Vector3(-10, 0.5, 30)
	await _wait(1.0)
	await _shot("08_sabah_sis")
	print("[Test] BİTTİ")
	get_tree().quit()

func _wait(s: float) -> void:
	await get_tree().create_timer(s).timeout

func _choose(i: int) -> void:
	var dc = Game.world.hud.dialog_choices
	var live := []
	for c in dc.get_children():
		if not c.is_queued_for_deletion(): live.append(c)
	if i < live.size():
		live[i].pressed.emit()
	else:
		print("[Test] seçenek yok: ", i, " (", live.size(), ")")

func _nearest_interact():
	var best = null; var bd := 1e9
	for n in get_tree().get_nodes_in_group("interactable"):
		var d = n.global_position.distance_to(Game.player.global_position)
		if d < bd and n.enabled: bd = d; best = n
	return best

func _shot(name: String) -> void:
	if DisplayServer.get_name() == "headless":
		return
	await RenderingServer.frame_post_draw
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	var img := get_viewport().get_texture().get_image()
	img.save_png("user://shot_%s.png" % name)
	print("[Test] ekran görüntüsü: ", name)
