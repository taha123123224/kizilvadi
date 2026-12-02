class_name Terrain
extends Node3D
## 1 km² prosedürel western arazisi:
##  - batı: çamlı tepeler, kuzey: sarp dağlar, orta: nehir vadisi ve otlak ovası,
##  - doğu: kızıl çöl, mesalar ve kanyon, kenarlar: doğal sınır dağları.
## Yükseklik + biyom verisi CPU'da üretilir, 64 parçalı mesh + HeightMapShape3D çarpışması kurulur.

const SIZE := 1024.0
const HALF := 512.0
const RES := 513
const SPACING := SIZE / (RES - 1)
const CHUNKS := 8
const QUADS := (RES - 1) / CHUNKS   # 64

# Önemli yerler (x, z)
const CAMP := Vector2(-185, 125)
const TOWN := Vector2(150, -40)
const BANDIT := Vector2(335, 248)
const RANCH := Vector2(-40, -230)
const LOOKOUT := Vector2(-300, -330)

var heights := PackedFloat32Array()
var biome := PackedColorArray()     # r=yol, g=nehir/çakıl, b=çöl, a=orman
var material: ShaderMaterial
var roads: Array = []               # [[Vector2,...], ...]
var _n_base := FastNoiseLite.new()
var _n_ridge := FastNoiseLite.new()
var _n_mesa := FastNoiseLite.new()
var _n_detail := FastNoiseLite.new()
var _n_mask := FastNoiseLite.new()
var _flat: Array = []               # [Vector2 merkez, yarıçap, geçiş, hedef_y]

func _init() -> void:
	name = "Terrain"
	_n_base.seed = 1881; _n_base.frequency = 0.0028; _n_base.fractal_octaves = 5
	_n_ridge.seed = 77; _n_ridge.frequency = 0.0045; _n_ridge.fractal_type = FastNoiseLite.FRACTAL_RIDGED; _n_ridge.fractal_octaves = 5
	_n_mesa.seed = 314; _n_mesa.frequency = 0.0065; _n_mesa.fractal_octaves = 3
	_n_detail.seed = 9; _n_detail.frequency = 0.035; _n_detail.fractal_octaves = 3
	_n_mask.seed = 55; _n_mask.frequency = 0.012; _n_mask.fractal_octaves = 2

# ------------------------------------------------------------------ Yükseklik fonksiyonu
static func river_x(z: float) -> float:
	return 38.0 + 70.0 * sin(z * 0.006) + 22.0 * sin(z * 0.017 + 1.3)

static func canyon_z(x: float) -> float:
	return 250.0 + 45.0 * sin(x * 0.012 + 0.5)

func _raw_height(x: float, z: float) -> float:
	var h := _n_base.get_noise_2d(x, z) * 16.0 + 6.0
	h += _n_detail.get_noise_2d(x, z) * 0.9
	var river_d := absf(x - river_x(z))
	var gorge := smoothstep(14.0, 90.0, river_d)
	# batı tepeleri
	var wf := smoothstep(-70.0, -400.0, x)
	h += wf * ((_n_ridge.get_noise_2d(x, z) * 0.5 + 0.5) * 52.0 + 6.0) * gorge
	# kuzey dağları
	var nf := smoothstep(-140.0, -470.0, z)
	h += nf * ((_n_ridge.get_noise_2d(x * 0.8 + 300.0, z) * 0.5 + 0.5) * 105.0 + 22.0) * gorge
	# doğu çölü: mesalar
	var ef := smoothstep(175.0, 300.0, x)
	if ef > 0.0:
		var m := _n_mesa.get_noise_2d(x, z)
		var plateau := smoothstep(0.12, 0.2, m) * 34.0 + smoothstep(0.36, 0.41, m) * 18.0
		var cz := canyon_z(x)
		var canyon := 1.0 - smoothstep(9.0, 34.0, absf(z - cz))
		h += ef * (plateau * (1.0 - canyon) - canyon * 9.0 + 3.0)
	# nehir vadisi ve yatağı
	var bank := 1.0 - smoothstep(10.0, 70.0, river_d)
	h = lerpf(h, minf(h, 3.0 + _n_base.get_noise_2d(x * 0.5, z * 0.5) * 3.0), bank * 0.85)
	h -= (1.0 - smoothstep(3.0, 10.0, river_d)) * 2.6
	# harita sınırı
	var edge := maxf(absf(x), absf(z))
	h += smoothstep(420.0, 505.0, edge) * (70.0 + _n_ridge.get_noise_2d(x, z) * 40.0)
	return h

