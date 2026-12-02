class_name Player
extends CharacterBody3D
## Üçüncü şahıs oyuncu: yürüme/koşma/zıplama, omuz üstü kamera, nişan + revolver,
## at sürme, etkileşim, basamak çıkma, ayak sesleri.

const WALK := 2.1
const JOG := 4.4
const SPRINT := 7.2
const GRAVITY := 19.0
const JUMP := 6.2

var rig: Node3D
var cam_yaw: Node3D
var spring: SpringArm3D
var cam: Camera3D
var muzzle_light: OmniLight3D
var yaw := 0.0
var pitch := -0.15
var aiming := false

var mounted: Node = null    # Horse
var horse: Node = null
var _step_t := 0.0
var _shoot_cd := 0.0
var _reload_t := 0.0
var _current_interact: Interact = null
var _dead := false
var _cam_shake := 0.0
var crouching := false
var aim_mod: AimArm
var revolver: Node3D
var _interact_t := 0.0
var fishing: Fishing
var focusing := false
var _melee_cd := 0.0
var _dodge_t := 0.0
var _dodge_dir := Vector3.ZERO
var _jammed := false
var _last_shot_in_town := 0.0
var weapon_model: Node3D

func _ready() -> void:
	add_to_group("player")
	floor_max_angle = deg_to_rad(50)
	floor_snap_length = 0.5
	var cs := CollisionShape3D.new()
	cs.name = "CollisionShape3D"
	var cap := CapsuleShape3D.new(); cap.radius = 0.35; cap.height = 1.8
	cs.shape = cap
	cs.position.y = 0.9
	add_child(cs)
	rig = Rig.human(Color(0.56, 0.4, 0.27), Color(0.22, 0.15, 0.09))
	add_child(rig)
	_setup_weapon()
	cam_yaw = Node3D.new()
	cam_yaw.position = Vector3(0, 1.62, 0)
	add_child(cam_yaw)
	spring = SpringArm3D.new()
	spring.spring_length = 3.4
	spring.margin = 0.25
	spring.add_excluded_object(get_rid())
	spring.position = Vector3(0.55, 0, 0)
	cam_yaw.add_child(spring)
	cam = Camera3D.new()
	cam.fov = float(Game.settings.fov)
	cam.far = 1600.0
	cam.near = 0.08
	var attrs := CameraAttributesPractical.new()
	attrs.dof_blur_far_enabled = true
	attrs.dof_blur_far_distance = 380.0
	attrs.dof_blur_far_transition = 200.0
	attrs.dof_blur_amount = 0.04
	cam.attributes = attrs
	spring.add_child(cam)
	muzzle_light = OmniLight3D.new()
	muzzle_light.light_color = Color(1.0, 0.75, 0.4)
	muzzle_light.omni_range = 7.0
	muzzle_light.light_energy = 0.0
	muzzle_light.position = Vector3(0.3, 1.4, -0.6)
	add_child(muzzle_light)
	fishing = Fishing.new()
	add_child(fishing)
	Game.player = self

func _unhandled_input(e: InputEvent) -> void:
	if not Game.playing or Game.ui_open:
		return
	if e is InputEventMouseMotion and Input.mouse_mode == Input.MOUSE_MODE_CAPTURED:
		var s := float(Game.settings.fare_hassasiyeti) * 0.01 * (0.55 if aiming else 1.0)
		if aiming and Weapons.DEFS.get(Game.weapon, {}).get("durbun", false): s *= 0.45
		yaw -= e.relative.x * s
		pitch = clampf(pitch - e.relative.y * s, -1.2, 0.75)
	elif e.is_action_pressed("interact"):
		if mounted:
			dismount()
		elif _current_interact:
			_current_interact.activate()
	elif e.is_action_pressed("horse_call"):
		if horse:
			Audio.play("whistle", -4.0)
			horse.call_to(self)
	elif e.is_action_pressed("horse_care"):
		if horse and not mounted and horse.global_position.distance_to(global_position) < 4.0:
			Game.world.hud.panels.horse_menu()
	elif e.is_action_pressed("crouch") and not mounted:
		crouching = not crouching
	elif e.is_action_pressed("reload"):
		_start_reload()
	elif e.is_action_pressed("focus"):
		_toggle_focus()
	elif e.is_action_pressed("melee") and not mounted:
		_melee()
	elif e.is_action_pressed("mask"):
		_toggle_mask()
	elif e.is_action_pressed("surrender"):
		Law.surrender()
	elif e.is_action_pressed("holster"):
		equip("yumruk")
	elif e.is_action_pressed("weapon_wheel"):
		Game.world.hud.panels.weapon_wheel()
	elif e.is_action_pressed("weapon_next") and not aiming:
		_cycle(1)
	elif e.is_action_pressed("weapon_prev") and not aiming:
		_cycle(-1)
	elif e.is_action_pressed("slot1"): _quick_use(["pismis_et", "pismis_balik", "guvec", "kuru_et", "konserve", "bogurtlen", "cig_et"])
	elif e.is_action_pressed("slot2"): _quick_use(["matara_dolu"])
	elif e.is_action_pressed("slot3"): _quick_use(["bandaj", "bitki_iksiri", "tonik"])
	elif e.is_action_pressed("slot4"): _quick_use(["kahve", "odak_iksiri"])

