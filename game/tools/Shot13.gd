extends Node
## v1.3 arayüz görüntüleri: godot --path . -- --autostart --shot13
func _w(s: float) -> void:
	await get_tree().create_timer(s).timeout
func _shot(n: String) -> void:
	await RenderingServer.frame_post_draw
	await _w(0.6)
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/s13_%s.png" % n)
	print("[Shot] ", n)
func _ready() -> void:
	await _w(1.0)
	while Game.world.hud.intro_layer.visible:
		Game.world.hud._intro_skip = true
		await _w(0.4)
	var w = Game.world
	var p: Player = Game.player
	Game.quest_id = "serbest"; Game.money = 140
	w.sky.current_time = 10.5
	Game.give_weapon("karabina"); Game.give_weapon("olta"); Game.add_item("tufek_mermisi", 20, true)
	Game.add_item("alabalik", 2, true); Game.add_item("civanpercemi", 4, true); Game.add_item("matara_dolu", 1, true)
	var t: Vector3 = w.locations.spots.town
	p.respawn_at(Vector3(t.x - 30, w.terrain.height_at(t.x - 30, t.z) + 0.4, t.z + 2))
	p.yaw = -PI / 2.0
	await _w(6.0)
	await _shot("kasaba")
	var pn: Panels = w.hud.panels
	pn.journal(); await _shot("gunluk"); pn.close_top()
	pn.weapon_wheel(); await _shot("cark"); pn.close_top()
	pn.crafting(); await _shot("uretim"); pn.close_top()
	pn.blackjack(); pn._bj_start(5); await _shot("blackjack"); pn.close_top()
	pn.gunsmith(); await _shot("silahci"); pn.close_top()
	get_tree().quit()
