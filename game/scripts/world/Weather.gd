class_name Weather
extends Node3D
## Dinamik hava: Açık, Bulutlu, Sisli, Yağmurlu, Fırtına.
## Sky3D bulutları, hacimsel sis, yağmur parçacıkları, şimşek ve ıslak zemin efektini yönetir.

enum { CLEAR, CLOUDY, FOG, RAIN, STORM }
const NAMES := ["Açık", "Bulutlu", "Sisli", "Yağmurlu", "Fırtına"]
# coverage, vol_fog_density, wind, wet_target, rain_amount
const PRESET := [
	[0.32, 0.0035, 1.2, 0.0, 0.0],
	[0.62, 0.006, 3.0, 0.0, 0.0],
	[0.55, 0.035, 0.6, 0.15, 0.0],
	[0.85, 0.014, 5.0, 1.0, 0.7],
	[0.95, 0.02, 9.0, 1.0, 1.0],
]

var state := CLEAR
var sky: Sky3D
var env: Environment
var terrain_mat: ShaderMaterial
var grass_mat: ShaderMaterial
var water_mat: ShaderMaterial
var rain: GPUParticles3D
var rain_sound: AudioStreamPlayer
var wind_sound: AudioStreamPlayer
var flash: DirectionalLight3D
var night_fill: DirectionalLight3D
var _cur := [0.32, 0.0035, 1.2, 0.0, 0.0]
var _timer := 240.0
var _thunder_t := 10.0
var quality := 2
var _apply_t := 0.0
var _last := {}

func setup(s: Sky3D, q: int) -> void:
	name = "Weather"
	sky = s
	quality = q
	env = sky.environment
	rain = GPUParticles3D.new()
	rain.amount = [1500, 3000, 6000, 9000][clampi(q, 0, 3)]
	rain.lifetime = 1.1
	rain.visibility_aabb = AABB(Vector3(-30, -30, -30), Vector3(60, 60, 60))
	rain.emitting = false
	var pm := ParticleProcessMaterial.new()
	pm.emission_shape = ParticleProcessMaterial.EMISSION_SHAPE_BOX
	pm.emission_box_extents = Vector3(22, 1, 22)
	pm.direction = Vector3(0.15, -1, 0.05)
	pm.spread = 3.0
	pm.initial_velocity_min = 24.0
	pm.initial_velocity_max = 30.0
	pm.gravity = Vector3(0, -9.8, 0)
	rain.process_material = pm
	var q2 := QuadMesh.new()
	q2.size = Vector2(0.012, 0.55)
	var rm := StandardMaterial3D.new()
	rm.transparency = BaseMaterial3D.TRANSPARENCY_ALPHA
	rm.shading_mode = BaseMaterial3D.SHADING_MODE_UNSHADED
	rm.albedo_color = Color(0.75, 0.8, 0.85, 0.32)
	rm.billboard_mode = BaseMaterial3D.BILLBOARD_FIXED_Y
	q2.material = rm
	rain.draw_pass_1 = q2
	rain.local_coords = false
	add_child(rain)
	rain_sound = Audio.make_loop_2d("rain_loop", -80.0)
	add_child(rain_sound)
	wind_sound = Audio.make_loop_2d("wind_loop", -14.0)
	add_child(wind_sound)
	flash = DirectionalLight3D.new()
	flash.light_energy = 0.0
	flash.light_color = Color(0.75, 0.8, 1.0)
	flash.rotation_degrees = Vector3(-70, 30, 0)
	flash.shadow_enabled = false
	add_child(flash)
	night_fill = DirectionalLight3D.new()
	night_fill.light_color = Color(0.5, 0.6, 0.85)
	night_fill.light_energy = 0.0
	night_fill.rotation_degrees = Vector3(-55, 140, 0)
	night_fill.shadow_enabled = false
	add_child(night_fill)
	env.volumetric_fog_enabled = q >= 2
	env.volumetric_fog_albedo = Color(0.86, 0.82, 0.76)
	env.volumetric_fog_anisotropy = 0.6
	env.volumetric_fog_length = 260.0
	env.volumetric_fog_detail_spread = 1.6
	env.volumetric_fog_ambient_inject = 0.35
	env.volumetric_fog_sky_affect = 0.25
	set_state(CLEAR, true)