func _quick_use(ids: Array) -> void:
	for id in ids:
		if Game.has_item(id):
			Game.use_item(id)
			return
	Game.notify.emit("Bu kısayolda kullanılacak eşya yok", "warn")

func _physics_process(delta: float) -> void:
	cam_yaw.rotation.y = yaw
	spring.rotation.x = pitch
	if not Game.playing:
		return
	if _dead:
		return
	var input := Vector2.ZERO
	if not Game.ui_open:
		input = Input.get_vector("move_left", "move_right", "move_forward", "move_back")
	aiming = Input.is_action_pressed("aim") and not Game.ui_open and _reload_t <= 0.0 and Game.weapon not in ["yumruk", "bicak"]
	_update_camera(delta)
	_update_focus(delta)
	_melee_cd -= delta
	if mounted:
		mounted.drive(input, yaw, Input.is_action_pressed("sprint"), delta)
		global_position = mounted.saddle_position()
		rig.rotation.y = lerp_angle(rig.rotation.y, mounted.rotation.y - rotation.y, 1.0)
		Rig.play(rig, "Idle")
		_handle_shooting(delta)
		_update_interact()
		_survival(delta, false)
		if Game.health <= 0.0: _die()
		return
	var dir := Vector3(input.x, 0, input.y).rotated(Vector3.UP, yaw)
	var sprinting := Input.is_action_pressed("sprint") and Game.stamina > 3.0 and input.length() > 0.1 and not aiming
	if sprinting: crouching = false
	var speed := JOG
	if Input.is_action_pressed("walk") or aiming: speed = WALK
	if crouching: speed = 1.7
	if sprinting: speed = SPRINT
	var in_water: bool = Game.world.terrain.is_in_water(global_position)
	if in_water: speed *= 0.55
	if Game.warmth < 18.0: speed *= 0.85
	if Game.overloaded():
		speed *= 0.75
		if sprinting: speed = JOG * 0.75
	if Game.rest < 12.0: speed *= 0.9
	var hv := Vector3(velocity.x, 0, velocity.z)
	hv = hv.move_toward(dir * speed, (32.0 if is_on_floor() else 6.0) * delta)
	velocity.x = hv.x; velocity.z = hv.z
	if _dodge_t > 0.0:
		_dodge_t -= delta
		hv = _dodge_dir * 8.5
		velocity.x = hv.x; velocity.z = hv.z
	if is_on_floor():
		if Input.is_action_just_pressed("jump") and not Game.ui_open and aiming and Game.stamina > 15.0 and input.length() > 0.1:
			# kaçınma: nişan alırken yana atıl
			_dodge_t = 0.28
			_dodge_dir = dir.normalized()
			Game.stamina -= 15.0
			Audio.play("step", -6.0, 0.8)
		elif Input.is_action_just_pressed("jump") and not Game.ui_open and Game.stamina > 8.0:
			velocity.y = JUMP
			Game.stamina -= 8.0
	else:
		velocity.y -= GRAVITY * delta
	var pre := global_position
	move_and_slide()
	_step_up(pre, hv, delta)
	# dayanıklılık
	if sprinting:
		Game.stamina = maxf(0.0, Game.stamina - 9.0 * delta)
	else:
		Game.stamina = minf(100.0, Game.stamina + (14.0 if hv.length() < 0.5 else 7.0) * delta * (0.5 if Game.rest < 20.0 else 1.0))
	# model yönü ve animasyon
	var flat := hv.length()
	if aiming:
		rig.rotation.y = lerp_angle(rig.rotation.y, yaw, 14.0 * delta)
	elif flat > 0.3:
		rig.rotation.y = lerp_angle(rig.rotation.y, atan2(-hv.x, -hv.z), 10.0 * delta)
	if crouching:
		Rig.play(rig, "Crouch", maxf(flat / 1.7, 0.0) if flat > 0.2 else 0.0)
	elif flat < 0.25:
		Rig.play(rig, "Idle")
	elif flat < 3.0:
		Rig.play(rig, "Walk", flat / 1.8)
	elif flat < 5.8:
		Rig.play(rig, "Run", flat / 4.4)
	else:
		Rig.play(rig, "Sprint", flat / 7.0)
	_update_aim(delta)
	# ayak sesleri
	if is_on_floor() and flat > 0.5:
		_step_t -= delta * flat
		if _step_t <= 0.0:
			_step_t = 1.45
			Audio.play("step", -14.0 + flat * 0.8, 1.0 if not in_water else 0.7)
	_handle_shooting(delta)
	_update_interact()
	_survival(delta, sprinting)
	if Game.health <= 0.0:
		_die()
	if global_position.y < -60.0:
		global_position = Game.world.locations.spots["player_start"] + Vector3(0, 2, 0)

