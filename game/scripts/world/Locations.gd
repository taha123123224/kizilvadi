class_name Locations
extends Node3D
## Kamp, Dust Hollow kasabası, haydut kampı ve terk edilmiş çiftliği kurar.

var terrain: Terrain
var world: Node
var camp_fire: Campfire
var bandit_fire: Campfire
var spots := {}          # isim -> Vector3 (NPC / görev noktaları)
var house_doors: Array = []
var night_lights: Array[Light3D] = []
var _body: StaticBody3D

func build(t: Terrain, w: Node) -> void:
	terrain = t
	world = w
	name = "Locations"
	_body = StaticBody3D.new()
	_body.name = "BuildingColliders"
	add_child(_body)
	_build_camp()
	_build_town()
	_build_bandit_camp()
	_build_ranch()

func g(x: float, z: float, off := 0.0) -> Vector3:
	return Vector3(x, terrain.height_at(x, z) + off, z)

# ------------------------------------------------------------------ yardımcılar
func _box(parent: Node3D, size: Vector3, pos: Vector3, mat: Material, collide := true, rot_y := 0.0) -> MeshInstance3D:
	var mi := MeshInstance3D.new()
	var b := BoxMesh.new(); b.size = size
	mi.mesh = b
	mi.material_override = mat
	mi.position = pos
	mi.rotation.y = rot_y
	parent.add_child(mi)
	if collide:
		var cs := CollisionShape3D.new()
		var bs := BoxShape3D.new(); bs.size = size
		cs.shape = bs
		_body.add_child(cs)
		cs.global_transform = mi.global_transform
	return mi

func _place(id: String, pos: Vector3, rot_y := 0.0, s := 1.0, parent: Node3D = self) -> Node3D:
	var n := AssetDB.prop(id)
	parent.add_child(n)
	n.global_position = pos
	n.rotation.y = rot_y
	n.scale = Vector3.ONE * s
	return n

func _label(parent: Node3D, text: String, pos: Vector3, size := 96, col := Color(0.95, 0.88, 0.7)) -> Label3D:
	var l := Label3D.new()
	l.text = text
	l.font_size = size
	l.pixel_size = 0.004
	l.modulate = col
	l.outline_size = 10
	l.outline_modulate = Color(0.12, 0.07, 0.04)
	l.position = pos
	l.shaded = true
	parent.add_child(l)
	return l

func _lamp(parent: Node3D, pos: Vector3, rng := 9.0) -> void:
	_place("wooden_lantern_01" if AssetDB.has_model("wooden_lantern_01") else "Lantern_01", pos, 0.0, 1.0, parent)
	var l := OmniLight3D.new()
	l.light_color = Color(1.0, 0.68, 0.36)
	l.light_energy = 1.6
	l.omni_range = rng
	l.shadow_enabled = false
	parent.add_child(l)
	l.global_position = pos + Vector3(0, 0.35, 0)
	night_lights.append(l)

