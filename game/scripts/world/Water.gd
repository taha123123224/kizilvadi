class_name River
extends Node3D
## Terrain.river_x(z) eğrisini izleyen nehir yüzeyi + ses kaynakları.

var terrain: Terrain

func build(t: Terrain) -> void:
	terrain = t
	name = "River"
	var verts := PackedVector3Array()
	var uvs := PackedVector2Array()
	var norms := PackedVector3Array()
	var idx := PackedInt32Array()
	var step := 3.0
	var half_w := 13.0
	var z := -Terrain.HALF
	var row := 0
	var dist := 0.0
	var prev := Vector2(Terrain.river_x(z), z)
	var levels := []
	while z <= Terrain.HALF:
		levels.append(t.water_level(z))
		z += step
	# seviyeyi yumuşat ve akış yönünde (güneye) asla yükselmesin
	for i in range(1, levels.size()):
		levels[i] = minf(levels[i], levels[i - 1] + 0.05)
	for _p in 3:
		for i in range(1, levels.size() - 1):
			levels[i] = (levels[i - 1] + levels[i] * 2.0 + levels[i + 1]) / 4.0
	z = -Terrain.HALF
	while z <= Terrain.HALF:
		var cx := Terrain.river_x(z)
		var cur := Vector2(cx, z)
		dist += cur.distance_to(prev)
		prev = cur
		var dir := Vector2(Terrain.river_x(z + 1.0) - cx, 1.0).normalized()
		var side := Vector2(dir.y, -dir.x)
		var y: float = levels[row]
		for s: float in [-1.0, 1.0]:
			var p := cur + side * half_w * s
			verts.append(Vector3(p.x, y, p.y))
			uvs.append(Vector2((s + 1.0) * half_w * 0.5, dist))
			norms.append(Vector3.UP)
		if row > 0:
			var a := (row - 1) * 2
			idx.append_array([a, a + 1, a + 2, a + 1, a + 3, a + 2])
		row += 1
		z += step
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_TEX_UV] = uvs
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var mi := MeshInstance3D.new()
	mi.mesh = m
	mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	var mat := ShaderMaterial.new()
	mat.shader = load("res://shaders/water.gdshader")
	mat.set_shader_parameter("normal_a", _noise_normal(11, 0.03))
	mat.set_shader_parameter("normal_b", _noise_normal(23, 0.06))
	mi.material_override = mat
	add_child(mi)
	# nehir sesi kaynakları
	z = -Terrain.HALF + 40.0
	while z < Terrain.HALF:
		var s := Audio.make_loop_3d("river_loop", -4.0, 45.0)
		add_child(s)
		s.position = Vector3(Terrain.river_x(z), t.water_level(z), z)
		z += 70.0

func _noise_normal(seed_v: int, freq: float) -> NoiseTexture2D:
	var n := FastNoiseLite.new()
	n.seed = seed_v; n.frequency = freq; n.fractal_octaves = 4
	var nt := NoiseTexture2D.new()
	nt.noise = n; nt.seamless = true; nt.as_normal_map = true; nt.bump_strength = 6.0
	nt.width = 512; nt.height = 512
	return nt

func material() -> ShaderMaterial:
	return get_child(0).material_override
