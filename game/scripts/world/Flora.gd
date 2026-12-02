class_name Flora
extends RefCounted
## Oyun için optimize edilmiş western bitki örtüsü (prosedürel, düşük poligon):
## sarı çam, kavak, kuru ağaç, adaçayı çalısı, çöl çalısı, saguaro kaktüsü, kayalar.
## Her tür için yakın (detaylı) ve uzak (sade) mesh üretilir. COLOR.r = rüzgâr ağırlığı.

const DIR := "res://assets/textures/flora/"
static var _mats := {}
static var _meshes := {}

# ------------------------------------------------------------------ Malzemeler
static func foliage_mat(tex_name: String, tint := Color(1, 1, 1), wind := 0.18) -> ShaderMaterial:
	var key := "%s_%s_%s" % [tex_name, tint, wind]
	if _mats.has(key): return _mats[key]
	var m := ShaderMaterial.new()
	m.shader = load("res://shaders/foliage.gdshader")
	m.set_shader_parameter("tex", load(DIR + tex_name + ".png"))
	m.set_shader_parameter("tint", Vector3(tint.r, tint.g, tint.b))
	m.set_shader_parameter("wind", wind)
	_mats[key] = m
	return m

static func bark_mat() -> StandardMaterial3D:
	if _mats.has("bark"): return _mats["bark"]
	var m := StandardMaterial3D.new()
	if AssetDB.has_ph_texture("bark"):
		var t := AssetDB.tex_set("bark")
		m.albedo_texture = t.albedo; m.normal_enabled = true; m.normal_texture = t.normal
	else:
		m.albedo_texture = load(DIR + "bark_alb.png")
		m.normal_enabled = true
		m.normal_texture = load(DIR + "bark_nrm.png")
	m.roughness = 0.95
	m.uv1_scale = Vector3(2, 3, 1)
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_mats["bark"] = m
	return m

static func dead_bark_mat() -> StandardMaterial3D:
	if _mats.has("dead"): return _mats["dead"]
	var m: StandardMaterial3D = bark_mat().duplicate()
	m.albedo_color = Color(0.72, 0.68, 0.62)
	_mats["dead"] = m
	return m

static func cactus_mat() -> StandardMaterial3D:
	if _mats.has("cactus"): return _mats["cactus"]
	var m := StandardMaterial3D.new()
	m.albedo_texture = load(DIR + "cactus_alb.png")
	m.normal_enabled = true
	m.normal_texture = load(DIR + "cactus_nrm.png")
	m.roughness = 0.7
	m.uv1_scale = Vector3(1, 3, 1)
	_mats["cactus"] = m
	return m

static func rock_mat(desert: bool) -> StandardMaterial3D:
	var key := "rock_%s" % desert
	if _mats.has(key): return _mats[key]
	var m: StandardMaterial3D = AssetDB.material("rock", Vector3(0.22, 0.22, 0.22)).duplicate()
	m.albedo_color = Color(1.25, 0.82, 0.62) if desert else Color(0.95, 0.92, 0.88)
	_mats[key] = m
	return m

# ------------------------------------------------------------------ Geometri yardımcıları
## Konik silindir (gövde/dal): a'dan b'ye, yarıçap r0 -> r1
static func _tube(st: SurfaceTool, a: Vector3, b: Vector3, r0: float, r1: float, seg: int, sway0 := 0.0, sway1 := 0.0, v_scale := 1.0) -> void:
	var axis := (b - a)
	var len := axis.length()
	if len < 0.001: return
	var dir := axis / len
	var side := dir.cross(Vector3.FORWARD if absf(dir.y) > 0.9 else Vector3.UP).normalized()
	var up := side.cross(dir).normalized()
	for i in seg:
		var a0 := TAU * i / seg
		var a1 := TAU * (i + 1) / seg
		var n0 := side * cos(a0) + up * sin(a0)
		var n1 := side * cos(a1) + up * sin(a1)
		var p00 := a + n0 * r0; var p01 := a + n1 * r0
		var p10 := b + n0 * r1; var p11 := b + n1 * r1
		var u0 := float(i) / seg; var u1 := float(i + 1) / seg
		var vt := len * v_scale / 4.0
		for q in [[p00, n0, Vector2(u0, 0), sway0], [p10, n0, Vector2(u0, vt), sway1], [p11, n1, Vector2(u1, vt), sway1],
				[p00, n0, Vector2(u0, 0), sway0], [p11, n1, Vector2(u1, vt), sway1], [p01, n1, Vector2(u1, 0), sway0]]:
			st.set_color(Color(q[3], 0, 0))
			st.set_normal(q[1]); st.set_uv(q[2]); st.add_vertex(q[0])

