extends Node
## Tüm görsel kaynakların tek merkezden yüklendiği yer.
## Önce tools/ASSETLERI_INDIR.bat ile indirilen Poly Haven (CC0) dosyalarını arar,
## bulamazsa projeyle gelen yedek dokuları / basit modelleri kullanır.

const PH_TEX := "res://assets/polyhaven/textures/%s/%s.jpg"   # id, albedo|normal|rough
const PH_MODEL := "res://assets/polyhaven/models/%s/%s.gltf"  # id, id
const FB := "res://assets/textures/fallback/"

## Arazi ve yapı dokuları: Poly Haven ID'si + yedek dosyalar
const TEXTURES := {
	"grass":  {"ph": ["aerial_grass_rock", "grass_path_2"], "fb": ["grass_alb.png", "flat_nrm.png", "rough_high.png"], "tint": Color(0.98, 0.86, 0.55)},
	"forest": {"ph": ["forest_ground_04", "forrest_ground_01"], "fb": ["forest_alb.png", "ground_nrm.png", "ground_rgh.png"], "tint": Color(1, 1, 1)},
	"dirt":   {"ph": ["dry_ground_01", "brown_mud_dry"], "fb": ["dirt_alb.png", "ground_nrm.png", "ground_rgh.png"], "tint": Color(1, 1, 1)},
	"rock":   {"ph": ["rock_boulder_cracked", "aerial_rocks_02"], "fb": ["rock_alb.png", "rock_nrm.png", "rock_rgh.png"], "tint": Color(1, 1, 1)},
	"desert": {"ph": ["red_laterite_soil_stones", "red_dirt_mud_01"], "fb": ["desert_alb.png", "ground_nrm.png", "ground_rgh.png"], "tint": Color(1, 1, 1)},
	"gravel": {"ph": ["dry_riverbed_rock", "gravel_road"], "fb": ["gravel_alb.png", "ground_nrm.png", "ground_rgh.png"], "tint": Color(1, 1, 1)},
	"road":   {"ph": ["gravel_road", "dirt_floor"], "fb": ["dirt_alb.png", "ground_nrm.png", "ground_rgh.png"], "tint": Color(0.9, 0.85, 0.8)},
	"planks": {"ph": ["brown_planks_07", "old_planks_02"], "fb": ["planks_alb.png", "planks_nrm.png", "planks_rgh.png"], "tint": Color(1, 1, 1)},
	"planks_dark": {"ph": ["dark_planks", "brown_planks_09"], "fb": ["planks_alb.png", "planks_nrm.png", "planks_rgh.png"], "tint": Color(0.62, 0.55, 0.5)},
	"siding": {"ph": ["raw_plank_wall", "planks_brown_10"], "fb": ["siding_alb.png", "planks_nrm.png", "planks_rgh.png"], "tint": Color(1, 1, 1)},
	"roof":   {"ph": ["roof_planks", "brown_planks_08"], "fb": ["planks_alb.png", "planks_nrm.png", "planks_rgh.png"], "tint": Color(0.6, 0.55, 0.52)},
	"floor":  {"ph": ["old_wood_floor", "plank_flooring_03"], "fb": ["planks_alb.png", "planks_nrm.png", "planks_rgh.png"], "tint": Color(0.85, 0.8, 0.75)},
	"canvas": {"ph": [], "fb": ["canvas_alb.png", "flat_nrm.png", "rough_high.png"], "tint": Color(1, 1, 1)},
}

