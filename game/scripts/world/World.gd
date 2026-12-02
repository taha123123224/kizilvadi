extends Node3D
## Ana sahne: dünyayı adım adım kurar, oyun döngüsünü ve sistemleri birbirine bağlar.

const PlayerScript := preload("res://scripts/actors/Player.gd")

var sky: Sky3D
var terrain: Terrain
var river: River
var veg: Vegetation
var grass: GrassField
var weather: Weather
var locations: Locations
var hud: HUD
var player: Player
var horse: Horse
var menu_cam: Camera3D
var campfires: Array = []
var water_sources: Array[Vector3] = []
var firewood_nodes: Array[Node3D] = []
var last_kill_pos: Variant = null
var _menu_t := 0.0
var _last_hour := 0.0
var _animal_t := 0.0
var _impact_mat: StandardMaterial3D
var quality := 2
var ready_done := false

func _ready() -> void:
	Game.world = self
	quality = int(Game.settings.kalite)
	hud = HUD.new()
	add_child(hud)
	hud.show_loading("Dünya hazırlanıyor...")
	Engine.max_fps = 0
	await get_tree().process_frame
	await get_tree().process_frame
	await _build()

var _t0 := 0
func _step(msg: String, p: float) -> void:
	if _t0 == 0: _t0 = Time.get_ticks_msec()
	print("[World] %5d ms  %s" % [Time.get_ticks_msec() - _t0, msg])
	hud.set_loading(msg, p)
	await get_tree().process_frame

func _build() -> void:
	await _step("Gökyüzü ve atmosfer (Sky3D)", 0.05)
	_build_sky()
	await _step("Arazi oluşturuluyor: dağlar, kanyonlar, nehir vadisi", 0.12)
	terrain = Terrain.new()
	add_child(terrain)
	terrain.generate()
	await _step("Nehir", 0.45)
	river = River.new()
	add_child(river)
	river.build(terrain)
	await _step("Ağaçlar, kayalar ve bitki örtüsü (Poly Haven)", 0.55)
	veg = Vegetation.new()
	add_child(veg)
	veg.build(terrain, quality)
	await _step("Çimenler", 0.72)
	grass = GrassField.new()
	add_child(grass)
	grass.setup(terrain, quality)
	await _step("Kamp, kasaba ve haydut kampı", 0.78)
	locations = Locations.new()
	add_child(locations)
	locations.build(terrain, self)
	_spawn_world_firewood()
	await _step("Karakterler", 0.88)
	_spawn_people()
	_spawn_bandits()
	_spawn_townsfolk()
	for i in 12:
		_spawn_animal(true)
	_spawn_birds()
	await _step("Hava durumu", 0.95)
	weather = Weather.new()
	add_child(weather)
	weather.setup(sky, quality)
	weather.terrain_mat = terrain.material
	weather.grass_mat = grass.shader()
	weather.water_mat = river.material()
	_setup_menu_camera()
	hud.build_map(terrain.make_map_image(512))
	hud.hide_loading()
	hud.show_main_menu()
	ready_done = true
	print("[World] hazır: %d ms" % (Time.get_ticks_msec() - _t0))
	if OS.get_cmdline_user_args().has("--autostart"):
		start_new_game()
	if OS.get_cmdline_user_args().has("--bgshot"):
		hud.visible = false
		for c in hud.get_children(): if c is CanvasItem: c.visible = false
		sky.current_time = 17.6
		_menu_t = 2.2
		await get_tree().create_timer(4.0).timeout
		await RenderingServer.frame_post_draw
		get_viewport().get_texture().get_image().save_png("/tmp/launcher_bg.png")
		get_tree().quit()
	if OS.get_cmdline_user_args().has("--envtest"):
		add_child(load("res://tools/EnvTest.gd").new())
	if OS.get_cmdline_user_args().has("--uitest"):
		add_child(load("res://tools/UITest.gd").new())
	if OS.get_cmdline_user_args().has("--chartest"):
		get_tree().change_scene_to_file.call_deferred("res://tools/CharTest.tscn")
		return
	if OS.get_cmdline_user_args().has("--horse"):
		add_child(load("res://tools/HorseShot.gd").new())
	if OS.get_cmdline_user_args().has("--test"):
		var tester = load("res://tools/AutoTest.gd").new()
		add_child(tester)