## Dörtgen kart: merkez c, eksenler ax (genişlik) ve ay (yükseklik); sway köşe ağırlıkları
static func _card(st: SurfaceTool, c: Vector3, ax: Vector3, ay: Vector3, n: Vector3, sw_root: float, sw_tip: float, root_at_left := false) -> void:
	var p := [c - ax - ay, c + ax - ay, c + ax + ay, c - ax + ay]
	var uv := [Vector2(0, 1), Vector2(1, 1), Vector2(1, 0), Vector2(0, 0)]
	var sw := [sw_root, sw_tip, sw_tip, sw_root] if root_at_left else [sw_root, sw_root, sw_tip, sw_tip]
	for k in [0, 1, 2, 0, 2, 3]:
		st.set_color(Color(sw[k], 0, 0))
		st.set_normal(n); st.set_uv(uv[k]); st.add_vertex(p[k])

static func _commit(st: SurfaceTool) -> ArrayMesh:
	st.index()
	st.generate_tangents()
	return st.commit()

## Birden çok yüzeyli mesh oluştur: [[SurfaceTool, Material], ...]
static func _multi(surfs: Array) -> ArrayMesh:
	var m := ArrayMesh.new()
	for s in surfs:
		var st: SurfaceTool = s[0]
		st.index()
		st.generate_tangents()
		st.commit(m)
		m.surface_set_material(m.get_surface_count() - 1, s[1])
	return m

static func _st() -> SurfaceTool:
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	return st

# ------------------------------------------------------------------ Türler
static func get_mesh(kind: String, variant: int, far := false) -> ArrayMesh:
	var key := "%s_%d_%s" % [kind, variant, far]
	if _meshes.has(key): return _meshes[key]
	var rng := RandomNumberGenerator.new()
	rng.seed = hash(key)
	var m: ArrayMesh
	match kind:
		"pine": m = _pine_far(rng) if far else _pine(rng)
		"cottonwood": m = _cottonwood(rng, far)
		"dead_tree": m = _dead_tree(rng)
		"sage": m = _bush(rng, "sage", Color(1, 1, 1), 1.3, 0.95)
		"desert_shrub": m = _bush(rng, "sage", Color(1.05, 0.86, 0.6), 0.9, 0.6)
		"saguaro": m = _saguaro(rng)
		"rock": m = _rock(rng, false, 1.0)
		"rock_desert": m = _rock(rng, true, 1.0)
		"boulder": m = _rock(rng, false, 3.2)
		"boulder_desert": m = _rock(rng, true, 3.6)
	_meshes[key] = m
	return m

