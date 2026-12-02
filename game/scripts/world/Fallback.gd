class_name Fallback
extends RefCounted
## Poly Haven modelleri indirilmeden önce kullanılan basit yedek modeller.

static var _mats := {}

static func mat(c: Color, rough := 0.9) -> StandardMaterial3D:
	var key := c.to_html() + str(rough)
	if not _mats.has(key):
		var m := StandardMaterial3D.new()
		m.albedo_color = c
		m.roughness = rough
		_mats[key] = m
	return _mats[key]

static func _mi(mesh: Mesh, m: Material, pos := Vector3.ZERO, rot := Vector3.ZERO) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	mi.mesh = mesh
	mi.material_override = m
	mi.position = pos
	mi.rotation = rot
	return mi

## Kayalar için gürültüyle bozulmuş küre
static func rock_mesh(seed_v: int, radius := 1.0, flat := 0.7) -> ArrayMesh:
	var sm := SphereMesh.new()
	sm.radius = radius; sm.height = radius * 2.0; sm.radial_segments = 14; sm.rings = 8
	var arr := sm.get_mesh_arrays()
	var verts: PackedVector3Array = arr[Mesh.ARRAY_VERTEX]
	var n := FastNoiseLite.new()
	n.seed = seed_v; n.frequency = 1.3
	for i in verts.size():
		var v := verts[i]
		var k := 1.0 + n.get_noise_3dv(v * 1.7) * 0.35
		v *= k
		v.y *= flat
		if v.y < -0.2 * radius: v.y = -0.2 * radius
		verts[i] = v
	arr[Mesh.ARRAY_VERTEX] = verts
	arr[Mesh.ARRAY_NORMAL] = null
	var st := SurfaceTool.new()
	var am := ArrayMesh.new()
	am.add_surface_from_arrays(Mesh.PRIMITIVE_TRIANGLES, arr)
	st.create_from(am, 0)
	st.generate_normals()
	var out := st.commit()
	out.surface_set_material(0, AssetDB.material("rock", Vector3(0.35, 0.35, 0.35)))
	return out

## Grup bazlı yedek mesh parçaları (MultiMesh için) -> [[mesh, xf], ...]
static func group_parts(group: String, variant: int) -> Array:
	var parts := []
	match group:
		"pine", "sapling":
			var s := 1.0 if group == "pine" else 0.35
			var trunk := CylinderMesh.new()
			trunk.top_radius = 0.18 * s; trunk.bottom_radius = 0.35 * s; trunk.height = 6.0 * s
			trunk.material = mat(Color(0.28, 0.2, 0.14))
			parts.append([trunk, Transform3D(Basis(), Vector3(0, 3.0 * s, 0))])
			for i in 4:
				var c := CylinderMesh.new()
				c.top_radius = 0.0; c.bottom_radius = (2.6 - i * 0.5) * s; c.height = 3.4 * s
				c.radial_segments = 9
				c.material = mat(Color(0.13 + variant * 0.02, 0.22, 0.12), 1.0)
				parts.append([c, Transform3D(Basis(), Vector3(0, (4.0 + i * 2.2) * s, 0))])
		"dead_tree", "desert_tree":
			var t := CylinderMesh.new()
			t.top_radius = 0.12; t.bottom_radius = 0.3; t.height = 5.0
			t.material = mat(Color(0.35, 0.3, 0.25))
			parts.append([t, Transform3D(Basis(), Vector3(0, 2.5, 0))])
			for i in 3:
				var b := CylinderMesh.new()
				b.top_radius = 0.03; b.bottom_radius = 0.1; b.height = 2.2
				b.material = t.material
				var bas := Basis(Vector3.UP, i * 2.1 + variant).rotated(Vector3.RIGHT, 0.0) * Basis(Vector3(0, 0, 1), 0.8)
				parts.append([b, Transform3D(bas, Vector3(0, 3.0 + i * 0.6, 0) + bas.y * 1.0)])
		"boulder", "cliff":
			var r := 2.2 if group == "boulder" else 6.0
			parts.append([rock_mesh(variant * 13 + 1, r, 0.65 if group == "boulder" else 1.1), Transform3D()])
		"stones":
			parts.append([rock_mesh(variant * 7 + 3, 0.45, 0.6), Transform3D()])
		"grass_tuft", "succulent":
			var q := QuadMesh.new()
			q.size = Vector2(0.9, 0.7)
			var gm := mat(Color(0.42, 0.45, 0.22) if group == "grass_tuft" else Color(0.35, 0.45, 0.3), 1.0)
			gm.cull_mode = BaseMaterial3D.CULL_DISABLED
			q.material = gm
			for i in 3:
				parts.append([q, Transform3D(Basis(Vector3.UP, i * PI / 3.0), Vector3(0, 0.35, 0))])
		"debris", "firewood":
			var l := CylinderMesh.new()
			l.top_radius = 0.07; l.bottom_radius = 0.09; l.height = 1.4
			l.material = mat(Color(0.4, 0.32, 0.24))
			for i in 3:
				parts.append([l, Transform3D(Basis(Vector3(0, 0, 1), PI / 2).rotated(Vector3.UP, i * 0.9), Vector3(0, 0.1 + i * 0.1, 0))])
	return parts

