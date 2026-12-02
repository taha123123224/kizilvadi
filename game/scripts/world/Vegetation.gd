class_name Vegetation
extends Node3D
## Western bitki örtüsü dağıtıcısı (Flora ile üretilen düşük poligonlu modeller).
## 128 m'lik parçalara bölünmüş MultiMesh'ler; ağaçlarda yakın/uzak iki seviye (LOD).

const CHUNK := 128.0
var terrain: Terrain
var quality := 2
var _buckets := {}   # "kind|variant|cx|cz" -> Array[Transform3D]
var firewood_spots: Array[Vector3] = []

# tür -> [adet, varyant sayısı, yakın menzil, uzak menzil (0=yok), gölge, çarpışma yarıçapı]
const RULES := {
	"pine":         [1500, 4, 150.0, 650.0, true, 0.45],
	"cottonwood":   [260, 3, 160.0, 600.0, true, 0.6],
	"dead_tree":    [160, 3, 260.0, 0.0, true, 0.3],
	"saguaro":      [420, 4, 320.0, 0.0, true, 0.35],
	"sage":         [5200, 3, 110.0, 0.0, false, 0.0],
	"desert_shrub": [2200, 2, 100.0, 0.0, false, 0.0],
	"rock":         [1100, 4, 180.0, 0.0, false, 0.0],
	"rock_desert":  [700, 4, 200.0, 0.0, false, 0.0],
	"boulder":      [140, 3, 600.0, 0.0, true, 2.2],
	"boulder_desert": [160, 3, 650.0, 0.0, true, 2.6],
}