# ------------------------------------------------------------------ Gökyüzü ve ışık
func _build_sky() -> void:
	sky = Sky3D.new()
	sky.name = "Sky3D"
	add_child(sky)
	sky.minutes_per_day = 24.0
	sky.current_time = 8.4
	sky.moon_energy = 0.65
	sky.night_sky_contribution = 1.0
	sky.tod.latitude = deg_to_rad(36.0)
	sky.tod.longitude = deg_to_rad(-110.0)
	sky.tod.utc = -7.0
	sky.tod.month = 9
	sky.tod.day = 14
	sky.tod.year = 1899
	var env := sky.environment
	env.tonemap_mode = Environment.TONE_MAPPER_ACES
	env.tonemap_white = 6.0
	env.glow_enabled = true
	env.glow_intensity = 0.55
	env.glow_bloom = 0.04
	env.glow_hdr_threshold = 1.1
	env.adjustment_enabled = true
	env.adjustment_contrast = 1.08
	env.adjustment_saturation = 0.92
	env.ssao_enabled = quality >= 2
	env.ssao_radius = 1.4
	env.ssao_intensity = 1.6
	env.ssil_enabled = quality >= 2
	env.ssr_enabled = quality >= 3
	env.sdfgi_enabled = quality >= 3
	env.fog_enabled = true
	env.fog_height = 30.0
	env.fog_height_density = 0.004 if quality < 2 else 0.0
	env.fog_mode = Environment.FOG_MODE_DEPTH
	env.fog_density = 0.0006
	env.fog_depth_begin = 250.0
	env.fog_depth_end = 1400.0
	env.fog_light_color = Color(0.78, 0.72, 0.62)
	env.fog_sky_affect = 0.15
	var sun := sky.sun
	sun.shadow_enabled = true
	sun.directional_shadow_max_distance = [80.0, 140.0, 220.0, 320.0][quality]
	sun.directional_shadow_mode = DirectionalLight3D.SHADOW_PARALLEL_4_SPLITS if quality >= 2 else DirectionalLight3D.SHADOW_PARALLEL_2_SPLITS
	sky.moon.shadow_enabled = quality >= 2
	if quality <= 1:
		sky.sky.cumulus_steps_zenith = 6
		sky.sky.cumulus_steps_horizon = 8
	sun.shadow_blur = 1.2
	sun.light_angular_distance = 0.6
	get_viewport().scaling_3d_scale = [0.6, 0.7, 0.8, 1.0][quality]
	if quality <= 1:
		RenderingServer.directional_shadow_atlas_set_size(2048, true)
	get_viewport().scaling_3d_mode = Viewport.SCALING_3D_MODE_FSR if quality < 3 else Viewport.SCALING_3D_MODE_BILINEAR
	get_viewport().scaling_3d_scale = [0.58, 0.67, 0.8, 1.0][quality]

func get_time() -> float:
	return sky.current_time

func is_night() -> bool:
	var t := sky.current_time
	return t < 5.8 or t > 19.6

func skip_time(hours: float) -> void:
	var t := sky.current_time
	var nt: float
	if hours < 0.0:
		nt = 6.5
		if t > 6.5: Game.day += 1
	else:
		nt = t + hours
		if nt >= 24.0:
			nt -= 24.0; Game.day += 1
	hud.fade_flash()
	sky.current_time = nt
	_last_hour = nt

func load_state(d: Dictionary) -> void:
	var p: Array = d.pos
	player.respawn(Vector3(p[0], p[1] + 0.5, p[2]))
	Game.health = d.health
	sky.current_time = float(d.time)
	weather.set_state(int(d.weather), true)
	_restore_quest_world()

func _restore_quest_world() -> void:
	if Game.quest_id in ["serbest"] or (Game.quest_id == "eski_dostlar" and Game.quest_step >= 3):
		for b in get_tree().get_nodes_in_group("bandit"):
			b.queue_free()
	if Game.quest_id != "uyanis" and Game.quest_id != "ates":
		locations.camp_fire.set_lit(true)

# ------------------------------------------------------------------ Menü / başlangıç
func _setup_menu_camera() -> void:
	menu_cam = Camera3D.new()
	menu_cam.fov = 55.0
	menu_cam.far = 2000.0
	add_child(menu_cam)
	menu_cam.current = true