## Tekil prop yedekleri
static func make(kind: String) -> Node3D:
	var root := Node3D.new()
	var wood := mat(Color(0.42, 0.29, 0.18))
	match kind:
		"barrel":
			var c := CylinderMesh.new(); c.top_radius = 0.32; c.bottom_radius = 0.32; c.height = 0.95
			root.add_child(_mi(c, wood, Vector3(0, 0.475, 0)))
		"crate":
			var b := BoxMesh.new(); b.size = Vector3(0.8, 0.6, 0.6)
			root.add_child(_mi(b, wood, Vector3(0, 0.3, 0)))
		"lantern":
			var b := BoxMesh.new(); b.size = Vector3(0.18, 0.3, 0.18)
			var lm := mat(Color(1.0, 0.75, 0.4)); lm.emission_enabled = true; lm.emission = Color(1, 0.6, 0.25); lm.emission_energy_multiplier = 3.0
			root.add_child(_mi(b, lm, Vector3(0, 0.15, 0)))
		"campfire":
			for i in 9:
				var a := i * TAU / 9.0
				var s := SphereMesh.new(); s.radius = 0.16; s.height = 0.24
				root.add_child(_mi(s, mat(Color(0.4, 0.4, 0.38)), Vector3(cos(a) * 0.6, 0.08, sin(a) * 0.6)))
		"chair", "stool", "bench":
			var b := BoxMesh.new(); b.size = Vector3(0.5 if kind != "bench" else 1.6, 0.06, 0.5)
			root.add_child(_mi(b, wood, Vector3(0, 0.45, 0)))
			for x in [-1, 1]:
				for z in [-1, 1]:
					var l := BoxMesh.new(); l.size = Vector3(0.05, 0.45, 0.05)
					root.add_child(_mi(l, wood, Vector3(x * (0.2 if kind != "bench" else 0.7), 0.22, z * 0.2)))
		"table":
			var t := BoxMesh.new(); t.size = Vector3(1.4, 0.06, 0.9)
			root.add_child(_mi(t, wood, Vector3(0, 0.78, 0)))
			for x in [-1, 1]:
				for z in [-1, 1]:
					var l := BoxMesh.new(); l.size = Vector3(0.07, 0.78, 0.07)
					root.add_child(_mi(l, wood, Vector3(x * 0.6, 0.39, z * 0.38)))
		"bucket", "pot":
			var c := CylinderMesh.new(); c.top_radius = 0.17; c.bottom_radius = 0.14; c.height = 0.3
			root.add_child(_mi(c, wood if kind == "bucket" else mat(Color(0.3, 0.3, 0.32), 0.4), Vector3(0, 0.15, 0)))
		"bed":
			var b := BoxMesh.new(); b.size = Vector3(1.0, 0.45, 2.0)
			root.add_child(_mi(b, wood, Vector3(0, 0.22, 0)))
		"shelf":
			var b := BoxMesh.new(); b.size = Vector3(1.2, 1.8, 0.35)
			root.add_child(_mi(b, wood, Vector3(0, 0.9, 0)))
		_:
			var b := BoxMesh.new(); b.size = Vector3(0.2, 0.15, 0.2)
			root.add_child(_mi(b, wood, Vector3(0, 0.075, 0)))
	return root