## Western bina: ahşap duvarlar, sahte ön cephe, veranda, tabela
func building(center: Vector3, facing: float, w: float, d: float, h: float, sign_text: String, porch := true) -> Node3D:
	var root := Node3D.new()
	add_child(root)
	root.global_position = center
	root.rotation.y = facing
	var siding := AssetDB.material("siding", Vector3(0.32, 0.32, 0.32))
	var dark := AssetDB.material("planks_dark", Vector3(0.4, 0.4, 0.4))
	var roof := AssetDB.material("roof", Vector3(0.3, 0.3, 0.3))
	var floor_m := AssetDB.material("floor", Vector3(0.35, 0.35, 0.35))
	var th := 0.22
	# temel
	_box(root, Vector3(w + 0.3, 0.6, d + 0.3), Vector3(0, -0.1, 0), dark)
	# duvarlar
	_box(root, Vector3(w, h, th), Vector3(0, h / 2.0, d / 2.0), siding)
	_box(root, Vector3(w, h, th), Vector3(0, h / 2.0, -d / 2.0), siding)
	_box(root, Vector3(th, h, d), Vector3(w / 2.0, h / 2.0, 0), siding)
	_box(root, Vector3(th, h, d), Vector3(-w / 2.0, h / 2.0, 0), siding)
	# çatı (iki eğimli)
	var slope := atan2(1.6, w / 2.0)
	var rl := sqrt(pow(w / 2.0, 2) + 1.6 * 1.6) + 0.4
	var r1 := _box(root, Vector3(rl, 0.14, d + 0.6), Vector3(-w / 4.0, h + 0.8, 0), roof, false)
	r1.rotation.z = slope
	var r2 := _box(root, Vector3(rl, 0.14, d + 0.6), Vector3(w / 4.0, h + 0.8, 0), roof, false)
	r2.rotation.z = -slope
	# sahte ön cephe
	if sign_text != "":
		_box(root, Vector3(w + 0.4, 2.8, th + 0.05), Vector3(0, h + 1.3, d / 2.0 + 0.02), siding, false)
		_box(root, Vector3(w * 0.8, 0.9, 0.08), Vector3(0, h + 1.2, d / 2.0 + 0.2), dark, false)
		_label(root, sign_text, Vector3(0, h + 1.2, d / 2.0 + 0.26), 110)
	# kapı ve pencereler (koyu paneller)
	var glass := AssetDB.color_material(Color(0.08, 0.09, 0.1), 0.1)
	var door := _box(root, Vector3(1.5, 2.4, 0.1), Vector3(0, 1.2, d / 2.0 + 0.13), dark, false)
	for sx in [-1, 1]:
		if w > 7.0:
			_box(root, Vector3(1.4, 1.5, 0.08), Vector3(sx * w * 0.3, 1.7, d / 2.0 + 0.13), glass, false)
			_box(root, Vector3(1.6, 0.12, 0.14), Vector3(sx * w * 0.3, 0.9, d / 2.0 + 0.15), dark, false)
	# veranda
	if porch:
		var pd := 2.8
		_box(root, Vector3(w, 0.18, pd), Vector3(0, 0.25, d / 2.0 + pd / 2.0), floor_m)
		_box(root, Vector3(w + 0.2, 0.12, pd + 0.3), Vector3(0, h - 0.4, d / 2.0 + pd / 2.0), roof, false)
		for px in [-w / 2.0 + 0.15, -w / 6.0, w / 6.0, w / 2.0 - 0.15]:
			_box(root, Vector3(0.16, h - 0.5, 0.16), Vector3(px, (h - 0.5) / 2.0, d / 2.0 + pd - 0.1), dark)
	root.set_meta("door", door)
	return root

func door_pos(b: Node3D, out := 2.4) -> Vector3:
	var door: Node3D = b.get_meta("door")
	return door.global_position + b.global_basis.z * out

# ------------------------------------------------------------------ KAMP
func _build_camp() -> void:
	var c := g(Terrain.CAMP.x, Terrain.CAMP.y)
	spots["camp"] = c
	camp_fire = Campfire.new()
	add_child(camp_fire)
	camp_fire.global_position = c
	camp_fire.build(false)
	world.campfires.append(camp_fire)
	# çadırlar
	_tent(c + Vector3(-12, 0, -7), 0.6, Color(0.78, 0.72, 0.6))
	spots["camp_tent"] = g(c.x - 9.5, c.z - 4.5)
	_tent(c + Vector3(9, 0, -10), -0.5, Color(0.7, 0.66, 0.55))
	_tent(c + Vector3(-4, 0, 13), 3.0, Color(0.62, 0.58, 0.5))
	_wagon(c + Vector3(10, 0, 5), 2.2)
	for p in [[Vector3(3, 0, 3), "wooden_crate_02"], [Vector3(3.8, 0, 3.4), "wooden_barrels_01"], [Vector3(-4, 0, 2.5), "wooden_stool_01"],
			[Vector3(2.5, 0, -2.8), "wooden_stool_02"], [Vector3(-8.5, 0, 0), "wooden_bucket_01"], [Vector3(9, 0, -1), "wooden_axe"],
			[Vector3(-3.5, 0, -3.5), "pot_enamel_01"]]:
		var pp: Vector3 = c + p[0]
		_place(p[1], g(pp.x, pp.z), randf() * TAU)
	_lamp(self, g(c.x + 6.0, c.z - 3.5, 1.1))
	# oturma kütükleri
	var logm := Fallback.mat(Color(0.32, 0.23, 0.15))
	for a in [0.3, 2.4, 4.3]:
		var lp := c + Vector3(cos(a) * 2.6, 0, sin(a) * 2.6)
		var l := MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.22; cm.bottom_radius = 0.24; cm.height = 1.6
		l.mesh = cm; l.material_override = logm
		add_child(l)
		l.global_position = g(lp.x, lp.z, 0.2)
		l.rotation = Vector3(0, -a, PI / 2)
	spots["ezra"] = g(c.x + 2.2, c.z + 1.6)
	spots["lottie"] = g(c.x - 4.5, c.z - 1.0)
	spots["horse_camp"] = g(c.x + 14, c.z - 2)
	spots["player_start"] = g(c.x - 6.0, c.z - 2.0)
	# başlangıç için kuru dal yığınları (görev 2)
	for i in 5:
		var a := i * 1.3 + 0.5
		var r := 13.0 + i * 2.5
		var p := g(c.x + cos(a) * r, c.z + sin(a) * r)
		world.spawn_firewood(p)