## Basit basamak çıkma: duvara takılınca 0.45 m yukarı dene
func _step_up(pre: Vector3, hv: Vector3, _delta: float) -> void:
	if not is_on_wall() or hv.length() < 0.5:
		return
	var moved := (global_position - pre)
	if Vector2(moved.x, moved.z).length() > hv.length() * 0.004:
		return
	var up := Vector3(0, 0.45, 0)
	if test_move(global_transform, up):
		return
	var fwd := hv.normalized() * 0.3
	var t2 := global_transform.translated(up)
	if not test_move(t2, fwd):
		global_position += up + fwd
		apply_floor_snap()

func _update_camera(delta: float) -> void:
	var target_len := 3.4
	var target_fov := float(Game.settings.fov)
	var target_x := 0.55
	if crouching:
		cam_yaw.position.y = lerpf(cam_yaw.position.y, 1.15, 6.0 * delta)
	if mounted:
		target_len = 5.2; target_x = 0.0
		cam_yaw.position.y = lerpf(cam_yaw.position.y, 2.4, 4.0 * delta)
	elif not crouching:
		cam_yaw.position.y = lerpf(cam_yaw.position.y, 1.62, 6.0 * delta)
	if aiming:
		target_len = 1.5; target_fov *= 0.62; target_x = 0.62
	spring.spring_length = lerpf(spring.spring_length, target_len, 10.0 * delta)
	spring.position.x = lerpf(spring.position.x, target_x, 10.0 * delta)
	cam.fov = lerpf(cam.fov, target_fov, 10.0 * delta)
	if _cam_shake > 0.0:
		_cam_shake = maxf(0.0, _cam_shake - delta * 3.0)
		cam.h_offset = randf_range(-1, 1) * _cam_shake * 0.05
		cam.v_offset = randf_range(-1, 1) * _cam_shake * 0.05
	else:
		cam.h_offset = 0.0; cam.v_offset = 0.0

# ------------------------------------------------------------------ Silahlar
func _def() -> Dictionary:
	return Weapons.DEFS.get(Game.weapon, Weapons.DEFS.yumruk)

func equip(id: String) -> void:
	if not Game.has_weapon(id): return
	if fishing.busy(): fishing.cancel()
	Game.weapon = id
	_reload_t = 0.0
	_jammed = false
	_build_weapon_model()
	Game.inventory_changed.emit()
	Audio.play("reload", -14.0, 1.4)

func _cycle(dir: int) -> void:
	var owned: Array = []
	for id in Weapons.ORDER:
		if Game.has_weapon(id): owned.append(id)
	var i := owned.find(Game.weapon)
	equip(owned[(i + dir + owned.size()) % owned.size()])
	Game.notify.emit(Weapons.ad(Game.weapon), "info")

func clip_now() -> int:
	return int(Game.clip.get(Game.weapon, 0))