## Model grupları (tamamı Poly Haven CC0)
const MODELS := {
	"pine":        ["pine_tree_01", "fir_tree_01"],
	"sapling":     ["pine_sapling_medium", "fir_sapling_medium", "pine_sapling_small"],
	"dead_tree":   ["dead_tree_trunk", "dead_tree_trunk_02", "dead_quiver_trunk"],
	"desert_tree": ["quiver_tree_01", "quiver_tree_02"],
	"boulder":     ["boulder_01", "namaqualand_boulder_02", "namaqualand_boulder_03", "namaqualand_boulder_04", "namaqualand_boulder_05", "namaqualand_boulder_06"],
	"cliff":       ["namaqualand_cliff_01", "namaqualand_cliff_02", "rock_face_01", "rock_face_02"],
	"stones":      ["namaqualand_rocks_01", "namaqualand_stones_01", "rock_07", "rock_09"],
	"grass_tuft":  ["grass_medium_01", "grass_medium_02", "grass_bermuda_01"],
	"succulent":   ["othonna_cerarioides", "cheiridopsis_succulent", "crystalline_iceplant"],
	"debris":      ["dry_branches_medium_01", "bark_debris_01", "pine_roots"],
	"firewood":    ["dry_branches_medium_01"],
}

## Tekil prop'lar (Poly Haven ID -> yedek tür)
const PROPS := {
	"stone_fire_pit": "campfire", "wooden_barrels_01": "barrel", "wooden_crate_02": "crate", "old_military_crate": "crate",
	"wooden_lantern_01": "lantern", "Lantern_01": "lantern", "wooden_axe": "axe", "rusted_spade_01": "axe",
	"wooden_bucket_01": "bucket", "WoodenChair_01": "chair", "WoodenTable_01": "table", "Rockingchair_01": "chair",
	"wooden_stool_01": "stool", "round_wooden_table_01": "table", "painted_wooden_bench": "bench", "wine_bottles_01": "bottles",
	"old_bed_frame": "bed", "treasure_chest": "crate", "medical_box": "crate", "pot_enamel_01": "pot", "brass_pot_01": "pot",
	"vintage_binocular": "small", "seadogs_compass": "small", "vintage_lighter": "small", "wooden_picnic_table": "table",
	"wooden_bucket_02": "bucket", "wooden_stool_02": "stool", "painted_wooden_shelves": "shelf", "Shelf_01": "shelf",
}

var _tex_cache := {}
var _scene_cache := {}
var _mesh_cache := {}
var ph_texture_count := 0
var ph_model_count := 0
## exe olarak çalışırken Poly Haven dosyaları exe'nin yanındaki assets/polyhaven klasöründen okunur
var ext_root := ""

func _ready() -> void:
	if not OS.has_feature("editor"):
		# launcher düzeni: KizilVadi/assets/polyhaven + KizilVadi/data/KizilVadiOyun.exe
		var exe_dir := OS.get_executable_path().get_base_dir()
		for cand in [exe_dir.path_join("assets/polyhaven"), exe_dir.get_base_dir().path_join("assets/polyhaven")]:
			if DirAccess.dir_exists_absolute(cand):
				ext_root = cand
				break
		if ext_root == "":
			ext_root = exe_dir.path_join("assets/polyhaven")
	print("[AssetDB] dış asset klasörü: ", ext_root if ext_root != "" else "(editör: res://)")
	for slot in TEXTURES:
		if _find_ph_tex(slot) != "":
			ph_texture_count += 1
	for g in MODELS:
		for id in MODELS[g]:
			if has_model(id):
				ph_model_count += 1
	for id in PROPS:
		if has_model(id):
			ph_model_count += 1
	print("[AssetDB] Poly Haven doku slotu: %d/%d, model: %d" % [ph_texture_count, TEXTURES.size(), ph_model_count])

# ------------------------------------------------------------------ Dosya erişimi
func _ext_tex(id: String, kind: String) -> String:
	return ext_root.path_join("textures/%s/%s.jpg" % [id, kind]) if ext_root != "" else ""

func _ext_model(id: String) -> String:
	return ext_root.path_join("models/%s/%s.gltf" % [id, id]) if ext_root != "" else ""

func _tex_exists(id: String, kind: String) -> bool:
	if ResourceLoader.exists(PH_TEX % [id, kind]):
		return true
	var e := _ext_tex(id, kind)
	return e != "" and FileAccess.file_exists(e)

