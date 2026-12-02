class_name Rig
extends RefCounted
## Karakter ve hayvan modellerini yükleyip ölçekleyen yardımcılar.
## İnsan: Soldier.glb (Mixamo animasyonlu: Idle/Walk/Run) + kovboy şapkası.
## At/Geyik: Horse.glb (galop animasyonlu).

const HORSE := "res://assets/models/Horse.glb"
## Poly Haven veya kendi modelini koymak istersen bu yolları değiştir.

static func _aabb(n: Node3D) -> AABB:
	var box := AABB()
	var first := true
	for mi in n.find_children("*", "VisualInstance3D", true, false):
		var vi := mi as VisualInstance3D
		var b := (n.global_transform.affine_inverse() * vi.global_transform) * vi.get_aabb() if n.is_inside_tree() else _local_xf(n, vi) * vi.get_aabb()
		box = b if first else box.merge(b)
		first = false
	return box

static func _local_xf(root: Node3D, n: Node3D) -> Transform3D:
	var xf := Transform3D.IDENTITY
	var cur: Node = n
	while cur != null and cur != root:
		if cur is Node3D:
			xf = (cur as Node3D).transform * xf
		cur = cur.get_parent()
	return xf

static func fit(model: Node3D, height: float) -> void:
	var b := _aabb(model)
	if b.size.y > 0.001:
		var s := height / b.size.y
		model.scale *= s
		model.position.y -= b.position.y * s

static func tint(model: Node3D, c: Color) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var m := mi as MeshInstance3D
		for i in m.mesh.get_surface_count():
			var base := m.get_active_material(i)
			if base is BaseMaterial3D:
				var d: BaseMaterial3D = base.duplicate()
				d.albedo_color = d.albedo_color * c
				m.set_surface_override_material(i, d)

static func find_anim(n: Node) -> AnimationPlayer:
	var a := n.find_children("*", "AnimationPlayer", true, false)
	return a[0] if a.size() > 0 else null

## İnsan karakteri (MakeHuman CC0 gövde + Quaternius UAL CC0 animasyonları).
## Dönen Node3D (ön yüz -Z), AnimationPlayer "anim" meta'sında saklanır.
const HUMAN_MALE := "res://assets/characters/human_male.glb"
const HUMAN_FEMALE := "res://assets/characters/human_female.glb"
const UAL := "res://assets/characters/ual_anims.glb"
## Oyun içi isim -> UAL klibi
const ANIM := {"Idle": "Idle", "Walk": "Walk", "Run": "Jog_Fwd", "Sprint": "Sprint", "Crouch": "Crouch_Fwd"}
static var _lib_cache := {}

static func _ual_library(skel_path: String) -> AnimationLibrary:
	if _lib_cache.has(skel_path):
		return _lib_cache[skel_path]
	var lib := AnimationLibrary.new()
	var src: Node = (load(UAL) as PackedScene).instantiate()
	var ap := find_anim(src)
	if ap:
		for lib_name in ap.get_animation_library_list():
			var srclib := ap.get_animation_library(lib_name)
			for an in srclib.get_animation_list():
				var a: Animation = srclib.get_animation(an).duplicate(true)
				for ti in range(a.get_track_count() - 1, -1, -1):
					var tp := a.track_get_path(ti)
					var bone := tp.get_concatenated_subnames()
					var tt := a.track_get_type(ti)
					# kemik uzunlukları farklı olabilir: sadece pelvis konumu ve tüm dönüşler aktarılır
					if tt == Animation.TYPE_SCALE_3D or (tt == Animation.TYPE_POSITION_3D and bone != "pelvis"):
						a.remove_track(ti)
						continue
					a.track_set_path(ti, NodePath(skel_path + ":" + bone))
				a.loop_mode = Animation.LOOP_LINEAR
				lib.add_animation(an, a)
	src.free()
	_lib_cache[skel_path] = lib
	return lib

static func human(cloth: Color, hat: Color = Color(0.25, 0.17, 0.1), with_hat := true, female := false) -> Node3D:
	var root := Node3D.new()
	var ps: PackedScene = load(HUMAN_FEMALE if female else HUMAN_MALE)
	var m: Node3D = ps.instantiate()
	root.add_child(m)
	m.rotation.y = PI    # glTF karakter +Z'ye bakar, Godot ileri yönü -Z
	fit(m, 1.68 if female else 1.8)
	tint_garments(m, cloth)
	var sk_list := m.find_children("*", "Skeleton3D", true, false)
	var ap := find_anim(m)
	if ap == null:
		ap = AnimationPlayer.new()
		m.add_child(ap)
	if sk_list.size() > 0:
		var skel_path := String(ap.get_node(ap.root_node).get_path_to(sk_list[0]))
		if ap.has_animation_library("ual"):
			ap.remove_animation_library("ual")
		ap.add_animation_library("ual", _ual_library(skel_path))
		ap.play("ual/Idle")
		ap.seek(randf() * 2.0, true)
	root.set_meta("anim", ap)
	if with_hat:
		_attach_hat(m, hat)
	return root