## Post kalitesi için: 0 kötü, 1 normal, 2 kusursuz
func weapon_quality() -> int:
	return int(_def().get("kalite", 1))

func _handle_shooting(delta: float) -> void:
	_shoot_cd -= delta
	muzzle_light.light_energy = move_toward(muzzle_light.light_energy, 0.0, delta * 40.0)
	var d := _def()
	if _reload_t > 0.0:
		_reload_t -= delta
		if _reload_t <= 0.0:
			_jammed = false
			var size := int(d.get("sarjor", 0))
			var need := size - clip_now()
			var ammo: String = d.get("mermi", "")
			var n := mini(need, Game.count(ammo))
			Game.remove_item(ammo, n)
			Game.clip[Game.weapon] = clip_now() + n
			Game.inventory_changed.emit()
		return
	if d.tur == "olta":
		if aiming and Input.is_action_just_pressed("shoot") and not Game.ui_open and not fishing.busy() and not mounted:
			fishing.cast()
		return
	if d.tur != "atesli":
		return
	if aiming and Input.is_action_just_pressed("shoot") and _shoot_cd <= 0.0 and not Game.ui_open:
		if _jammed:
			Audio.play("click", -6.0, 0.7)
			Game.notify.emit("Silah tutukluk yaptı! (R ile düzelt)", "warn")
			return
		if clip_now() <= 0:
			Audio.play("click", -6.0)
			_start_reload()
			return
		_fire(d)

func _start_reload() -> void:
	var d := _def()
	if d.tur != "atesli" or _reload_t > 0.0: return
	if clip_now() >= int(d.sarjor) and not _jammed: return
	if not Game.has_item(d.mermi) and not _jammed:
		Game.notify.emit("%s kalmadı" % Game.ITEMS[d.mermi].ad, "warn")
		return
	_reload_t = float(d.dolum) * (0.6 if _jammed and clip_now() > 0 else 1.0)
	Audio.play("reload", -4.0)

func _fire(d: Dictionary) -> void:
	Game.clip[Game.weapon] = clip_now() - 1
	_shoot_cd = float(d.cd)
	# yıpranma: yağmurda daha hızlı; bakımsız silah tutukluk yapar
	var wear := 0.5 * (1.6 if Game.world.weather.is_raining() else 1.0)
	Game.weapon_cond[Game.weapon] = maxf(0.0, Game.cond(Game.weapon) - wear)
	var c := Game.cond(Game.weapon)
	if c < 45.0 and randf() < (45.0 - c) / 140.0:
		_jammed = true
	Game.inventory_changed.emit()
	var silent: bool = d.get("sessiz", false)
	if silent:
		Audio.play("click", -2.0, 0.5)
	else:
		Audio.play("gunshot", -2.0, float(d.get("ses", 1.0)))
		muzzle_light.light_energy = 6.0
	_cam_shake = 1.0 if not silent else 0.2
	# tepme
	var kick := float(d.tepme) * (0.5 if crouching else 1.0) * (0.6 if focusing else 1.0)
	pitch = minf(pitch + kick, 0.75)
	yaw += randf_range(-kick, kick) * 0.35
	var space := get_world_3d().direct_space_state
	var from := cam.global_position
	var spread := float(d.sapma)
	if velocity.length() > 2.0: spread += 0.012
	if mounted: spread += 0.01
	if focusing: spread *= 0.15
	if c < 30.0: spread += 0.01
	var pellets := int(d.get("saçma", 1))
	var hit_any := false
	var hit_by := {}
	for i in pellets:
		var dir := -cam.global_basis.z
		dir = (dir + cam.global_basis.x * randf_range(-spread, spread) + cam.global_basis.y * randf_range(-spread, spread)).normalized()
		var q := PhysicsRayQueryParameters3D.create(from, from + dir * float(d.menzil))
		q.exclude = [get_rid()]
		if mounted:
			q.exclude.append(mounted.get_rid())
		var hit := space.intersect_ray(q)
		if hit:
			if i < 3: Game.world.spawn_impact(hit.position, hit.normal)
			var col: Object = hit.collider
			if col and col.has_method("take_damage"):
				hit_by[col] = int(hit_by.get(col, 0)) + int(d.hasar)
	for col in hit_by:
		if is_instance_valid(col):
			col.take_damage(hit_by[col], self)
			hit_any = true
	if hit_any:
		Game.world.hud.hit_marker()
	if not silent:
		Game.world.alert_animals(global_position, 90.0)
		if horse: horse.spook(global_position)
		Game.world.alert_bandits(global_position, 70.0)
		Game.world.alert_civilians(global_position, 50.0)
		for g in get_tree().get_nodes_in_group("gunman"):
			if g.global_position.distance_to(global_position) < 60.0 and g.faction != "law": g.alert()