## Sarı çam (Ponderosa): ~15 m, katmanlı dal kartları
static func _pine(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := _st(); var nd := _st()
	var h := 15.0
	_tube(bark, Vector3.ZERO, Vector3(0, h * 0.62, 0), 0.38, 0.16, 8, 0.0, 0.05, 1.0)
	_tube(bark, Vector3(0, h * 0.62, 0), Vector3(0, h, 0), 0.16, 0.02, 6, 0.05, 0.25, 1.0)
	var y := h * 0.3
	var whorl := 0
	while y < h - 0.4:
		var t := (y - h * 0.3) / (h * 0.7)
		var L := lerpf(4.2, 0.8, pow(t, 0.9)) * rng.randf_range(0.85, 1.1)
		var count := 7 if t < 0.6 else 5
		var rot := rng.randf() * TAU
		for b in count:
			var a := rot + TAU * b / count + rng.randf_range(-0.25, 0.25)
			var dir := Vector3(cos(a), 0, sin(a))
			var droop := rng.randf_range(0.18, 0.4) - t * 0.15
			var tip := dir * L + Vector3(0, -droop * L, 0)
			var mid := Vector3(0, y, 0) + tip * 0.5
			var side := dir.cross(Vector3.UP).normalized()
			var wid := L * 0.6 + 0.7
			# yatay kart
			_card(nd, mid, tip * 0.55, side * wid * 0.5, Vector3.UP, 0.05, 0.9, true)
			# dik kart (hacim)
			_card(nd, mid + Vector3(0, 0.12, 0), tip * 0.55, Vector3(0, wid * 0.4, 0), side, 0.05, 0.9, true)
			# eğik kart (dolgunluk)
			var tilt := (side * 0.7 + Vector3(0, 0.7, 0)).normalized() * wid * 0.42
			_card(nd, mid + Vector3(0, 0.05, 0), tip * 0.5, tilt, tip.normalized().cross(tilt).normalized(), 0.05, 0.9, true)
		y += rng.randf_range(0.7, 1.0)
		whorl += 1
	# tepe
	_card(nd, Vector3(0, h - 0.2, 0), Vector3(0.6, 0, 0), Vector3(0, 1.0, 0), Vector3.FORWARD, 0.2, 0.5)
	_card(nd, Vector3(0, h - 0.2, 0), Vector3(0, 0, 0.6), Vector3(0, 1.0, 0), Vector3.RIGHT, 0.2, 0.5)
	return _multi([[bark, bark_mat()], [nd, foliage_mat("needles", Color(0.62, 0.72, 0.6))]])

## Uzak çam: gövde + 3 iç içe yaprak konisi (çok az üçgen)
static func _pine_far(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := _st(); var nd := _st()
	var h := 15.0
	_tube(bark, Vector3.ZERO, Vector3(0, h * 0.5, 0), 0.38, 0.2, 5)
	for i in 3:
		var y0 := h * (0.3 + i * 0.2)
		var y1 := y0 + h * 0.32
		var r := 4.0 - i * 1.1
		var seg := 7
		for s in seg:
			var a0 := TAU * s / seg; var a1 := TAU * (s + 1) / seg
			var p0 := Vector3(cos(a0) * r, y0 - 0.6, sin(a0) * r)
			var p1 := Vector3(cos(a1) * r, y0 - 0.6, sin(a1) * r)
			var top := Vector3(0, y1, 0)
			var n := (p0 + p1).normalized() + Vector3(0, 0.6, 0)
			for q in [[p0, Vector2(0, 1)], [p1, Vector2(1, 1)], [top, Vector2(0.5, 0)]]:
				nd.set_color(Color(0.3, 0, 0)); nd.set_normal(n.normalized()); nd.set_uv(q[1]); nd.add_vertex(q[0])
	return _multi([[bark, bark_mat()], [nd, foliage_mat("needles", Color(0.45, 0.52, 0.44))]])

## Kavak (Cottonwood): kalın gövde, 3 kol, geniş yaprak kümesi
static func _cottonwood(rng: RandomNumberGenerator, far: bool) -> ArrayMesh:
	var bark := _st(); var lv := _st()
	var trunk_top := Vector3(rng.randf_range(-0.3, 0.3), 4.0, rng.randf_range(-0.3, 0.3))
	_tube(bark, Vector3.ZERO, trunk_top, 0.6, 0.42, 7 if not far else 4)
	var ends := []
	for i in 3:
		var a := TAU * i / 3.0 + rng.randf_range(-0.4, 0.4)
		var e := trunk_top + Vector3(cos(a) * rng.randf_range(2.5, 4.0), rng.randf_range(3.5, 5.5), sin(a) * rng.randf_range(2.5, 4.0))
		_tube(bark, trunk_top, e, 0.4, 0.12, 6 if not far else 4, 0.0, 0.3)
		ends.append(e)
	var cards := 46 if not far else 10
	for i in cards:
		var e: Vector3 = ends[i % 3]
		var c: Vector3 = e + Vector3(rng.randf_range(-3.2, 3.2), rng.randf_range(-1.8, 2.4), rng.randf_range(-3.2, 3.2))
		var size := rng.randf_range(2.0, 3.2) * (1.5 if far else 1.0)
		var a := rng.randf() * TAU
		var ax := Vector3(cos(a), rng.randf_range(-0.3, 0.3), sin(a)).normalized() * size
		var ay := Vector3(0, 1, 0).rotated(ax.normalized(), rng.randf_range(-0.6, 0.6)) * size * 0.85
		_card(lv, c, ax, ay, ax.cross(ay).normalized(), 0.4, 1.0)
	return _multi([[bark, bark_mat()], [lv, foliage_mat("leaves", Color(0.95, 1.0, 0.85), 0.22)]])

## Kuru ağaç: dallanan yapraksız gövde
static func _dead_tree(rng: RandomNumberGenerator) -> ArrayMesh:
	var bark := _st()
	var top := Vector3(rng.randf_range(-0.5, 0.5), rng.randf_range(4.5, 7.0), rng.randf_range(-0.5, 0.5))
	_tube(bark, Vector3.ZERO, top, 0.32, 0.12, 7)
	var stack := [[top, Vector3(0, 1, 0), 2.6, 0.12, 0]]
	while stack.size() > 0:
		var it: Array = stack.pop_back()
		var p: Vector3 = it[0]; var d: Vector3 = it[1]; var L: float = it[2]; var r: float = it[3]; var depth: int = it[4]
		if depth > 3: continue
		for k in (3 if depth < 2 else 2):
			var nd := (d + Vector3(rng.randf_range(-1, 1), rng.randf_range(0.0, 0.8), rng.randf_range(-1, 1))).normalized()
			var e := p + nd * L * rng.randf_range(0.7, 1.1)
			_tube(bark, p, e, r, r * 0.55, 5 if depth < 2 else 3, 0.0, 0.2)
			stack.append([e, nd, L * 0.62, r * 0.55, depth + 1])
	# gövdeden çıkan alçak dallar
	for k in 2:
		var y := rng.randf_range(1.8, 3.5)
		var a := rng.randf() * TAU
		_tube(bark, Vector3(0, y, 0), Vector3(cos(a) * 2.0, y + 1.2, sin(a) * 2.0), 0.1, 0.03, 4, 0.0, 0.2)
	return _multi([[bark, dead_bark_mat()]])

## Çalı: radyal dik kartlar
static func _bush(rng: RandomNumberGenerator, tex: String, tint: Color, w: float, h: float) -> ArrayMesh:
	var st := _st()
	var n := 4
	for i in n:
		var a := PI * i / n + rng.randf_range(-0.2, 0.2)
		var ax := Vector3(cos(a), 0, sin(a)) * w * 0.5
		var c := Vector3(rng.randf_range(-0.15, 0.15), h * 0.5, rng.randf_range(-0.15, 0.15))
		_card(st, c, ax, Vector3(0, h * 0.5, 0), ax.cross(Vector3.UP).normalized(), 0.0, 0.6)
	# üst yatay kart (yukarıdan bakınca dolu görünsün)
	_card(st, Vector3(0, h * 0.72, 0), Vector3(w * 0.42, 0, 0), Vector3(0, 0, w * 0.42), Vector3.UP, 0.3, 0.5)
	return _multi([[st, foliage_mat(tex, tint, 0.08)]])

## Saguaro kaktüsü: gövde + 0-3 kol
static func _saguaro(rng: RandomNumberGenerator) -> ArrayMesh:
	var st := _st()
	var h := rng.randf_range(5.0, 8.5)
	var r := 0.32
	_tube(st, Vector3.ZERO, Vector3(0, h, 0), r, r * 0.92, 10)
	_cap(st, Vector3(0, h, 0), r * 0.92, 10)
	var arms := rng.randi_range(0, 3)
	for i in arms:
		var a := TAU * i / maxf(arms, 1) + rng.randf_range(-0.5, 0.5)
		var dir := Vector3(cos(a), 0, sin(a))
		var y := rng.randf_range(h * 0.35, h * 0.6)
		var out := Vector3(0, y, 0) + dir * 1.0
		_tube(st, Vector3(0, y, 0) + dir * 0.1, out + Vector3(0, 0.25, 0), r * 0.62, r * 0.62, 8)
		var top := out + Vector3(0, rng.randf_range(1.4, 2.6), 0)
		_tube(st, out + Vector3(0, 0.1, 0), top, r * 0.62, r * 0.58, 8)
		_cap(st, top, r * 0.58, 8)
	return _multi([[st, cactus_mat()]])

static func _cap(st: SurfaceTool, c: Vector3, r: float, seg: int) -> void:
	var tip := c + Vector3(0, r * 0.8, 0)
	for i in seg:
		var a0 := TAU * i / seg; var a1 := TAU * (i + 1) / seg
		var p0 := c + Vector3(cos(a0) * r, 0, sin(a0) * r)
		var p1 := c + Vector3(cos(a1) * r, 0, sin(a1) * r)
		for q in [[p0, Vector3(cos(a0), 0.5, sin(a0))], [tip, Vector3.UP], [p1, Vector3(cos(a1), 0.5, sin(a1))]]:
			st.set_color(Color(0, 0, 0)); st.set_normal(q[1].normalized()); st.set_uv(Vector2(0.5, 0.5)); st.add_vertex(q[0])

## Kaya: gürültüyle bozulmuş küre (triplanar kaya dokusu)
static func _rock(rng: RandomNumberGenerator, desert: bool, size: float) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = size; sm.height = size * 2.0
	sm.radial_segments = 16; sm.rings = 9
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = rng.randi(); n.frequency = 0.9 / size; n.fractal_octaves = 4
	var squash := rng.randf_range(0.45, 0.75)
	var stretch := Vector3(rng.randf_range(0.8, 1.3), 1.0, rng.randf_range(0.8, 1.3))
	for i in verts.size():
		var v := verts[i]
		var k := 1.0 + n.get_noise_3dv(v * 1.3) * 0.45
		# kumtaşı benzeri düz yüzeyler
		v = v * k * stretch
		v.y *= squash
		if v.y < -0.15 * size: v.y = -0.15 * size
		verts[i] = v
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	arr[Mesh.ARRAY_TANGENT] = null
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	var st := SurfaceTool.new()
	st.create_from(am, 0)
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, rock_mat(desert))
	return out