func set_state(s: int, instant := false) -> void:
	state = s
	_timer = randf_range(220.0, 520.0)
	if instant:
		_cur = PRESET[s].duplicate()
		_apply(0.0)

func _process(delta: float) -> void:
	if sky == null: return
	var cam := get_viewport().get_camera_3d()
	if cam:
		rain.global_position = cam.global_position + Vector3(0, 14, 0) + (-cam.global_basis.z * 8.0)
	_timer -= delta
	if _timer <= 0.0 and Game.playing:
		var choices := [CLEAR, CLEAR, CLEAR, CLOUDY, CLOUDY, FOG, RAIN, STORM]
		var nxt: int = choices[randi() % choices.size()]
		if nxt != state:
			Game.notify.emit("Hava değişiyor: " + NAMES[nxt], "weather")
		set_state(nxt)
	var target: Array = PRESET[state]
	for i in _cur.size():
		_cur[i] = move_toward(_cur[i], target[i], delta * [0.02, 0.002, 0.4, 0.03, 0.05][i])
	flash.light_energy = move_toward(flash.light_energy, 0.0, delta * 9.0)
	_apply_t -= delta
	if _apply_t <= 0.0:
		_apply(0.2)
		_apply_t = 0.2

func _apply(delta: float) -> void:
	var night := sky.is_night() if sky.tod else false
	_set_if(sky.sky, "cumulus_coverage", snappedf(_cur[0], 0.01))
	_set_if(sky.sky, "cirrus_coverage", snappedf(0.4 + _cur[0] * 0.6, 0.01))
	_set_if(sky, "wind_speed", snappedf(_cur[2], 0.1))
	var dawn_mist := 0.0
	var t := sky.current_time
	if t > 4.5 and t < 8.0:
		dawn_mist = 0.012 * (1.0 - absf(t - 6.3) / 1.8)
	env.volumetric_fog_density = _cur[1] + maxf(dawn_mist, 0.0)
	env.volumetric_fog_albedo = Color(0.86, 0.82, 0.76) if not night else Color(0.25, 0.28, 0.35)
	_set_if(sky, "sun_energy", snappedf(lerpf(1.0, 0.35, clampf((_cur[0] - 0.4) * 1.8, 0.0, 1.0)), 0.01))
	if terrain_mat: terrain_mat.set_shader_parameter("wetness", _cur[3])
	if grass_mat:
		grass_mat.set_shader_parameter("wetness", _cur[3])
		grass_mat.set_shader_parameter("wind_strength", 0.18 + _cur[2] * 0.05)
	if water_mat: water_mat.set_shader_parameter("rain", _cur[4])
	rain.emitting = _cur[4] > 0.05
	rain.amount_ratio = clampf(_cur[4], 0.05, 1.0)
	rain_sound.volume_db = linear_to_db(maxf(_cur[4], 0.0001)) - 4.0
	wind_sound.volume_db = -22.0 + _cur[2] * 1.6
	# şimşek
	if state == STORM and delta > 0.0:
		_thunder_t -= delta
		if _thunder_t <= 0.0:
			_thunder_t = randf_range(7.0, 22.0)
			_lightning()
	var tt := sky.current_time
	var nightness := clampf(maxf(smoothstep(19.0, 20.5, tt), 1.0 - smoothstep(4.5, 6.0, tt)), 0.0, 1.0)
	night_fill.light_energy = nightness * 0.16 * (1.0 - _cur[0] * 0.4)

func _lightning() -> void:
	flash.rotation_degrees = Vector3(randf_range(-80, -40), randf_range(0, 360), 0)
	flash.light_energy = randf_range(2.5, 5.0)
	var d := randf_range(0.4, 3.0)
	get_tree().create_timer(d).timeout.connect(func(): Audio.play("thunder", -2.0 - d * 2.0, randf_range(0.8, 1.1)))

func is_raining() -> bool:
	return _cur[4] > 0.25

func label() -> String:
	return NAMES[state]

## Değer değişmediyse Sky3D ayarını tekrar yazma (Sky3D setter'ları pahalı)
func _set_if(obj: Object, prop: String, v: float) -> void:
	var k := "%d_%s" % [obj.get_instance_id(), prop]
	if _last.get(k, -9999.0) != v:
		_last[k] = v
		obj.set(prop, v)