func _load_tex(id: String, kind: String) -> Texture2D:
	if ResourceLoader.exists(PH_TEX % [id, kind]):
		return load(PH_TEX % [id, kind])
	var e := _ext_tex(id, kind)
	if e != "" and FileAccess.file_exists(e):
		var img := Image.load_from_file(e)
		if img:
			img.generate_mipmaps()
			return ImageTexture.create_from_image(img)
	return null

# ------------------------------------------------------------------ Dokular
func _find_ph_tex(slot: String) -> String:
	for id in TEXTURES[slot]["ph"]:
		if _tex_exists(id, "albedo"):
			return id
	return ""

func has_ph_texture(slot: String) -> bool:
	return _find_ph_tex(slot) != ""

## {albedo, normal, rough, tint, ph}
func tex_set(slot: String) -> Dictionary:
	if _tex_cache.has(slot):
		return _tex_cache[slot]
	var def: Dictionary = TEXTURES[slot]
	var out := {"albedo": null, "normal": null, "rough": null, "tint": def["tint"], "ph": false}
	var id := _find_ph_tex(slot)
	if id != "":
		out.albedo = _load_tex(id, "albedo")
		out.normal = _load_tex(id, "normal") if _tex_exists(id, "normal") else load(FB + "flat_nrm.png")
		out.rough = _load_tex(id, "rough") if _tex_exists(id, "rough") else load(FB + "rough_high.png")
		out.tint = Color(1, 1, 1) if slot != "grass" else Color(1.0, 0.95, 0.82)
		out.ph = true
	elif def["fb"].size() == 3:
		out.albedo = load(FB + def["fb"][0])
		out.normal = load(FB + def["fb"][1])
		out.rough = load(FB + def["fb"][2])
	else:
		out.albedo = _wood_noise_texture()
		out.normal = load(FB + "flat_nrm.png")
		out.rough = load(FB + "rough_high.png")
	_tex_cache[slot] = out
	return out

var _wood_tex: Texture2D
func _wood_noise_texture() -> Texture2D:
	if _wood_tex: return _wood_tex
	var n := FastNoiseLite.new()
	n.noise_type = FastNoiseLite.TYPE_CELLULAR
	n.frequency = 0.02
	var nt := NoiseTexture2D.new()
	nt.width = 256; nt.height = 256; nt.seamless = true
	nt.noise = n
	var g := Gradient.new()
	g.set_color(0, Color(0.55, 0.55, 0.55)); g.set_color(1, Color(1, 1, 1))
	nt.color_ramp = g
	_wood_tex = nt
	return nt

## Yapılar için hazır PBR malzeme
func material(slot: String, uv_scale := Vector3(1, 1, 1), triplanar := true) -> StandardMaterial3D:
	var key := "%s_%s_%s" % [slot, uv_scale, triplanar]
	if _tex_cache.has("mat_" + key):
		return _tex_cache["mat_" + key]
	var t := tex_set(slot)
	var m := StandardMaterial3D.new()
	m.albedo_texture = t.albedo
	m.albedo_color = t.tint
	m.normal_enabled = true
	m.normal_texture = t.normal
	m.roughness_texture = t.rough
	m.roughness_texture_channel = BaseMaterial3D.TEXTURE_CHANNEL_GRAYSCALE
	m.uv1_scale = uv_scale
	m.uv1_triplanar = triplanar
	m.uv1_world_triplanar = triplanar
	m.texture_filter = BaseMaterial3D.TEXTURE_FILTER_LINEAR_WITH_MIPMAPS_ANISOTROPIC
	_tex_cache["mat_" + key] = m
	return m

func color_material(c: Color, rough := 0.85, metal := 0.0) -> StandardMaterial3D:
	var m := StandardMaterial3D.new()
	m.albedo_color = c
	m.roughness = rough
	m.metallic = metal
	return m