func start_new_game() -> void:
	Game.new_game()
	sky.current_time = 8.4
	weather.set_state(Weather.CLEAR, true)
	player.respawn(locations.spots["player_start"])
	Game.health = 40.0
	Game.money = 6
	Game.emit_all()
	_begin_play()
	Game.ui_open = true
	await hud.play_intro([
		["Arizona Bölgesi, 1899", "Demiryolu batıya ilerliyor. Kanun ise hep bir adım geride."],
		["Silas Crane Çetesi", "Blackwater hattındaki tren soygunu kanla bitti. Çete dağıldı, herkes kendi derdine düştü."],
		["Wade Callahan", "Üç gündür ateşler içinde yatıyor. Yaşlı Ezra Bell onu ölümden döndürdü."],
		["", "Şimdi tek bir soru var: Hayatta kalmak için neye dönüşeceksin?"],
	])
	Game.ui_open = false
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	hud.banner("BÖLÜM 1", "Kül ve Toz")
	await get_tree().create_timer(4.5).timeout
	hud.tip("Hareket: %s   •   Koş: %s   •   Etrafına bak: Fare" % [HUD.key("W A S D"), HUD.key("Shift")], "move")
	hud.tip("Ezra'nın yanına git ve %s ile konuş. Hedefin pusuladaki turuncu ok." % HUD.key("E"), "talk")

func continue_game() -> void:
	_begin_play()
	Game.load_game()

func _begin_play() -> void:
	Game.playing = true
	Game.in_menu = false
	player.cam.current = true
	hud.hide_main_menu()
	hud.show_hud(true)
	Input.mouse_mode = Input.MOUSE_MODE_CAPTURED
	Game.game_started.emit()

func _process(delta: float) -> void:
	if not ready_done:
		return
	if not Game.playing:
		# sinematik menü kamerası: vadi üzerinde süzülür
		_menu_t += delta * 0.025
		var c := Vector3(-60, 0, 60)
		var p := c + Vector3(cos(_menu_t) * 210.0, 0, sin(_menu_t) * 210.0)
		p.y = terrain.height_at(p.x, p.z) + 45.0
		menu_cam.global_position = p
		menu_cam.look_at(Vector3(c.x, terrain.height_at(c.x, c.z) + 10.0, c.z))
		return
	if player:
		grass.update_around(player.global_position)
	# gün sayacı + gece ışıkları
	var t := sky.current_time
	if t < _last_hour - 12.0:
		Game.day += 1
	_last_hour = t
	locations.set_night(is_night() or t < 6.8 or t > 18.8)
	Story.tick(delta)
	_check_survival_tips()
	_animal_t -= delta
	if _animal_t <= 0.0:
		_animal_t = 5.0
		_manage_animals()
	_lod_t -= delta
	if _lod_t <= 0.0:
		_lod_t = 0.4
		_actor_lod()

# ------------------------------------------------------------------ Kişiler
func _spawn_people() -> void:
	var sp := locations.spots
	player = PlayerScript.new()
	player.name = "Player"
	add_child(player)
	player.global_position = sp.player_start + Vector3(0, 0.5, 0)
	horse = Horse.new()
	horse.name = "Horse"
	add_child(horse)
	horse.global_position = sp.horse_camp + Vector3(0, 0.3, 0)
	player.horse = horse
	_npc("ezra", "Ezra Bell", Color(0.48, 0.44, 0.38), Color(0.3, 0.28, 0.25), sp.ezra, PI * 0.8)
	_npc("lottie", "Lottie Hale", Color(0.62, 0.3, 0.26), Color(0.4, 0.2, 0.15), sp.lottie, 1.2, false, true)
	_npc("sheriff", "Şerif Amos Reed", Color(0.36, 0.33, 0.3), Color(0.15, 0.12, 0.1), sp.sheriff, 0.0)
	_npc("store", "Mağazacı Pearson", Color(0.7, 0.66, 0.58), Color(0.3, 0.3, 0.3), sp.store_door, PI, false)
	_npc("doctor", "Doktor Harlow", Color(0.25, 0.25, 0.28), Color(0.1, 0.1, 0.1), sp.doctor_door, 0.0)
	_npc("bartender", "Barmen Gus", Color(0.75, 0.7, 0.62), Color(0.2, 0.2, 0.2), sp.saloon_door, PI, false)
	_npc("stranger", "Gizemli Yabancı", Color(0.18, 0.18, 0.2), Color(0.05, 0.05, 0.05), sp.stranger, PI)
	# haydut sandığı
	var chest := Interact.make(self, sp.bandit_chest + Vector3(0, 0.5, 0), "Sandığı aç", func(): Story.open_chest(), 2.5)
	chest.name = "BanditChest"
	# çiftlik ganimeti
	var loot := Interact.make(self, sp.ranch_loot + Vector3(0, 0.5, 0), "Sandığı ara", func():
		if not Game.flags.get("ranch_loot", false):
			Game.flags["ranch_loot"] = true
			Game.add_item("konserve", 2); Game.add_item("kibrit", 2); Game.add_item("bandaj", 1); Game.add_money(4)
		else:
			Game.notify.emit("Sandık boş", "warn"), 2.5)
	loot.name = "RanchLoot"