func _tent(pos: Vector3, rot: float, col: Color) -> void:
	var p := g(pos.x, pos.z)
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	root.rotation.y = rot
	var st := SurfaceTool.new()
	st.begin(Mesh.PRIMITIVE_TRIANGLES)
	var w := 1.4; var h := 1.7; var l := 2.6
	var pts := [Vector3(-w, 0, -l / 2), Vector3(0, h, -l / 2), Vector3(w, 0, -l / 2), Vector3(-w, 0, l / 2), Vector3(0, h, l / 2), Vector3(w, 0, l / 2)]
	for tri in [[0, 1, 4], [0, 4, 3], [1, 2, 5], [1, 5, 4], [0, 2, 1]]:
		for k in tri: st.add_vertex(pts[k])
	st.generate_normals()
	var mi := MeshInstance3D.new()
	mi.mesh = st.commit()
	var m: StandardMaterial3D = AssetDB.material("canvas", Vector3(0.6, 0.6, 0.6)).duplicate()
	m.albedo_color = col * 0.85
	m.cull_mode = BaseMaterial3D.CULL_DISABLED
	mi.material_override = m
	root.add_child(mi)
	var cs := CollisionShape3D.new()
	var bs := BoxShape3D.new(); bs.size = Vector3(w * 1.6, h * 0.8, l)
	cs.shape = bs
	_body.add_child(cs)
	cs.global_transform = Transform3D(root.global_basis, p + Vector3(0, h * 0.4, 0))

func _wagon(pos: Vector3, rot: float) -> void:
	var p := g(pos.x, pos.z)
	var root := Node3D.new()
	add_child(root)
	root.global_position = p
	root.rotation.y = rot
	var wood := AssetDB.material("planks", Vector3(0.5, 0.5, 0.5))
	_box(root, Vector3(1.7, 0.5, 3.6), Vector3(0, 1.05, 0), wood)
	var wheel_m := Fallback.mat(Color(0.25, 0.18, 0.12))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			var wh := MeshInstance3D.new()
			var cm := CylinderMesh.new(); cm.top_radius = 0.6; cm.bottom_radius = 0.6; cm.height = 0.1; cm.radial_segments = 16
			wh.mesh = cm; wh.material_override = wheel_m
			wh.position = Vector3(sx * 0.95, 0.6, sz * 1.2)
			wh.rotation.z = PI / 2
			root.add_child(wh)
	# branda
	var cover := MeshInstance3D.new()
	var cyl := CylinderMesh.new(); cyl.top_radius = 1.0; cyl.bottom_radius = 1.0; cyl.height = 3.2; cyl.radial_segments = 16
	cover.mesh = cyl
	var cm2 := AssetDB.color_material(Color(0.86, 0.82, 0.72), 0.95)
	cm2.cull_mode = BaseMaterial3D.CULL_DISABLED
	cover.material_override = cm2
	cover.rotation.x = PI / 2
	cover.position = Vector3(0, 1.4, 0)
	cover.scale = Vector3(0.85, 1, 0.9)
	root.add_child(cover)

