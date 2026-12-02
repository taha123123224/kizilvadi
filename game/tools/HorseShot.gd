extends Node
func _ready() -> void:
	await get_tree().create_timer(1.0).timeout
	var w = Game.world
	var p: Player = Game.player
	w.sky.current_time = 11.0
	var base: Vector3 = w.locations.spots.camp + Vector3(30, 0, 30)
	base.y = w.terrain.height_at(base.x, base.z)
	p.horse.global_position = base
	p.horse.rotation.y = 0.0
	var ap: AnimationPlayer = p.horse.rig.get_meta("anim")
	var m: Node3D = p.horse.rig.get_meta("model")
	print("horse rig aabb: ", Rig._aabb(p.horse.rig), " model scale ", m.scale, " anims ", ap.get_animation_list() if ap else [])
	for mi in m.find_children("*", "MeshInstance3D", true, false):
		var mat = mi.get_active_material(0)
		print("mesh ", mi.name, " aabb ", mi.get_aabb(), " mat ", mat, " vcol ", mat.vertex_color_use_as_albedo if mat is BaseMaterial3D else "-", " albedo ", mat.albedo_color if mat is BaseMaterial3D else "-")
	p.global_position = base + Vector3(7, 0.5, 0)
	p.yaw = PI / 2.0; p.pitch = -0.05
	await get_tree().create_timer(1.5).timeout
	await RenderingServer.frame_post_draw
	get_viewport().get_texture().get_image().save_png("/tmp/horse_side.png")
	get_tree().quit()