func build(t: Terrain, q: int) -> void:
	terrain = t
	quality = q
	name = "Vegetation"
	var mult: float = [0.45, 0.7, 1.0, 1.3][clampi(q, 0, 3)]
	var range_mult: float = [0.7, 0.85, 1.0, 1.25][clampi(q, 0, 3)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 18810
	var colliders := StaticBody3D.new()
	colliders.name = "VegColliders"
	add_child(colliders)
	for kind in RULES:
		var rule: Array = RULES[kind]
		var want := int(rule[0] * (mult if kind not in ["boulder", "boulder_desert"] else 1.0))
		var placed := 0
		var tries := 0
		while placed < want and tries < want * 14:
			tries += 1
			var x := rng.randf_range(-Terrain.HALF + 20, Terrain.HALF - 20)
			var z := rng.randf_range(-Terrain.HALF + 20, Terrain.HALF - 20)
			var p := _accept(kind, x, z)
			if p <= 0.0 or rng.randf() > p:
				continue
			var y := terrain.height_at(x, z)
			var nrm := terrain.normal_at(x, z)
			var v := rng.randi() % int(rule[1])
			var s := rng.randf_range(0.75, 1.25)
			if kind.begins_with("rock"): s = rng.randf_range(0.3, 1.4)
			if kind == "saguaro": s = rng.randf_range(0.8, 1.15)
			var basis := Basis(Vector3.UP, rng.randf() * TAU)
			if kind.begins_with("rock") or kind.begins_with("boulder"):
				basis = Basis(Quaternion(Vector3.UP, nrm)) * basis
			basis = basis.scaled(Vector3(s, s * (rng.randf_range(0.9, 1.15) if kind == "pine" else 1.0), s))
			var sink := 0.35 if kind.begins_with("boulder") else 0.05
			var xf := Transform3D(basis, Vector3(x, y - sink * s, z))
			_add(kind, v, xf)
			if kind == "dead_tree" or (kind == "pine" and rng.randf() < 0.08):
				firewood_spots.append(Vector3(x, y, z))
			if rule[5] > 0.0:
				_add_collider(colliders, kind, xf, s, rule[5])
			placed += 1
	_flush(range_mult)

## 0..1 olasılık (0 = koyma)
func _accept(kind: String, x: float, z: float) -> float:
	var b := terrain.biome_at(x, z)
	if b.r > 0.05: return 0.0
	var rd := terrain.river_distance(x, z)
	if rd < 10.0: return 0.0
	var p2 := Vector2(x, z)
	var near_place := p2.distance_to(Terrain.TOWN) < 100.0 or p2.distance_to(Terrain.CAMP) < 28.0 or p2.distance_to(Terrain.BANDIT) < 26.0 or p2.distance_to(Terrain.RANCH) < 36.0
	if near_place and kind not in ["sage", "rock", "desert_shrub"]:
		return 0.0
	if near_place:
		return 0.12
	var slope := 1.0 - terrain.normal_at(x, z).y
	var h := terrain.height_at(x, z)
	var desert := b.b
	var forest := b.a
	match kind:
		"pine":
			if slope > 0.38 or desert > 0.3: return 0.0
			return forest * 0.9 + smoothstep(30.0, 90.0, h) * 0.35 * (1.0 - desert) + 0.015
		"cottonwood":
			if desert > 0.4: return 0.0
			return (1.0 - smoothstep(14.0, 55.0, rd)) * 0.9
		"dead_tree":
			return 0.05 + desert * 0.12 + (1.0 - forest) * 0.04
		"saguaro":
			if slope > 0.3: return 0.0
			return smoothstep(0.45, 0.9, desert) * 0.6
		"sage":
			if slope > 0.35: return 0.0
			return (1.0 - forest * 0.8) * (1.0 - smoothstep(0.6, 1.0, desert) * 0.7) * 0.85
		"desert_shrub":
			return desert * 0.85 - slope
		"rock":
			return 0.12 + slope * 1.6 + (0.3 if rd < 25.0 else 0.0)
		"rock_desert":
			return desert * (0.25 + slope * 1.6)
		"boulder":
			return (0.05 + slope * 1.4) * (1.0 - desert)
		"boulder_desert":
			return desert * (0.08 + slope * 1.6)
	return 0.0

func _add(kind: String, variant: int, xf: Transform3D) -> void:
	var cx := int(floor((xf.origin.x + Terrain.HALF) / CHUNK))
	var cz := int(floor((xf.origin.z + Terrain.HALF) / CHUNK))
	var k := "%s|%d|%d|%d" % [kind, variant, cx, cz]
	if not _buckets.has(k):
		_buckets[k] = []
	_buckets[k].append(xf)

func _flush(range_mult: float) -> void:
	for k in _buckets:
		var bits: PackedStringArray = k.split("|")
		var kind := bits[0]
		var variant := int(bits[1])
		var xfs: Array = _buckets[k]
		var rule: Array = RULES[kind]
		var near_end: float = rule[2] * range_mult
		var far_end: float = rule[3] * range_mult
		_make_mm(Flora.get_mesh(kind, variant, false), xfs, 0.0, near_end, rule[4], far_end > 0.0)
		if far_end > 0.0:
			_make_mm(Flora.get_mesh(kind, variant, true), xfs, near_end, far_end, rule[4] and quality >= 2, false)
	_buckets.clear()

func _make_mm(mesh: Mesh, xfs: Array, begin: float, end: float, shadow: bool, has_far: bool) -> void:
	var mm := MultiMesh.new()
	mm.transform_format = MultiMesh.TRANSFORM_3D
	mm.mesh = mesh
	mm.instance_count = xfs.size()
	for i in xfs.size():
		mm.set_instance_transform(i, xfs[i])
	var mmi := MultiMeshInstance3D.new()
	mmi.multimesh = mm
	mmi.visibility_range_begin = begin
	mmi.visibility_range_begin_margin = 10.0 if begin > 0.0 else 0.0
	mmi.visibility_range_end = end
	mmi.visibility_range_end_margin = 10.0
	mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_DISABLED
	mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_ON if shadow else GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
	add_child(mmi)

func _add_collider(body: StaticBody3D, kind: String, xf: Transform3D, s: float, r: float) -> void:
	var cs := CollisionShape3D.new()
	if kind.begins_with("boulder"):
		var sp := SphereShape3D.new()
		sp.radius = r * s
		cs.shape = sp
		cs.position = xf.origin + Vector3(0, r * s * 0.3, 0)
	else:
		var c := CylinderShape3D.new()
		c.radius = r * s
		c.height = 6.0
		cs.shape = c
		cs.position = xf.origin + Vector3(0, 3.0, 0)
	body.add_child(cs)