func _npc(id: String, nm: String, cloth: Color, hat: Color, pos: Vector3, yaw: float, with_hat := true, female := false) -> NPC:
	var n := NPC.new()
	n.setup(id, nm, cloth, hat, pos, yaw)
	n.set_look(cloth, hat, with_hat, female)
	add_child(n)
	return n

func _spawn_bandits() -> void:
	var pts: Array = locations.spots["bandit_points"]
	for i in pts.size():
		var b := Bandit.new()
		b.is_leader = (i == 0)
		b.home = pts[i]
		b.name = "Jesse" if b.is_leader else "Bandit%d" % i
		add_child(b)
		b.global_position = pts[i] + Vector3(0, 0.4, 0)
	Story.on_event("noop", {})

func on_leader_surrender(b: Node) -> void:
	Interact.make(b, b.global_position + Vector3(0, 1.0, 0), "Jesse ile konuş", func(): Story.talk("jesse"), 3.0)

func alert_bandits(pos: Vector3, radius: float) -> void:
	for b in get_tree().get_nodes_in_group("bandit"):
		if b.global_position.distance_to(pos) < radius and Game.quest_id == "eski_dostlar":
			b.alert()

# ------------------------------------------------------------------ Hayvanlar
func _spawn_animal(initial := false) -> void:
	for _try in 30:
		var x := randf_range(-170.0, 120.0)
		var z := randf_range(-120.0, 380.0)
		if terrain.river_distance(x, z) < 15.0: continue
		var b := terrain.biome_at(x, z)
		if b.r > 0.1 or b.b > 0.5: continue
		if terrain.normal_at(x, z).y < 0.85: continue
		var pos := Vector3(x, terrain.height_at(x, z) + 0.3, z)
		if Vector2(x, z).distance_to(Terrain.CAMP) < 60.0: continue
		if not initial and player and pos.distance_to(player.global_position) < 90.0: continue
		# 2-3'lü sürüler
		for k in randi_range(1, 3):
			var a := Animal.new()
			add_child(a)
			var o := Vector3(randf_range(-6, 6), 0, randf_range(-6, 6))
			a.global_position = pos + o + Vector3(0, terrain.height_at(pos.x + o.x, pos.z + o.z) - pos.y + 0.3, 0)
		return

func _manage_animals() -> void:
	var alive := 0
	for a in get_tree().get_nodes_in_group("animal"):
		if a.state != Animal.DEAD:
			alive += 1
			if player and a.global_position.distance_to(player.global_position) > 520.0:
				a.queue_free()
	if alive < 14:
		_spawn_animal()

func alert_animals(pos: Vector3, radius: float) -> void:
	for a in get_tree().get_nodes_in_group("animal"):
		if a.global_position.distance_to(pos) < radius:
			a.startle(pos)

func nearest_animal_pos(fallback: Vector3) -> Variant:
	if player == null: return fallback
	var best: Variant = null
	var bd := 1e9
	for a in get_tree().get_nodes_in_group("animal"):
		if a.state == Animal.DEAD: continue
		var d: float = a.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d; best = a.global_position
	return best if best != null else fallback

func _spawn_birds() -> void:
	if not ResourceLoader.exists("res://assets/models/Stork.glb"): return
	for i in 3:
		var b := Node3D.new()
		add_child(b)
		var m: Node3D = (load("res://assets/models/Stork.glb") as PackedScene).instantiate()
		b.add_child(m)
		Rig.fit(m, 0.5)
		var ap := Rig.find_anim(m)
		if ap and ap.get_animation_list().size() > 0:
			ap.get_animation(ap.get_animation_list()[0]).loop_mode = Animation.LOOP_LINEAR
			ap.play(ap.get_animation_list()[0])
		var c := Vector3(randf_range(-200, 200), 0, randf_range(-200, 200))
		var r := randf_range(40, 90)
		var spd := randf_range(0.08, 0.14)
		var h := terrain.height_at(c.x, c.z) + randf_range(45, 70)
		var tw := b.create_tween().set_loops()
		tw.tween_method(func(a: float):
			b.global_position = c + Vector3(cos(a) * r, h, sin(a) * r)
			b.rotation.y = -a + PI, 0.0, TAU, TAU / spd)