func _height(x: float, z: float) -> float:
	var h := _raw_height(x, z)
	for f in _flat:
		var d: float = Vector2(x, z).distance_to(f[0])
		var w := 1.0 - smoothstep(f[1], f[1] + f[2], d)
		if w > 0.0:
			h = lerpf(h, f[3], w)
	return h

# ------------------------------------------------------------------ Üretim
func generate() -> void:
	# Düzleştirilecek alanlar (kamp, kasaba, haydut kampı, çiftlik, gözetleme)
	_flat = []
	for spec in [[CAMP, 26.0, 26.0], [TOWN, 88.0, 40.0], [BANDIT, 24.0, 14.0], [RANCH, 30.0, 25.0]]:
		_flat.append([spec[0], spec[1], spec[2], _raw_height(spec[0].x, spec[0].y)])
	_build_roads()
	heights.resize(RES * RES)
	biome.resize(RES * RES)
	for iz in RES:
		var z := -HALF + iz * SPACING
		for ix in RES:
			var x := -HALF + ix * SPACING
			var i := iz * RES + ix
			heights[i] = _height(x, z)
			biome[i] = _biome_raw(x, z)
	# yol yüzeyini yumuşat (tümsekleri kırp)
	_smooth_roads()
	_build_material()
	_build_meshes()
	_build_collision()

func _biome_raw(x: float, z: float) -> Color:
	var m := _n_mask.get_noise_2d(x, z) * 0.5 + 0.5
	var desert := clampf(smoothstep(150.0, 260.0, x + (m - 0.5) * 60.0), 0.0, 1.0)
	var forest := clampf(smoothstep(-60.0, -200.0, x + (m - 0.5) * 90.0) * smoothstep(0.25, 0.55, m + 0.2), 0.0, 1.0)
	forest = maxf(forest, smoothstep(-150.0, -300.0, z) * smoothstep(0.35, 0.6, m) * (1.0 - desert))
	var river_d := absf(x - river_x(z))
	var gravel := 1.0 - smoothstep(6.0, 12.0 + m * 4.0, river_d)
	var road := _road_weight(x, z)
	return Color(road, gravel, desert, forest)

func _build_roads() -> void:
	roads = [
		[CAMP, Vector2(-120, 90), Vector2(-40, 40), Vector2(20, 5), Vector2(60, -25), Vector2(TOWN.x - 80, TOWN.y)],
		[Vector2(TOWN.x + 80, TOWN.y), Vector2(250, 0), Vector2(300, 90), Vector2(320, 180), BANDIT],
		[Vector2(TOWN.x - 30, TOWN.y - 20), Vector2(80, -130), Vector2(20, -200), RANCH],
		[Vector2(TOWN.x - 80, TOWN.y), Vector2(TOWN.x + 80, TOWN.y)],
	]

func _road_weight(x: float, z: float) -> float:
	var p := Vector2(x, z)
	var best := 1e9
	for r in roads:
		for k in r.size() - 1:
			var a: Vector2 = r[k]; var b: Vector2 = r[k + 1]
			if p.x < minf(a.x, b.x) - 12.0 or p.x > maxf(a.x, b.x) + 12.0: continue
			if p.y < minf(a.y, b.y) - 12.0 or p.y > maxf(a.y, b.y) + 12.0: continue
			var q := Geometry2D.get_closest_point_to_segment(p, a, b)
			best = minf(best, p.distance_to(q))
	return 1.0 - smoothstep(1.8, 4.2, best)

func _smooth_roads() -> void:
	var src := heights.duplicate()
	for iz in range(1, RES - 1):
		for ix in range(1, RES - 1):
			var i := iz * RES + ix
			var r: float = biome[i].r
			if r > 0.05:
				var avg := (src[i - 1] + src[i + 1] + src[i - RES] + src[i + RES] + src[i] * 2.0) / 6.0
				heights[i] = lerpf(src[i], avg, r) - r * 0.08