# ------------------------------------------------------------------ Yakın dövüş / gizli infaz
func _melee() -> void:
	if _melee_cd > 0.0 or Game.stamina < 6.0: return
	var d: Dictionary = Weapons.DEFS["bicak" if Game.weapon == "bicak" or Game.has_weapon("bicak") and Game.weapon != "yumruk" else "yumruk"]
	_melee_cd = float(d.cd)
	Game.stamina -= 6.0
	if aim_mod:
		var tw := create_tween()
		tw.tween_property(aim_mod, "amount", 1.0, 0.08)
		tw.tween_property(aim_mod, "amount", 0.0, 0.22)
	var fwd := -rig.global_basis.z
	var best: Node3D = null
	var bd := float(d.menzil) + 0.4
	for grp in ["npc", "civilian", "wanderer", "gunman", "bandit", "animal"]:
		for n in get_tree().get_nodes_in_group(grp):
			var n3 := n as Node3D
			if n3 == null or not n3.visible: continue
			var to := n3.global_position - global_position
			to.y = 0
			var dist := to.length()
			if dist < bd and to.normalized().dot(fwd) > 0.3:
				bd = dist; best = n3
	Audio.play("step", -2.0, 0.6)
	if best == null: return
	var t := Vector3(best.global_position.x - global_position.x, 0, best.global_position.z - global_position.z)
	rig.rotation.y = atan2(-t.x, -t.z) - rotation.y
	if best is Bandit and best.unaware and best.state == Bandit.IDLE and crouching and Game.weapon == "bicak":
		best.stealth_kill()
		Game.notify.emit("Sessiz infaz", "info")
		return
	if best.has_method("take_damage"):
		best.take_damage(int(d.hasar), self)
		Game.world.hud.hit_marker()
		_cam_shake = 0.4

# ------------------------------------------------------------------ Odak (yavaş zaman)
func _toggle_focus() -> void:
	if focusing:
		_end_focus()
	elif Game.focus > 10.0 and Game.weapon in ["revolver", "karabina", "tufek", "av_tufegi", "yay"]:
		focusing = true
		Engine.time_scale = 0.35
		Audio.play("whistle", -14.0, 0.5)
	elif Game.focus <= 10.0:
		Game.notify.emit("Odak tükendi — dinlen ya da Ginseng Toniği iç", "warn")

func _end_focus() -> void:
	focusing = false
	Engine.time_scale = 1.0

func _update_focus(delta: float) -> void:
	if not focusing: return
	var real := delta / maxf(Engine.time_scale, 0.01)
	Game.focus = maxf(0.0, Game.focus - real * 13.0)
	if Game.focus <= 0.0 or Game.ui_open:
		_end_focus()

# ------------------------------------------------------------------ Kılık
func _toggle_mask() -> void:
	if not Game.has_item("bandana"):
		Game.notify.emit("Bandanan yok (genel mağaza)", "warn")
		return
	Game.masked = not Game.masked
	Game.notify.emit("Bandana takıldı — kimliğin gizli" if Game.masked else "Bandana çıkarıldı", "info")
	if _mask_mesh: _mask_mesh.visible = Game.masked

var _mask_mesh: MeshInstance3D

func _survival(delta: float, sprinting: bool) -> void:
	var b: Color = Game.world.terrain.biome_at(global_position.x, global_position.z)
	Game.tick_survival(delta, {
		"running": sprinting, "near_fire": Game.world.near_lit_fire(global_position),
		"sheltered": Game.world.in_town(global_position), "raining": Game.world.weather.is_raining(),
		"night": Game.world.is_night(), "mounted": mounted != null, "desert": b.b > 0.5, "focusing": focusing})

func take_damage(amount: float, _from = null) -> void:
	if _dead: return
	Game.health = maxf(0.0, Game.health - amount)
	Game.stats_changed.emit()
	Game.world.hud.damage_flash()
	_cam_shake = 0.6