# ------------------------------------------------------------------ KASABA: Dust Hollow
func _build_town() -> void:
	var c := g(Terrain.TOWN.x, Terrain.TOWN.y)
	spots["town"] = c
	var north := [["GENEL MAĞAZA", 13.0, 6.0], ["SALON", 15.0, 7.0], ["OTEL", 12.0, 8.0], ["BANKA", 10.0, 6.0]]
	var south := [["ŞERİF", 10.0, 5.5], ["DOKTOR", 9.0, 5.5], ["SİLAHÇI", 12.0, 5.0], ["BERBER", 8.0, 5.0]]
	var bx := -54.0
	var built := {}
	for b in north:
		var w: float = b[1]
		var pos := g(c.x + bx + w / 2.0, c.z - 14.0)
		built[b[0]] = building(Vector3(pos.x, c.y, pos.z), 0.0, w, 12.0, b[2], b[0])
		bx += w + 6.0 + randf() * 3.0
	bx = -50.0
	for b in south:
		var w: float = b[1]
		var pos := g(c.x + bx + w / 2.0, c.z + 14.0)
		built[b[0]] = building(Vector3(pos.x, c.y, pos.z), PI, w, 11.0, b[2], b[0])
		bx += w + 8.0 + randf() * 4.0
	# kilise
	var church := building(Vector3(c.x + 70, c.y, c.z - 6), -PI / 2, 9.0, 15.0, 7.5, "")
	_box(church, Vector3(2.2, 4.0, 2.2), Vector3(0, 9.0, 6.0), AssetDB.material("siding", Vector3(0.3, 0.3, 0.3)), false)
	_box(church, Vector3(0.15, 1.6, 0.15), Vector3(0, 11.8, 6.0), Fallback.mat(Color(0.2, 0.15, 0.1)), false)
	_box(church, Vector3(0.9, 0.15, 0.15), Vector3(0, 12.1, 6.0), Fallback.mat(Color(0.2, 0.15, 0.1)), false)
	spots["store_door"] = door_pos(built["GENEL MAĞAZA"])
	spots["saloon_door"] = door_pos(built["SALON"])
	spots["sheriff_door"] = door_pos(built["ŞERİF"])
	spots["doctor_door"] = door_pos(built["DOKTOR"])
	spots["sheriff"] = door_pos(built["ŞERİF"], 3.6)
	spots["hotel_door"] = door_pos(built["OTEL"])
	spots["gunsmith_door"] = door_pos(built["SİLAHÇI"])
	spots["board"] = door_pos(built["ŞERİF"], 2.6) + built["ŞERİF"].global_basis.x * 3.6
	house_doors = [door_pos(built["BANKA"]), door_pos(built["BERBER"]), door_pos(built["OTEL"]), door_pos(built["GENEL MAĞAZA"]), door_pos(built["DOKTOR"]), door_pos(built["SİLAHÇI"])]
	# ödül panosu
	var bp: Vector3 = spots["board"]
	var board := Node3D.new(); add_child(board); board.global_position = bp
	var bm := AssetDB.material("planks_dark", Vector3(0.5, 0.5, 0.5))
	_box(board, Vector3(0.12, 2.2, 0.12), Vector3(-0.8, 1.1, 0), bm)
	_box(board, Vector3(0.12, 2.2, 0.12), Vector3(0.8, 1.1, 0), bm)
	_box(board, Vector3(1.9, 1.0, 0.06), Vector3(0, 1.6, 0), bm, false)
	for k in 3:
		_box(board, Vector3(0.42, 0.55, 0.01), Vector3(-0.55 + k * 0.55, 1.6, 0.04), Fallback.mat(Color(0.86, 0.8, 0.62)), false)
	_label(board, "ARANIYOR", Vector3(0, 2.35, 0.05), 64, Color(0.95, 0.85, 0.6))
	board.rotation.y = built["ŞERİF"].rotation.y
	# ahır (kasabanın batı girişi)
	var st := g(c.x - 72, c.z - 16)
	spots["stable"] = st
	var stable := Node3D.new(); add_child(stable); stable.global_position = st
	var sm := AssetDB.material("planks", Vector3(0.5, 0.5, 0.5))
	for k in 6:
		_box(stable, Vector3(0.14, 1.3, 0.14), Vector3(-5 + k * 2.0, 0.65, -3.0), sm)
		_box(stable, Vector3(0.14, 1.3, 0.14), Vector3(-5 + k * 2.0, 0.65, 3.0), sm)
	_box(stable, Vector3(10.2, 0.12, 0.12), Vector3(0, 1.2, -3.0), sm, false)
	_box(stable, Vector3(10.2, 0.12, 0.12), Vector3(0, 1.2, 3.0), sm, false)
	_box(stable, Vector3(6.0, 3.2, 4.0), Vector3(-3, 1.6, -6.0), AssetDB.material("siding", Vector3(0.4, 0.4, 0.4)))
	_label(stable, "AHIR", Vector3(-3, 3.6, -3.9), 90)
	_place("wooden_bucket_01", st + Vector3(2, 0.3, 1))
	# su kulesi
	var tower_p := g(c.x - 66, c.z + 30)
	var tower := Node3D.new(); add_child(tower); tower.global_position = tower_p
	var tw := AssetDB.material("planks_dark", Vector3(0.4, 0.4, 0.4))
	for sx in [-1, 1]:
		for sz in [-1, 1]:
			_box(tower, Vector3(0.3, 7.0, 0.3), Vector3(sx * 1.6, 3.5, sz * 1.6), tw)
	var tank := MeshInstance3D.new()
	var tc := CylinderMesh.new(); tc.top_radius = 2.3; tc.bottom_radius = 2.4; tc.height = 3.2
	tank.mesh = tc; tank.material_override = AssetDB.material("planks", Vector3(0.5, 0.5, 0.5))
	tank.position = Vector3(0, 8.6, 0)
	tower.add_child(tank)
	# kuyu (su kaynağı)
	var well := g(c.x + 2, c.z + 2)
	_well(well)
	# bağlama direkleri, variller, sandıklar, sandalyeler
	var rng := RandomNumberGenerator.new(); rng.seed = 42
	var props := ["wooden_barrels_01", "wooden_crate_02", "WoodenChair_01", "Rockingchair_01", "wooden_bucket_02", "painted_wooden_bench", "old_military_crate"]
	for i in 26:
		var side := -1.0 if i % 2 == 0 else 1.0
		var px := c.x + rng.randf_range(-60, 60)
		var pz := c.z + side * rng.randf_range(8.6, 10.2)
		_place(props[rng.randi() % props.size()], g(px, pz, 0.32), rng.randf() * TAU)
	for i in 6:
		var px := c.x - 45 + i * 18.0
		for side in [-1.0, 1.0]:
			_hitch(g(px, c.z + side * 6.0))
	# sokak fenerleri
	for i in 5:
		_lamp(self, g(c.x - 48 + i * 24.0, c.z - 8.4, 2.6), 11.0)
	# salon içi masa/sandalye (verandada)
	var sal: Node3D = built["SALON"]
	_place("round_wooden_table_01", sal.global_position + Vector3(4, 0.35, 7.4))
	_place("WoodenChair_01", sal.global_position + Vector3(5, 0.35, 7.6), 1.2)
	spots["stranger"] = sal.global_position + Vector3(-3, 0.4, 7.8)
	spots["card_table"] = sal.global_position + Vector3(4, 0.35, 7.4)