# ------------------------------------------------------------------ Sorgular
func height_at(x: float, z: float) -> float:
	var fx := clampf((x + HALF) / SPACING, 0.0, RES - 1.001)
	var fz := clampf((z + HALF) / SPACING, 0.0, RES - 1.001)
	var ix := int(fx); var iz := int(fz)
	var tx := fx - ix; var tz := fz - iz
	var i := iz * RES + ix
	var h0 := lerpf(heights[i], heights[i + 1], tx)
	var h1 := lerpf(heights[i + RES], heights[i + RES + 1], tx)
	return lerpf(h0, h1, tz)

func normal_at(x: float, z: float) -> Vector3:
	var e := SPACING
	return Vector3(height_at(x - e, z) - height_at(x + e, z), 2.0 * e, height_at(x, z - e) - height_at(x, z + e)).normalized()

func biome_at(x: float, z: float) -> Color:
	var ix := clampi(int(round((x + HALF) / SPACING)), 0, RES - 1)
	var iz := clampi(int(round((z + HALF) / SPACING)), 0, RES - 1)
	return biome[iz * RES + ix]

func river_distance(x: float, z: float) -> float:
	return absf(x - river_x(z))

func water_level(z: float) -> float:
	# nehir yüzeyi: kıyı yüksekliğinin biraz altı
	var x := river_x(z)
	return minf(height_at(x - 11.0, z), height_at(x + 11.0, z)) - 0.9

func is_in_water(p: Vector3) -> bool:
	return river_distance(p.x, p.z) < 8.0 and p.y < water_level(p.z) + 0.3

# ------------------------------------------------------------------ Malzeme
const LAYERS := ["grass", "forest", "dirt", "rock", "desert", "gravel", "road"]
const LAYER_SCALE := [0.16, 0.2, 0.2, 0.09, 0.14, 0.25, 0.22]

func _build_material() -> void:
	material = ShaderMaterial.new()
	material.shader = load("res://shaders/terrain.gdshader")
	var albs: Array[Image] = []; var nrms: Array[Image] = []; var rghs: Array[Image] = []
	TEX_RES = 2048 if (AssetDB.ph_texture_count >= 4 and int(Game.settings.kalite) >= 1) else 1024
	var tints := PackedVector3Array()
	for slot in LAYERS:
		var t := AssetDB.tex_set(slot)
		albs.append(_prep(t.albedo, Image.FORMAT_RGBA8))
		nrms.append(_prep(t.normal, Image.FORMAT_RGBA8))
		rghs.append(_prep(t.rough, Image.FORMAT_L8))
		var c: Color = t.tint
		tints.append(Vector3(c.r, c.g, c.b))
	var a := Texture2DArray.new(); a.create_from_images(albs)
	var n := Texture2DArray.new(); n.create_from_images(nrms)
	var r := Texture2DArray.new(); r.create_from_images(rghs)
	material.set_shader_parameter("albedo_arr", a)
	material.set_shader_parameter("normal_arr", n)
	material.set_shader_parameter("rough_arr", r)
	material.set_shader_parameter("tints", tints)
	material.set_shader_parameter("scales", PackedFloat32Array(LAYER_SCALE))
	var nt := NoiseTexture2D.new()
	var fn := FastNoiseLite.new(); fn.frequency = 0.012; fn.fractal_octaves = 4
	nt.noise = fn; nt.seamless = true; nt.width = 512; nt.height = 512
	material.set_shader_parameter("macro_noise", nt)

var TEX_RES := 1024
func _prep(tex: Texture2D, fmt: int) -> Image:
	var img: Image
	if tex == null:
		img = Image.create(TEX_RES, TEX_RES, false, fmt)
		img.fill(Color(0.5, 0.5, 1.0) if fmt == Image.FORMAT_RGBA8 else Color(0.8, 0.8, 0.8))
	else:
		img = tex.get_image()
		if img == null:
			img = Image.create(TEX_RES, TEX_RES, false, fmt)
			img.fill(Color(0.5, 0.5, 0.5))
		img = img.duplicate()
		if img.is_compressed():
			img.decompress()
		if img.has_mipmaps():
			img.clear_mipmaps()
	img.convert(fmt)
	if img.get_width() != TEX_RES or img.get_height() != TEX_RES:
		img.resize(TEX_RES, TEX_RES, Image.INTERPOLATE_LANCZOS)
	img.generate_mipmaps()
	return img

# ------------------------------------------------------------------ Mesh
func _build_meshes() -> void:
	for cz in CHUNKS:
		for cx in CHUNKS:
			var mi := MeshInstance3D.new()
			mi.name = "Chunk_%d_%d" % [cx, cz]
			mi.mesh = _chunk_mesh(cx, cz)
			mi.material_override = material
			mi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON
			add_child(mi)

