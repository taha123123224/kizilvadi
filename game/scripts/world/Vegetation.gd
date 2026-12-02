class_name Vegetation
extends Node3D
## Poly Haven ağaç / kaya / bitki modellerini biyoma göre haritaya dağıtır.
## 128 m'lik parçalara bölünmüş MultiMesh'ler + uzaklık kırpma; ağaç ve kayalara çarpışma ekler.

const CHUNK := 128.0
var terrain: Terrain
var quality := 2
var _buckets := {}   # "id|part|cx|cz" -> Array[Transform3D]
var _parts_cache := {}
var firewood_spots: Array[Vector3] = []

# grup -> [adet, menzil(m), çarpışma yarıçapı çarpanı, ölçek min, ölçek max]
const RULES := {
	"pine":        [1300, 420.0, 0.06, 0.8, 1.25],
	"sapling":     [900, 140.0, 0.0, 0.7, 1.3],
	"dead_tree":   [260, 360.0, 0.05, 0.8, 1.2],
	"desert_tree": [120, 380.0, 0.05, 0.8, 1.2],
	"boulder":     [520, 420.0, 0.42, 0.6, 1.8],
	"cliff":       [70, 600.0, 0.4, 0.8, 1.6],
	"stones":      [1400, 90.0, 0.0, 0.6, 1.4],
	"grass_tuft":  [2600, 70.0, 0.0, 0.7, 1.3],
	"succulent":   [900, 80.0, 0.0, 0.8, 1.4],
	"debris":      [700, 90.0, 0.0, 0.8, 1.2],
}

func build(t: Terrain, q: int) -> void:
	terrain = t
	quality = q
	name = "Vegetation"
	var mult: float = [0.35, 0.6, 1.0, 1.4][clampi(q, 0, 3)]
	var rng := RandomNumberGenerator.new()
	rng.seed = 18810
	var colliders := StaticBody3D.new()
	colliders.name = "VegColliders"
	add_child(colliders)
	for group in RULES:
		var rule: Array = RULES[group]
		var ids := AssetDB.available(group)
		var use_fb := ids.is_empty()
		var variants := ids.size() if not use_fb else 3
		var want := int(rule[0] * mult)
		var placed := 0
		var tries := 0
		while placed < want and tries < want * 12:
			tries += 1
			var x := rng.randf_range(-Terrain.HALF + 20, Terrain.HALF - 20)
			var z := rng.randf_range(-Terrain.HALF + 20, Terrain.HALF - 20)
			var p := _accept(group, x, z, rng)
			if p < 0.0 or rng.randf() > p:
				continue
			var y := terrain.height_at(x, z)
			var nrm := terrain.normal_at(x, z)
			var v := rng.randi() % variants
			var s := rng.randf_range(rule[3], rule[4])
			var basis := Basis(Vector3.UP, rng.randf() * TAU)
			if group in ["boulder", "stones", "cliff", "debris"]:
				# eğime yasla
				basis = Basis(Quaternion(Vector3.UP, nrm)) * basis
			basis = basis.scaled(Vector3(s, s, s))
			var sink := 0.25 if group in ["boulder", "cliff"] else 0.05
			var xf := Transform3D(basis, Vector3(x, y - sink * s, z))
			var key_id: String = ids[v] if not use_fb else "fb:%s:%d" % [group, v]
			_add(key_id, group, v, xf)
			if group == "debris" or (group == "dead_tree" and rng.randf() < 0.4):
				firewood_spots.append(Vector3(x, y, z))
			if rule[2] > 0.0:
				_add_collider(colliders, group, key_id, xf, s)
			placed += 1
	_flush(RULES)