func _hitch(p: Vector3) -> void:
	var root := Node3D.new(); add_child(root); root.global_position = p
	var m := AssetDB.material("planks_dark", Vector3(0.6, 0.6, 0.6))
	_box(root, Vector3(0.14, 1.1, 0.14), Vector3(-1.2, 0.55, 0), m)
	_box(root, Vector3(0.14, 1.1, 0.14), Vector3(1.2, 0.55, 0), m)
	_box(root, Vector3(2.6, 0.12, 0.12), Vector3(0, 1.05, 0), m, false)

func _well(p: Vector3) -> void:
	var root := Node3D.new(); add_child(root); root.global_position = p
	var stone := AssetDB.material("rock", Vector3(0.6, 0.6, 0.6))
	var ring := MeshInstance3D.new()
	var cm := CylinderMesh.new(); cm.top_radius = 1.0; cm.bottom_radius = 1.05; cm.height = 0.9
	ring.mesh = cm; ring.material_override = stone; ring.position.y = 0.45
	root.add_child(ring)
	var cs := CollisionShape3D.new(); var cyl := CylinderShape3D.new(); cyl.radius = 1.05; cyl.height = 0.9
	cs.shape = cyl; _body.add_child(cs); cs.global_position = p + Vector3(0, 0.45, 0)
	var m := AssetDB.material("planks_dark", Vector3(0.6, 0.6, 0.6))
	_box(root, Vector3(0.12, 2.0, 0.12), Vector3(-0.95, 1.0, 0), m, false)
	_box(root, Vector3(0.12, 2.0, 0.12), Vector3(0.95, 1.0, 0), m, false)
	_box(root, Vector3(2.4, 0.1, 1.4), Vector3(0, 2.1, 0), AssetDB.material("roof", Vector3(0.5, 0.5, 0.5)), false).rotation.z = 0.0
	_place("wooden_bucket_01", p + Vector3(0.6, 0.9, 0.0))
	world.add_water_source(p + Vector3(0, 0.6, 0))

