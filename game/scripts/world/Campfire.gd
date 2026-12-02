class_name Campfire
extends Node3D
## Yakılabilir kamp ateşi: ısıtır, et pişirir, dinlenme/uyku ve kayıt noktasıdır.

var lit := false
var permanent := false
var fire: GPUParticles3D
var smoke: GPUParticles3D
var light: OmniLight3D
var sound: AudioStreamPlayer3D
var _t := 0.0

func build(start_lit := false) -> void:
	name = "Campfire"
	add_to_group("campfire")
	var pit := AssetDB.prop("stone_fire_pit")
	add_child(pit)
	# odunlar
	var logm := Fallback.mat(Color(0.25, 0.17, 0.11))
	for i in 4:
		var l := MeshInstance3D.new()
		var c := CylinderMesh.new(); c.top_radius = 0.06; c.bottom_radius = 0.08; c.height = 0.9
		l.mesh = c; l.material_override = logm
		l.rotation = Vector3(deg_to_rad(68), i * PI / 2.0, 0)
		l.position = Vector3(0, 0.22, 0)
		add_child(l)
	fire = _make_particles(true)
	smoke = _make_particles(false)
	light = OmniLight3D.new()
	light.light_color = Color(1.0, 0.58, 0.25)
	light.omni_range = 12.0
	light.light_energy = 0.0
	light.shadow_enabled = true
	light.position = Vector3(0, 0.8, 0)
	add_child(light)
	sound = Audio.make_loop_3d("fire_loop", -3.0, 22.0)
	sound.autoplay = false
	add_child(sound)
	var it := Interact.make(self, global_position + Vector3(0, 0.5, 0), "", _on_interact, 2.8)
	it.prompt_fn = func(): return "Kamp ateşi (E)" if lit else "Ateşi yak  [1 odun + 1 kibrit]"
	set_lit(start_lit)

func _make_particles(is_fire: bool) -> GPUParticles3D:
	var p := GPUParticles3D.new()
	p.amount = 70 if is_fire else 40
	p.lifetime = 0.9 if is_fire else 4.0
	p.position = Vector3(0, 0.25, 0)
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_SPHERE
	pm.emission_sphere_radius = 0.25 if is_fire else 0.15
	pm.direction = Vector3(0, 1, 0)
	pm.spread = 12.0
	pm.gravity = Vector3(0, 1.2 if is_fire else 0.6, 0)
	pm.initial_velocity_min = 0.4 if is_fire else 0.6
	pm.initial_velocity_max = 1.1 if is_fire else 1.0
	pm.scale_min = 0.5
	pm.scale_max = 1.2 if is_fire else 3.0
	var g := Gradient.new()
	if is_fire:
		g.set_color(0, Color(1.0, 0.85, 0.45, 1.0)); g.set_color(1, Color(0.9, 0.18, 0.02, 0.0))
	else:
		g.set_color(0, Color(0.35, 0.33, 0.32, 0.35)); g.set_color(1, Color(0.5, 0.5, 0.5, 0.0))
	var gt := GradientTexture1D.new(); gt.gradient = g
	pm.color_ramp = gt
	var sc := Curve.new(); sc.add_point(Vector2(0, 1.0 if is_fire else 0.4)); sc.add_point(Vector2(1, 0.1 if is_fire else 1.0))
	var sct := CurveTexture.new(); sct.curve = sc
	pm.scale_curve = sct
	p.process_material = pm
	var q := QuadMesh.new()
	q.size = Vector2(0.35, 0.5) if is_fire else Vector2(0.6, 0.6)
	var m := StandardMaterial3D.new()
	m.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	m.blend_mode = BaseMaterial3D.BLEND_MODE_ADD if is_fire else BaseMaterial3D.BLEND_MODE_MIX
	m.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	m.vertex_color_use_as_albedo = true
	m.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
	m.albedo_texture = _soft_dot()
	q.material = m
	p.draw_pass_1 = q
	add_child(p)
	return p

static var _dot: GradientTexture2D
static func _soft_dot() -> GradientTexture2D:
	if _dot == null:
		_dot = GradientTexture2D.new()
		_dot.fill = GradientTexture2D.FILL_RADIAL
		_dot.fill_from = Vector2(0.5, 0.5); _dot.fill_to = Vector2(0.5, 0.0)
		var g := Gradient.new(); g.set_color(0, Color(1, 1, 1, 1)); g.set_color(1, Color(1, 1, 1, 0))
		_dot.gradient = g
		_dot.width = 64; _dot.height = 64
	return _dot

func set_lit(v: bool) -> void:
	lit = v
	fire.emitting = v
	smoke.emitting = v
	light.visible = v
	if is_inside_tree():
		if v: sound.play()
		else: sound.stop()

func _process(delta: float) -> void:
	if lit:
		_t += delta
		light.light_energy = 2.6 + sin(_t * 13.0) * 0.25 + sin(_t * 7.3) * 0.3 + randf() * 0.15

func _on_interact() -> void:
	var hud = Game.world.hud
	if not lit:
		if Game.has_item("odun") and Game.has_item("kibrit"):
			Game.remove_item("odun"); Game.remove_item("kibrit")
			set_lit(true)
			Game.notify.emit("Ateş yandı", "info")
			Story.on_event("fire_lit", {})
		else:
			Game.notify.emit("Ateş için 1 kuru odun ve 1 kibrit gerekli", "warn")
		return
	var opts := []
	if Game.has_item("cig_et"):
		opts.append(["Et pişir (%d çiğ et)" % Game.count("cig_et"), _cook])
	if Game.has_item("matara_bos") and false:
		pass
	opts.append(["Üretim ve yemek tarifleri (K)", func(): hud.panels.crafting()])
	opts.append(["Kahve demle (1 kahve)" if Game.has_item("kahve") else "Biraz ısın", _warm])
	opts.append(["Sabaha kadar uyu", func(): _sleep(true)])
	opts.append(["3 saat dinlen", func(): _sleep(false)])
	opts.append(["Oyunu kaydet", func(): Game.save_game()])
	opts.append(["Ayrıl", func(): pass])
	hud.show_choices("Kamp Ateşi", "Alevler çıtırdıyor. Ne yapacaksın?", opts)

func _cook() -> void:
	var n := Game.count("cig_et")
	Game.remove_item("cig_et", n)
	Game.add_item("pismis_et", n)
	Game.notify.emit("%d parça et pişirildi" % n, "info")
	Story.on_event("meat_cooked", {"n": n})

func _warm() -> void:
	if Game.has_item("kahve"):
		Game.use_item("kahve")
	Game.warmth = 100.0
	Game.stats_changed.emit()

func _sleep(full: bool) -> void:
	Game.world.skip_time(-1.0 if full else 3.0)
	Game.stamina = 100.0
	Game.rest = 100.0 if full else minf(100.0, Game.rest + 30.0)
	Game.health = minf(100.0, Game.health + (35.0 if full else 12.0))
	if full and Game.world.locations.camp_fire == self:
		Events.camp_morning()
	Game.hunger = maxf(0.0, Game.hunger - (18.0 if full else 6.0))
	Game.thirst = maxf(0.0, Game.thirst - (22.0 if full else 8.0))
	Game.stats_changed.emit()
	Game.save_game(0)
	Story.on_event("slept", {})