## Sadece kıyafet malzemelerini boyar (ten rengi değişmez)
static func tint_garments(model: Node3D, c: Color) -> void:
	for mi in model.find_children("*", "MeshInstance3D", true, false):
		var mesh_inst := mi as MeshInstance3D
		var is_garment := String(mesh_inst.name).to_lower().contains("garment")
		if not is_garment: continue
		for i in mesh_inst.mesh.get_surface_count():
			var base := mesh_inst.get_active_material(i)
			var sm := ShaderMaterial.new()
			sm.shader = _garment_shader()
			var tex: Texture2D = (base as BaseMaterial3D).albedo_texture if base is BaseMaterial3D else null
			sm.set_shader_parameter("albedo_tex", tex)
			sm.set_shader_parameter("has_tex", tex != null)
			sm.set_shader_parameter("tint", Vector3(c.r, c.g, c.b))
			mesh_inst.set_surface_override_material(i, sm)

static var _gs: Shader
static func _garment_shader() -> Shader:
	if _gs == null:
		_gs = load("res://shaders/garment.gdshader")
	return _gs

static func _attach_hat(model: Node3D, col: Color) -> void:
	var sk_list := model.find_children("*", "Skeleton3D", true, false)
	if sk_list.is_empty():
		return
	var sk: Skeleton3D = sk_list[0]
	var bone := -1
	for i in sk.get_bone_count():
		if sk.get_bone_name(i).to_lower().ends_with("head"):
			bone = i
			break
	if bone < 0:
		return
	var att := BoneAttachment3D.new()
	att.bone_idx = bone
	sk.add_child(att)
	var hat := Node3D.new()
	att.add_child(hat)
	# kemik uzayı modelin ölçeğinden etkilenir -> dünya ölçeğini telafi et
	var gs := 1.0 / maxf(model.scale.x * sk.scale.x, 0.0001)
	var m := Fallback.mat(col, 0.95)
	var brim := MeshInstance3D.new()
	var b := CylinderMesh.new(); b.top_radius = 0.2; b.bottom_radius = 0.21; b.height = 0.02; b.radial_segments = 20
	brim.mesh = b; brim.material_override = m
	var crown := MeshInstance3D.new()
	var c := CylinderMesh.new(); c.top_radius = 0.085; c.bottom_radius = 0.11; c.height = 0.13; c.radial_segments = 16
	crown.mesh = c; crown.material_override = m
	crown.position.y = 0.07
	var band := MeshInstance3D.new()
	var bd := CylinderMesh.new(); bd.top_radius = 0.112; bd.bottom_radius = 0.112; bd.height = 0.025
	band.mesh = bd; band.material_override = Fallback.mat(Color(0.08, 0.06, 0.05))
	band.position.y = 0.02
	hat.add_child(brim); hat.add_child(crown); hat.add_child(band)
	hat.scale = Vector3.ONE * gs
	hat.position = Vector3(0, 0.17 * gs, 0.01 * gs)
	hat.rotation.x = -0.12

## At / geyik modeli
static func horse(col := Color(0.55, 0.38, 0.25), height := 1.75) -> Node3D:
	var root := Node3D.new()
	var ps: PackedScene = load(HORSE)
	var m: Node3D = ps.instantiate()
	root.add_child(m)
	fit(m, height)
	if col != Color(1, 1, 1):
		tint(m, col)
	var ap := find_anim(m)
	if ap:
		for a in ap.get_animation_list():
			ap.get_animation(a).loop_mode = Animation.LOOP_LINEAR
		var lst := ap.get_animation_list()
		if lst.size() > 0:
			ap.play(lst[0])
	root.set_meta("anim", ap)
	root.set_meta("model", m)
	return root

static func play(rig: Node3D, anim_name: String, speed := 1.0, blend := 0.25) -> void:
	var ap: AnimationPlayer = rig.get_meta("anim") if rig.has_meta("anim") else null
	if ap == null:
		return
	if ANIM.has(anim_name) and ap.has_animation("ual/" + ANIM[anim_name]):
		anim_name = "ual/" + ANIM[anim_name]
	if ap.has_animation(anim_name):
		if ap.current_animation != anim_name:
			ap.play(anim_name, blend)
		ap.speed_scale = speed
