class_name AimArm
extends SkeletonModifier3D
## Nişan alırken sağ kolu (ve hafifçe gövdeyi) kameranın baktığı yöne çevirir.
## Animasyondan SONRA çalışır, böylece yürürken de kol hedefte kalır.

var aim_dir := Vector3.FORWARD     # dünya uzayında hedef yönü
var amount := 0.0                  # 0..1 (yumuşak geçiş)
var _upper := -1
var _lower := -1
var _hand := -1
var _spine := -1

func _ready() -> void:
	var sk := get_skeleton()
	if sk:
		_upper = sk.find_bone("upperarm_r")
		_lower = sk.find_bone("lowerarm_r")
		_hand = sk.find_bone("hand_r")
		_spine = sk.find_bone("spine_03")

func _process_modification() -> void:
	var sk := get_skeleton()
	if sk == null or _upper < 0 or amount <= 0.001:
		return
	var dir_local := (sk.global_basis.inverse() * aim_dir).normalized()
	# gövdeyi biraz hedefe döndür
	if _spine >= 0:
		var sp := sk.get_bone_global_pose(_spine)
		var flat := Vector3(dir_local.x, 0, dir_local.z).normalized()
		var fwd := Vector3(sp.basis.z.x, 0, sp.basis.z.z).normalized()
		if flat.length() > 0.1 and fwd.length() > 0.1:
			var q := Quaternion(fwd, flat).slerp(Quaternion.IDENTITY, 1.0 - amount * 0.35)
			sp.basis = Basis(q) * sp.basis
			sk.set_bone_global_pose(_spine, sp)
	# üst kol: kemik ekseni (+Y) hedefe baksın
	var up := sk.get_bone_global_pose(_upper)
	var cur_y := up.basis.y.normalized()
	var q2 := Quaternion(cur_y, dir_local).slerp(Quaternion.IDENTITY, 1.0 - amount)
	up.basis = Basis(q2) * up.basis
	sk.set_bone_global_pose(_upper, up)
	# alt kol ve el düz
	for b in [_lower, _hand]:
		if b >= 0:
			var rest := sk.get_bone_rest(b)
			var cur := sk.get_bone_pose(b)
			sk.set_bone_pose_rotation(b, cur.basis.get_rotation_quaternion().slerp(rest.basis.get_rotation_quaternion(), amount))