# ------------------------------------------------------------------ Su, odun, ateş
func add_water_source(p: Vector3) -> void:
	water_sources.append(p)

func near_water(p: Vector3) -> bool:
	if terrain.river_distance(p.x, p.z) < 10.0 and p.y < terrain.water_level(p.z) + 1.6:
		return true
	for w in water_sources:
		if w.distance_to(p) < 2.6:
			return true
	return false

func drink_water() -> void:
	if Game.has_item("matara_bos"):
		Game.remove_item("matara_bos")
		Game.add_item("matara_dolu", 1)
	Game.thirst = minf(100.0, Game.thirst + 30.0)
	Game.stats_changed.emit()
	Audio.play("drink")

func near_lit_fire(p: Vector3) -> bool:
	for f in campfires:
		if f.lit and f.global_position.distance_to(p) < 6.0:
			return true
	return false

func in_town(p: Vector3) -> bool:
	return Vector2(p.x, p.z).distance_to(Terrain.TOWN) < 70.0

func spawn_firewood(p: Vector3) -> void:
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	var model: Node3D
	model = Node3D.new()
	for part in Fallback.group_parts("firewood", 0):
		var mi := MeshInstance3D.new(); mi.mesh = part[0]; mi.transform = part[1]
		mi.material_override = Flora.dead_bark_mat()
		mi.visibility_range_end = 120.0
		mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
		model.add_child(mi)
	root.add_child(model)
	model.rotation.y = randf() * TAU
	var it := Interact.make(root, p + Vector3(0, 0.4, 0), "Kuru odun topla", func():
		Game.add_item("odun", 1)
		Story.on_event("inventory", {})
		firewood_nodes.erase(root)
		root.queue_free(), 2.2)
	it.name = "Firewood"
	firewood_nodes.append(root)

func _spawn_world_firewood() -> void:
	var spots := veg.firewood_spots.duplicate()
	spots.shuffle()
	for i in mini(120, spots.size()):
		var s: Vector3 = spots[i]
		spawn_firewood(s + Vector3(1.5, 0, 1.0))

func nearest_firewood() -> Variant:
	if player == null: return null
	var best: Variant = null
	var bd := 1e9
	for f in firewood_nodes:
		if not is_instance_valid(f): continue
		var d := f.global_position.distance_to(player.global_position)
		if d < bd:
			bd = d; best = f.global_position
	return best

# ------------------------------------------------------------------ Efektler
func spawn_impact(pos: Vector3, normal: Vector3) -> void:
	var p := GPUParticles3D.new()
	p.one_shot = true
	p.amount = 14
	p.lifetime = 0.8
	p.explosiveness = 1.0
	var pm := ParticleProcessMaterial.new()
	pm.direction = normal
	pm.spread = 35.0
	pm.initial_velocity_min = 1.5
	pm.initial_velocity_max = 4.0
	pm.gravity = Vector3(0, -6, 0)
	pm.scale_min = 0.3; pm.scale_max = 0.9
	p.process_material = pm
	var q := QuadMesh.new(); q.size = Vector2(0.12, 0.12)
	if _impact_mat == null:
		_impact_mat = StandardMaterial3D.new()
		_impact_mat.albedo_color = Color(0.55, 0.45, 0.35, 0.8)
		_impact_mat.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
		_impact_mat.billboard_mode = BaseMaterial3D.BILLBOARD_PARTICLES
		_impact_mat.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	q.material = _impact_mat
	p.draw_pass_1 = q
	add_child(p)
	p.global_position = pos
	p.emitting = true
	get_tree().create_timer(1.5).timeout.connect(p.queue_free)

