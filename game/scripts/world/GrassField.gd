class_name GrassField
extends MultiMeshInstance3D
## Oyuncunun etrafında yoğun, rüzgârda sallanan çimen halısı.
## Oyuncu 8 m'den fazla ilerleyince konumlar yeniden hesaplanır (dünya hücresine bağlı, titreme yapmaz).

var terrain: Terrain
var radius := 44.0
var cell := 0.9
var _center := Vector2(1e9, 1e9)
var _mat: ShaderMaterial

func setup(t: Terrain, quality: int) -> void:
	terrain = t
	name = "Grass"
	cell = [1.6, 1.15, 0.9, 0.75][clampi(quality, 0, 3)]
	radius = [26.0, 36.0, 44.0, 54.0][clampi(quality, 0, 3)]
	cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	multimesh = MultiMesh.new()
	multimesh.transform_format = MultiMesh.TRANSFORM_3D
	multimesh.use_custom_data = true
	multimesh.mesh = _clump_mesh()
	var count := int(PI * radius * radius / (cell * cell))
	multimesh.instance_count = count
	multimesh.visible_instance_count = 0
	_mat = ShaderMaterial.new()
	_mat.shader = load("res://shaders/grass.gdshader")
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new(); fn.frequency = 0.05
	nt.noise = fn; nt.seamless = true
	_mat.set_shader_parameter("noise_tex", nt)
	_mat.set_shader_parameter("fade_start", radius - 10.0)
	_mat.set_shader_parameter("fade_end", radius - 1.0)
	material_override = _mat
	custom_aabb = AABB(Vector3(-2000, -500, -2000), Vector3(4000, 1500, 4000))

func shader() -> ShaderMaterial:
	return _mat

func _clump_mesh() -> ArrayMesh:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var rng := RandomNumberGenerator.new()
	rng.seed = 4
	for b in 14:
		var a := rng.randf() * TAU
		var off := Vector3(rng.randf_range(-0.22, 0.22), 0, rng.randf_range(-0.22, 0.22))
		var h := rng.randf_range(0.25, 0.6)
		var w := rng.randf_range(0.018, 0.032)
		var lean := Vector3(cos(a), 0, sin(a)) * rng.randf_range(0.05, 0.22)
		var side := Vector3(-sin(a), 0, cos(a)) * w
		var segs := 3
		for s in segs:
			var t0 := float(s) / segs
			var t1 := float(s + 1) / segs
			var p0 := off + Vector3(0, h * t0, 0) + lean * t0 * t0
			var p1 := off + Vector3(0, h * t1, 0) + lean * t1 * t1
			var w0 := 1.0 - t0
			var w1 := 1.0 - t1
			var n := (lean.normalized() if lean.length() > 0.01 else Vector3.FORWARD) * -1.0 + Vector3.UP * 0.6
			n = n.normalized()
			var quad := [
				[p0 - side * w0, Vector2(0, t0)], [p0 + side * w0, Vector2(1, t0)],
				[p1 - side * w1, Vector2(0, t1)], [p1 + side * w1, Vector2(1, t1)],
			]
			for k in [0, 1, 2, 1, 3, 2]:
				st.set_normal(n)
				st.set_uv(quad[k][1])
				st.add_vertex(quad[k][0])
	return st.commit()

var _task := -1
var _buf := PackedFloat32Array()
var _buf_count := 0

## Arka planda (WorkerThreadPool) konum hesaplar; ana iş parçacığı takılmaz.
func update_around(pos: Vector3) -> void:
	var c := Vector2(pos.x, pos.z)
	_mat.set_shader_parameter("player_pos", pos)
	if _task != -1:
		if not WorkerThreadPool.is_task_completed(_task):
			return
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1
		multimesh.buffer = _buf
		multimesh.visible_instance_count = _buf_count
	if c.distance_to(_center) < 8.0:
		return
	var first := _center.x > 1e8
	_center = c
	if first:
		_compute(c)
		multimesh.buffer = _buf
		multimesh.visible_instance_count = _buf_count
	else:
		_task = WorkerThreadPool.add_task(_compute.bind(c), false, "grass")

func _compute(c: Vector2) -> void:
	var maxn := multimesh.instance_count
	var buf := PackedFloat32Array()
	buf.resize(maxn * 16)
	var n := 0
	var r2 := radius * radius
	var gx0 := floori((c.x - radius) / cell)
	var gx1 := ceili((c.x + radius) / cell)
	var gz0 := floori((c.y - radius) / cell)
	var gz1 := ceili((c.y + radius) / cell)
	for gz in range(gz0, gz1):
		for gx in range(gx0, gx1):
			if n >= maxn: break
			var hsh := _hash(gx, gz)
			var x := (gx + _fr(hsh)) * cell
			var z := (gz + _fr(hsh * 7 + 3)) * cell
			var dx := x - c.x; var dz := z - c.y
			if dx * dx + dz * dz > r2: continue
			var b := terrain.biome_at(x, z)
			var dens := (1.0 - b.b * 0.92) * (1.0 - b.r * 0.97) * (1.0 - b.g) * (1.0 - b.a * 0.55)
			if _fr(hsh * 13 + 5) > dens: continue
			var nrm := terrain.normal_at(x, z)
			if nrm.y < 0.8: continue
			var y := terrain.height_at(x, z)
			if terrain.river_distance(x, z) < 9.0 and y < terrain.water_level(z) + 0.2: continue
			var s := 0.75 + _fr(hsh * 3 + 1) * 0.7
			var basis := Basis(Vector3.UP, _fr(hsh * 5 + 2) * TAU).scaled(Vector3(s, s * (0.8 + b.a * 0.4), s))
			var dry := _fr(hsh * 11 + 9)
			var tint := Color(1.0, 1.0, 1.0).lerp(Color(0.78, 0.92, 0.62), b.a).lerp(Color(1.12, 0.98, 0.78), dry * 0.6)
			var o := n * 16
			buf[o] = basis.x.x; buf[o + 1] = basis.y.x; buf[o + 2] = basis.z.x; buf[o + 3] = x
			buf[o + 4] = basis.x.y; buf[o + 5] = basis.y.y; buf[o + 6] = basis.z.y; buf[o + 7] = y - 0.03
			buf[o + 8] = basis.x.z; buf[o + 9] = basis.y.z; buf[o + 10] = basis.z.z; buf[o + 11] = z
			buf[o + 12] = tint.r; buf[o + 13] = tint.g; buf[o + 14] = tint.b; buf[o + 15] = 1.0
			n += 1
	_buf = buf
	_buf_count = n

func _exit_tree() -> void:
	if _task != -1:
		WorkerThreadPool.wait_for_task_completion(_task)
		_task = -1

static func _hash(x: int, z: int) -> int:
	var h := x * 374761393 + z * 668265263
	h = (h ^ (h >> 13)) * 1274126177
	return h ^ (h >> 16)

static func _fr(h: int) -> float:
	return float(absi(h * 2654435761) % 10007) / 10007.0