# ------------------------------------------------------------------ Modeller
func has_model(id: String) -> bool:
	if ResourceLoader.exists(PH_MODEL % [id, id]):
		return true
	var e := _ext_model(id)
	return e != "" and FileAccess.file_exists(e)

func available(group: String) -> Array:
	var a := []
	for id in MODELS.get(group, []):
		if has_model(id):
			a.append(id)
	return a

## Modelin şablon düğümü (önbellekli). İçe aktarılmış sahne ya da çalışma anında okunan glTF.
func _template(id: String) -> Node3D:
	if _scene_cache.has(id):
		return _scene_cache[id]
	var n: Node3D = null
	if ResourceLoader.exists(PH_MODEL % [id, id]):
		var ps: PackedScene = load(PH_MODEL % [id, id])
		if ps: n = ps.instantiate()
	else:
		var e := _ext_model(id)
		if e != "" and FileAccess.file_exists(e):
			var doc := GLTFDocument.new()
			var st := GLTFState.new()
			if doc.append_from_file(e, st) == OK:
				n = doc.generate_scene(st) as Node3D
				if n: _gen_lods(n)
	_scene_cache[id] = n
	return n

## Çalışma anında yüklenen modellere otomatik LOD üret (uzakta daha az üçgen)
func _gen_lods(root: Node) -> void:
	for mi in root.find_children("*", "MeshInstance3D", true, false):
		var m := (mi as MeshInstance3D).mesh
		if m is ArrayMesh and m.get_faces().size() > 9000:
			var im := ImporterMesh.new()
			for si in m.get_surface_count():
				im.add_surface(m.surface_get_primitive_type(si), m.surface_get_arrays(si), [], {}, m.surface_get_material(si))
			im.generate_lods(25.0, 60.0, [])
			(mi as MeshInstance3D).mesh = im.get_mesh()

## Prop örneği oluşturur; Poly Haven modeli yoksa yedek şekil döner.
func prop(id: String) -> Node3D:
	var t := _template(id)
	if t:
		var n: Node3D = t.duplicate()
		_tune_imported(n)
		return n
	return Fallback.make(PROPS.get(id, "crate"))

func _tune_imported(n: Node) -> void:
	for c in n.find_children("*", "GeometryInstance3D", true, false):
		(c as GeometryInstance3D).visibility_range_end = 160.0
		(c as GeometryInstance3D).visibility_range_end_margin = 10.0

## MultiMesh için bir modelin mesh parçalarını [mesh, yerel_transform] olarak döndürür.
func mesh_parts(id: String) -> Array:
	if _mesh_cache.has(id):
		return _mesh_cache[id]
	var parts := []
	var root := _template(id)
	if root:
		for mi in root.find_children("*", "MeshInstance3D", true, false):
			var xf := Transform3D.IDENTITY
			var node: Node = mi
			while node != null and node != root:
				if node is Node3D:
					xf = (node as Node3D).transform * xf
				node = node.get_parent()
			var mesh: Mesh = (mi as MeshInstance3D).mesh
			if mesh:
				for si in mesh.get_surface_count():
					var om: Material = (mi as MeshInstance3D).get_surface_override_material(si)
					if om:
						mesh.surface_set_material(si, om)
				parts.append([mesh, xf])
	_mesh_cache[id] = parts
	return parts

## Modelin yaklaşık sınırları (çarpışma için)
func model_bounds(id: String) -> AABB:
	var parts := mesh_parts(id)
	var box := AABB()
	var first := true
	for p in parts:
		var b: AABB = p[1] * (p[0] as Mesh).get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

func _exit_tree() -> void:
	# Önbellekteki şablon düğümleri sahnede değil; kapanışta elle serbest bırak
	for k in _scene_cache:
		var n = _scene_cache[k]
		if n is Node and is_instance_valid(n) and not (n as Node).is_inside_tree():
			(n as Node).free()
	_scene_cache.clear()