# ------------------------------------------------------------------ Hayatta kalma ipuçları
var _tip_t := 0.0
func _check_survival_tips() -> void:
	_tip_t -= get_process_delta_time()
	if _tip_t > 0.0: return
	_tip_t = 2.0
	if Game.hunger < 30.0:
		hud.tip("Açlık azalıyor: %s ile heybeni aç ve bir şey ye ya da %s." % [HUD.key("Tab"), HUD.key("1")], "hunger")
	if Game.thirst < 30.0:
		hud.tip("Susadın: nehir kenarında %s ile su iç, matarayı doldur. Matarayı %s ile kullan." % [HUD.key("E"), HUD.key("2")], "thirst")
	if Game.warmth < 35.0:
		hud.tip("Üşüyorsun! Kamp ateşine yaklaş ya da kasabada bir çatı altına gir.", "cold")
	if Game.health < 35.0:
		hud.tip("Sağlığın düşük: Bandaj ya da Tonik kullan (%s)." % HUD.key("3"), "health")

# ------------------------------------------------------------------ Kasaba hayatı
func _spawn_townsfolk() -> void:
	var c: Vector3 = locations.spots["town"]
	var rng := RandomNumberGenerator.new(); rng.seed = 77
	var cloths := [Color(0.55, 0.45, 0.35), Color(0.4, 0.42, 0.5), Color(0.6, 0.35, 0.3), Color(0.45, 0.5, 0.38), Color(0.7, 0.62, 0.5), Color(0.35, 0.3, 0.28)]
	for i in 7:
		var female := i % 3 == 1
		var rig := Rig.human(cloths[i % cloths.size()], Color(0.18 + rng.randf() * 0.2, 0.12, 0.08), not female, female)
		var w := Node3D.new()
		w.name = "Townsfolk%d" % i
		w.add_to_group("townsfolk")
		add_child(w)
		w.add_child(rig)
		var lane := rng.randf_range(-6.5, 6.5)
		var a := Vector3(c.x - 60 + rng.randf() * 20, 0, c.z + lane)
		var b := Vector3(c.x + 40 + rng.randf() * 20, 0, c.z + lane + rng.randf_range(-1.5, 1.5))
		var spd := rng.randf_range(1.1, 1.5)
		var t0 := rng.randf()
		Rig.play(rig, "Walk", spd / 1.4)
		var dur := a.distance_to(b) / spd
		var tw := w.create_tween().set_loops()
		var walk := func(from: Vector3, to: Vector3):
			return func(f: float):
				var p := from.lerp(to, f)
				w.global_position = Vector3(p.x, terrain.height_at(p.x, p.z), p.z)
				w.rotation.y = atan2(-(to.x - from.x), -(to.z - from.z))
		tw.tween_method(walk.call(a, b), t0, 1.0, dur * (1.0 - t0))
		tw.tween_method(walk.call(b, a), 0.0, 1.0, dur)
		tw.tween_method(walk.call(a, b), 0.0, t0, dur * t0)
	# bağlı atlar
	for i in 3:
		var h := Rig.horse([Color(0.45, 0.3, 0.2), Color(0.2, 0.18, 0.16), Color(0.75, 0.68, 0.6)][i], 1.7)
		add_child(h)
		var px := c.x - 45 + i * 36.0
		var pz := c.z + (6.0 if i % 2 == 0 else -6.0) + (1.6 if i % 2 == 0 else -1.6)
		h.global_position = Vector3(px, terrain.height_at(px, pz), pz)
		h.rotation.y = PI / 2.0
		var ap: AnimationPlayer = h.get_meta("anim")
		if ap: ap.speed_scale = 0.0

# ------------------------------------------------------------------ Karakter LOD: uzaktakiler animasyon işlemez
var _lod_t := 0.0
func _actor_lod() -> void:
	if player == null: return
	var pp := player.global_position
	var nodes: Array = []
	nodes.append_array(get_tree().get_nodes_in_group("npc"))
	nodes.append_array(get_tree().get_nodes_in_group("bandit"))
	nodes.append_array(get_tree().get_nodes_in_group("animal"))
	nodes.append_array(get_tree().get_nodes_in_group("townsfolk"))
	for n in nodes:
		var rig: Node3D = n.get("rig") if n.get("rig") != null else (n.get_child(0) if n.get_child_count() > 0 else null)
		if rig == null or not rig.has_meta("anim"): continue
		var ap: AnimationPlayer = rig.get_meta("anim")
		var d: float = (n as Node3D).global_position.distance_to(pp)
		if ap: ap.active = d < 80.0
		rig.visible = d < 260.0