func _die() -> void:
	_dead = true
	_end_focus()
	if fishing.busy(): fishing.cancel()
	Law.on_player_death()
	Game.world.hud.death_screen()

func respawn(pos: Vector3) -> void:
	_dead = false
	if mounted: dismount()
	global_position = pos
	velocity = Vector3.ZERO
	Game.health = 55.0
	Game.hunger = maxf(Game.hunger, 40.0)
	Game.thirst = maxf(Game.thirst, 40.0)
	Game.warmth = maxf(Game.warmth, 60.0)
	Game.add_money(-int(Game.money * 0.25))
	Game.stats_changed.emit()

## Cezasız ışınlama (hapis, yükleme)
func respawn_at(pos: Vector3) -> void:
	_dead = false
	if mounted: dismount()
	global_position = pos
	velocity = Vector3.ZERO

# ------------------------------------------------------------------ At
func mount(h: Node) -> void:
	mounted = h
	h.ridden = true
	$CollisionShape3D.disabled = true
	velocity = Vector3.ZERO
	Game.notify.emit("Ata bindin  (Shift: dörtnala, E: in)", "info")
	Story.on_event("mounted", {})

func dismount() -> void:
	if mounted == null: return
	var h = mounted
	mounted = null
	h.ridden = false
	$CollisionShape3D.disabled = false
	var side: Vector3 = h.global_basis.x * 1.4
	global_position = h.global_position + side + Vector3(0, 0.3, 0)

# ------------------------------------------------------------------ Etkileşim
func _update_interact() -> void:
	_interact_t -= get_physics_process_delta_time()
	if _interact_t > 0.0:
		return
	_interact_t = 0.12
	var best: Interact = null
	var bd := 1e9
	for n in get_tree().get_nodes_in_group("interactable"):
		var it := n as Interact
		if it == null or not it.enabled or not it.is_visible_in_tree(): continue
		var d := it.global_position.distance_to(global_position + Vector3(0, 0.8, 0))
		if d < it.radius and d < bd:
			bd = d; best = it
	_current_interact = best
	_show_prompt(best)

func _show_prompt(best: Interact) -> void:
	var txt := ""
	if mounted:
		txt = "E: Attan in"
	elif best:
		txt = "E: " + best.get_prompt()
	elif Game.world.near_water(global_position):
		txt = "E: Su iç / Matarayı doldur"
	Game.world.hud.set_prompt(txt)

func _input(e: InputEvent) -> void:
	if e.is_action_pressed("interact") and Game.playing and not Game.ui_open and not mounted and _current_interact == null and Game.world.near_water(global_position):
		Game.world.drink_water()

# ------------------------------------------------------------------ Revolver ve nişan pozu
func _setup_weapon() -> void:
	var sk_list := rig.find_children("*", "Skeleton3D", true, false)
	if sk_list.is_empty(): return
	var sk: Skeleton3D = sk_list[0]
	aim_mod = AimArm.new()
	sk.add_child(aim_mod)
	var hb := sk.find_bone("hand_r")
	if hb < 0: return
	var att := BoneAttachment3D.new()
	att.bone_idx = hb
	sk.add_child(att)
	_hand = att
	_build_weapon_model()
	# bandana (yüz örtüsü)
	var hb2 := sk.find_bone("head")
	if hb2 >= 0:
		var att2 := BoneAttachment3D.new()
		att2.bone_idx = hb2
		sk.add_child(att2)
		_mask_mesh = MeshInstance3D.new()
		var cm := CylinderMesh.new(); cm.top_radius = 0.095; cm.bottom_radius = 0.11; cm.height = 0.09
		_mask_mesh.mesh = cm
		_mask_mesh.material_override = Fallback.mat(Color(0.55, 0.08, 0.06), 0.9)
		var model2: Node3D = rig.get_child(0)
		var inv2 := 1.0 / maxf(model2.scale.x, 0.0001)
		_mask_mesh.scale = Vector3.ONE * inv2
		_mask_mesh.position = Vector3(0, 0.03, 0.025) * inv2
		_mask_mesh.visible = Game.masked
		att2.add_child(_mask_mesh)

var _hand: BoneAttachment3D