## 0..1 olasılık, -1 = yasak
func _accept(group: String, x: float, z: float, rng: RandomNumberGenerator) -> float:
	var b := terrain.biome_at(x, z)
	if b.r > 0.05: return -1.0
	var rd := terrain.river_distance(x, z)
	if rd < 11.0: return -1.0
	var p2 := Vector2(x, z)
	if p2.distance_to(Terrain.TOWN) < 105.0 or p2.distance_to(Terrain.CAMP) < 30.0 or p2.distance_to(Terrain.BANDIT) < 28.0 or p2.distance_to(Terrain.RANCH) < 40.0:
		return -1.0 if group not in ["stones", "grass_tuft", "succulent"] else 0.15
	var slope := 1.0 - terrain.normal_at(x, z).y
	var h := terrain.height_at(x, z)
	match group:
		"pine":
			if slope > 0.35 or b.b > 0.3: return -1.0
			return b.a * 0.95 + 0.03 * (1.0 - b.b) + smoothstep(25.0, 80.0, h) * 0.3 * (1.0 - b.b)
		"sapling":
			if b.b > 0.3: return -1.0
			return b.a * 0.7 + 0.05
		"dead_tree":
			return 0.08 + b.b * 0.3 + (0.15 if rd < 40.0 else 0.0)
		"desert_tree":
			return b.b * 0.5 - slope
		"boulder":
			return 0.12 + slope * 1.4 + b.b * 0.25
		"cliff":
			return (slope - 0.3) * 2.0
		"stones":
			return 0.3 + slope + b.b * 0.3 + (0.4 if rd < 25.0 else 0.0)
		"grass_tuft":
			return (1.0 - b.b) * (1.0 - b.a * 0.5) * 0.8 - slope
		"succulent":
			return b.b * 0.9 - slope
		"debris":
			return b.a * 0.6 + 0.08
	return 0.0

func _add(key_id: String, group: String, variant: int, xf: Transform3D) -> void:
	var cx := int(floor((xf.origin.x + Terrain.HALF) / CHUNK))
	var cz := int(floor((xf.origin.z + Terrain.HALF) / CHUNK))
	var k := "%s|%s|%d|%d|%d" % [key_id, group, variant, cx, cz]
	if not _buckets.has(k):
		_buckets[k] = []
	_buckets[k].append(xf)

func _parts(key_id: String, group: String, variant: int) -> Array:
	if _parts_cache.has(key_id):
		return _parts_cache[key_id]
	var parts: Array
	if key_id.begins_with("fb:"):
		parts = Fallback.group_parts(group, variant)
	else:
		parts = AssetDB.mesh_parts(key_id)
	_parts_cache[key_id] = parts
	return parts

func _flush(rules: Dictionary) -> void:
	for k in _buckets:
		var bits: PackedStringArray = k.split("|")
		var key_id := bits[0]; var group := bits[1]; var variant := int(bits[2])
		var xfs: Array = _buckets[k]
		var parts := _parts(key_id, group, variant)
		var range_end: float = rules[group][1]
		for part in parts:
			var mm := MultiMesh.new()
			mm.transform_format = MultiMesh.TRANSFORM_3D
			mm.mesh = part[0]
			mm.instance_count = xfs.size()
			for i in xfs.size():
				mm.set_instance_transform(i, xfs[i] * part[1])
			var mmi := MultiMeshInstance3D.new()
			mmi.multimesh = mm
			mmi.visibility_range_end = range_end
			mmi.visibility_range_end_margin = 20.0
			mmi.visibility_range_fade_mode = GeometryInstance3D.VISIBILITY_RANGE_FADE_SELF
			if group in ["stones", "grass_tuft", "succulent", "debris", "sapling"]:
				mmi.cast_shadow = GeometryInstance3D.SHADOW_CASTING_SETTING_OFF
			add_child(mmi)
	_buckets.clear()

func _add_collider(body: StaticBody3D, group: String, key_id: String, xf: Transform3D, s: float) -> void:
	var cs := CollisionShape3D.new()
	if group in ["pine", "dead_tree", "desert_tree"]:
		var c := CylinderShape3D.new()
		c.radius = 0.35 * s
		c.height = 6.0
		cs.shape = c
		cs.position = xf.origin + Vector3(0, 3.0, 0)
	else:
		var r := 1.5 * s
		if not key_id.begins_with("fb:"):
			var bb := AssetDB.model_bounds(key_id)
			r = clampf(maxf(bb.size.x, bb.size.z) * 0.42, 0.3, 4.0 if group == "boulder" else 9.0) * s
		else:
			r = (2.2 if group == "boulder" else 6.0) * 0.9 * s
		var sp := SphereShape3D.new()
		sp.radius = maxf(r, 0.3)
		cs.shape = sp
		cs.position = xf.origin + Vector3(0, r * 0.35, 0)
	body.add_child(cs)