# ------------------------------------------------------------------ HAYDUT KAMPI
func _build_bandit_camp() -> void:
	var c := g(Terrain.BANDIT.x, Terrain.BANDIT.y)
	spots["bandit"] = c
	bandit_fire = Campfire.new()
	add_child(bandit_fire)
	bandit_fire.global_position = c
	bandit_fire.build(true)
	world.campfires.append(bandit_fire)
	_tent(c + Vector3(-6, 0, 3), 1.2, Color(0.45, 0.38, 0.3))
	_tent(c + Vector3(5, 0, 5), -1.0, Color(0.5, 0.42, 0.32))
	for p in [[Vector3(4, 0, -4), "wooden_crate_02"], [Vector3(5, 0, -4.5), "old_military_crate"], [Vector3(-5, 0, -3), "wooden_barrels_01"],
			[Vector3(-1, 0, 4), "wine_bottles_01"], [Vector3(2, 0, 2.5), "wooden_stool_01"]]:
		var pp: Vector3 = c + p[0]
		_place(p[1], g(pp.x, pp.z), randf() * TAU)
	spots["bandit_chest"] = g(c.x + 7, c.z - 1)
	_place("treasure_chest", spots["bandit_chest"], 1.0)
	_lamp(self, g(c.x - 3, c.z - 5, 1.0))
	var pts := []
	for i in 6:
		var a := i * TAU / 6.0 + 0.3
		pts.append(g(c.x + cos(a) * (6 + i % 2 * 5), c.z + sin(a) * (6 + i % 2 * 5)))
	spots["bandit_points"] = pts

# ------------------------------------------------------------------ TERK EDİLMİŞ ÇİFTLİK
func _build_ranch() -> void:
	var c := g(Terrain.RANCH.x, Terrain.RANCH.y)
	spots["ranch"] = c
	var house := building(Vector3(c.x, c.y, c.z - 8), 0.3, 10.0, 9.0, 4.2, "", true)
	var barn := building(Vector3(c.x + 16, c.y, c.z + 6), -1.2, 12.0, 16.0, 6.5, "", false)
	_well(g(c.x - 8, c.z + 6))
	_place("old_bed_frame", g(c.x - 3, c.z + 2, 0.0), 0.6)
	_place("wooden_crate_02", g(c.x + 5, c.z + 1))
	spots["ranch_loot"] = g(c.x + 5, c.z + 1)
	# çit
	var fm := AssetDB.material("planks_dark", Vector3(0.6, 0.6, 0.6))
	for i in 14:
		var a := i * TAU / 14.0
		var p := g(c.x + cos(a) * 26.0, c.z + sin(a) * 26.0)
		var post := Node3D.new(); add_child(post); post.global_position = p
		_box(post, Vector3(0.16, 1.3, 0.16), Vector3(0, 0.65, 0), fm, false)
		var nxt := g(c.x + cos(a + TAU / 14.0) * 26.0, c.z + sin(a + TAU / 14.0) * 26.0)
		var mid := (p + nxt) / 2.0
		var rail := _box(self, Vector3(p.distance_to(nxt), 0.1, 0.08), mid + Vector3(0, 1.0, 0), fm, false)
		rail.look_at_from_position(mid + Vector3(0, 1.0, 0), nxt + Vector3(0, 1.0, 0), Vector3.UP)
		rail.rotate_object_local(Vector3.UP, PI / 2)

func set_night(night: bool) -> void:
	for l in night_lights:
		l.visible = night