func _build_weapon_model() -> void:
	if _hand == null: return
	if weapon_model and is_instance_valid(weapon_model): weapon_model.queue_free()
	weapon_model = _make_weapon(Game.weapon)
	revolver = weapon_model
	_hand.add_child(weapon_model)
	var model: Node3D = rig.get_child(0)
	var inv := 1.0 / maxf(model.scale.x, 0.0001)
	weapon_model.scale = Vector3.ONE * inv
	weapon_model.position = Vector3(0.0, 0.09, 0.03) * inv
	weapon_model.rotation = Vector3(-PI / 2.0, 0, 0)
	weapon_model.visible = false

func _make_weapon(id: String) -> Node3D:
	if id != "revolver": return _make_long(id)
	var g := Node3D.new()
	var steel := Fallback.mat(Color(0.22, 0.22, 0.24), 0.35)
	steel.metallic = 0.85
	var wood := Fallback.mat(Color(0.35, 0.2, 0.1), 0.6)
	var parts := [
		[Vector3(0.026, 0.026, 0.2), Vector3(0, 0.03, -0.12), steel],   # namlu
		[Vector3(0.045, 0.05, 0.05), Vector3(0, 0.025, -0.01), steel],  # tambur
		[Vector3(0.03, 0.05, 0.08), Vector3(0, 0.03, 0.03), steel],     # gövde
		[Vector3(0.032, 0.1, 0.045), Vector3(0, -0.035, 0.07), wood],   # kabza
	]
	for p in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new(); b.size = p[0]
		mi.mesh = b; mi.material_override = p[2]; mi.position = p[1]
		g.add_child(mi)
	return g

func _make_long(id: String) -> Node3D:
	var g := Node3D.new()
	var steel := Fallback.mat(Color(0.2, 0.2, 0.22), 0.35); steel.metallic = 0.85
	var wood := Fallback.mat(Color(0.38, 0.22, 0.11), 0.55)
	var parts := []
	match id:
		"karabina", "tufek":
			var L := 0.75 if id == "karabina" else 0.95
			parts = [[Vector3(0.024, 0.024, L), Vector3(0, 0.04, -L * 0.5), steel], [Vector3(0.04, 0.06, 0.16), Vector3(0, 0.03, 0.02), steel],
				[Vector3(0.04, 0.09, 0.36), Vector3(0, -0.0, 0.25), wood], [Vector3(0.035, 0.035, L * 0.6), Vector3(0, 0.01, -L * 0.3), wood]]
			if id == "tufek": parts.append([Vector3(0.035, 0.035, 0.28), Vector3(0, 0.1, -0.05), steel])
		"av_tufegi":
			parts = [[Vector3(0.05, 0.026, 0.7), Vector3(0, 0.04, -0.35), steel], [Vector3(0.045, 0.06, 0.12), Vector3(0, 0.03, 0.03), steel],
				[Vector3(0.045, 0.1, 0.36), Vector3(0, -0.01, 0.25), wood]]
		"yay":
			for k in 7:
				var a := (k - 3) * 0.2
				parts.append([Vector3(0.025, 0.2, 0.03), Vector3(0, sin(a) * 0.6, -0.12 + cos(a) * 0.12 - 0.12), wood])
		"olta":
			parts = [[Vector3(0.014, 0.014, 1.5), Vector3(0, 0.05, -0.7), wood], [Vector3(0.05, 0.05, 0.05), Vector3(0, 0.0, 0.05), steel]]
		_:
			parts = [[Vector3(0.02, 0.03, 0.22), Vector3(0, 0.02, -0.12), steel], [Vector3(0.03, 0.04, 0.1), Vector3(0, 0, 0.03), wood]]
	for p in parts:
		var mi := MeshInstance3D.new()
		var b := BoxMesh.new(); b.size = p[0]
		mi.mesh = b; mi.material_override = p[2]; mi.position = p[1]
		g.add_child(mi)
	return g

func _update_aim(delta: float) -> void:
	if aim_mod == null: return
	var target := 1.0 if (aiming and not mounted) else 0.0
	aim_mod.amount = move_toward(aim_mod.amount, target, delta * 6.0)
	aim_mod.aim_dir = -cam.global_basis.z
	if weapon_model:
		weapon_model.visible = (aim_mod.amount > 0.05 or _shoot_cd > 0.0 or Game.weapon in ["olta", "bicak"]) and Game.weapon != "yumruk"