func _chunk_mesh(cx: int, cz: int) -> ArrayMesh:
	var n := QUADS + 1
	var verts := PackedVector3Array(); verts.resize(n * n)
	var norms := PackedVector3Array(); norms.resize(n * n)
	var tans := PackedFloat32Array(); tans.resize(n * n * 4)
	var cols := PackedColorArray(); cols.resize(n * n)
	var idx := PackedInt32Array(); idx.resize(QUADS * QUADS * 6)
	var k := 0
	for lz in n:
		var iz := cz * QUADS + lz
		for lx in n:
			var ix := cx * QUADS + lx
			var i := iz * RES + ix
			var x := -HALF + ix * SPACING
			var z := -HALF + iz * SPACING
			verts[k] = Vector3(x, heights[i], z)
			var hl := heights[iz * RES + maxi(ix - 1, 0)]
			var hr := heights[iz * RES + mini(ix + 1, RES - 1)]
			var hd := heights[maxi(iz - 1, 0) * RES + ix]
			var hu := heights[mini(iz + 1, RES - 1) * RES + ix]
			var nn := Vector3(hl - hr, 2.0 * SPACING, hd - hu).normalized()
			norms[k] = nn
			var t := Vector3(1, 0, 0)
			t = (t - nn * nn.dot(t)).normalized()
			tans[k * 4] = t.x; tans[k * 4 + 1] = t.y; tans[k * 4 + 2] = t.z; tans[k * 4 + 3] = 1.0
			cols[k] = biome[i]
			k += 1
	var j := 0
	for lz in QUADS:
		for lx in QUADS:
			var a := lz * n + lx
			var b := a + 1
			var c := a + n
			var d := c + 1
			idx[j] = a; idx[j + 1] = b; idx[j + 2] = c
			idx[j + 3] = b; idx[j + 4] = d; idx[j + 5] = c
			j += 6
	var arr := []
	arr.resize(Mesh.ARRAY_MAX)
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = norms
	arr[Mesh.ARRAY_TANGENT] = tans
	arr[Mesh.ARRAY_COLOR] = cols
	arr[Mesh.ARRAY_INDEX] = idx
	var m := ArrayMesh.new()
	m.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	return m

func _build_collision() -> void:
	var body := StaticBody3D.new()
	body.name = "TerrainBody"
	var cs := CollisionShape3D.new()
	var hs := HeightMapShape3D.new()
	hs.map_width = RES
	hs.map_depth = RES
	hs.map_data = heights
	cs.shape = hs
	cs.scale = Vector3(SPACING, 1.0, SPACING)
	body.add_child(cs)
	add_child(body)

# ------------------------------------------------------------------ Harita görüntüsü
func make_map_image(px := 512) -> Image:
	var img := Image.create(px, px, false, Image.FORMAT_RGB8)
	var light := Vector3(-1, 1.6, -0.8).normalized()
	for py in px:
		for pxx in px:
			var x := -HALF + (pxx + 0.5) * SIZE / px
			var z := -HALF + (py + 0.5) * SIZE / px
			var h := height_at(x, z)
			var b := biome_at(x, z)
			var nrm := normal_at(x, z)
			var c := Color(0.62, 0.58, 0.40)          # kuru otlak
			c = c.lerp(Color(0.33, 0.40, 0.25), b.a)   # orman
			c = c.lerp(Color(0.70, 0.42, 0.27), b.b)   # çöl
			c = c.lerp(Color(0.55, 0.52, 0.48), smoothstep(0.35, 0.6, 1.0 - nrm.y))
			c = c.lerp(Color(0.8, 0.74, 0.6), b.r * 0.9)
			c = c.lerp(Color(0.85, 0.85, 0.85), smoothstep(70.0, 130.0, h) * 0.5)
			var shade := clampf(nrm.dot(light) * 1.15, 0.35, 1.2)
			c = c * shade
			if river_distance(x, z) < 6.5:
				c = Color(0.27, 0.42, 0.5)
			# kontur çizgileri
			if fmod(h + 1000.0, 10.0) < 0.35:
				c = c.darkened(0.12)
			img.set_pixel(pxx, py, Color(c.r * 0.92 + 0.06, c.g * 0.9 + 0.06, c.b * 0.85 + 0.05))
	return img
