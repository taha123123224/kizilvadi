class_name Fishing
extends Node3D
## Balıkçılık: olta kuşanılıyken suya nişan al (sağ tık), sol tıkla at.
## Vuruş gelince sol tık ile tak; sonra sol tıkı basılı tutarak sar — gerilim kırmızıya
## çıkarsa bırak, yoksa misina kopar. Tür, saat, hava, yem ve yere göre değişir.

enum { IDLE, WAIT, BITE, REEL }
const FISH := [
	{"id": "alabalik", "min": 0.3, "max": 1.8, "guc": 0.75, "w": 50.0},
	{"id": "levrek", "min": 0.6, "max": 3.4, "guc": 1.05, "w": 32.0},
	{"id": "yayin", "min": 1.6, "max": 7.5, "guc": 1.45, "w": 14.0},
]
const LEGEND := {"id": "efsane_balik", "min": 8.5, "max": 12.5, "guc": 2.1}
## Efsanevi balığın yaşadığı göl/nehir kıvrımı (çiftliğin güneyi)
const LEGEND_Z := -300.0

static func legend_spot() -> Vector2:
	return Vector2(Terrain.river_x(LEGEND_Z), LEGEND_Z)

var state := IDLE
var bobber: MeshInstance3D
var fish: Dictionary = {}
var weight := 0.0
var progress := 0.0
var tension := 0.0
var _t := 0.0
var _surge_t := 0.0
var _surging := false
var _bait := ""

func _ready() -> void:
	bobber = MeshInstance3D.new()
	var s := SphereMesh.new(); s.radius = 0.06; s.height = 0.12
	bobber.mesh = s
	var m := StandardMaterial3D.new(); m.albedo_color = Color(0.85, 0.15, 0.1); m.emission_enabled = true; m.emission = Color(0.4, 0.05, 0.02)
	bobber.material_override = m
	bobber.top_level = true
	bobber.visible = false
	add_child(bobber)

func busy() -> bool:
	return state != IDLE

func cast() -> void:
	var p: Player = Game.player
	var w: Node = Game.world
	var fwd := -p.cam.global_basis.z
	fwd.y = 0
	fwd = fwd.normalized()
	var target := Vector3.ZERO
	var found := false
	for dist in [14.0, 11.0, 8.0, 17.0, 6.0]:
		var c: Vector3 = p.global_position + fwd * dist
		if w.terrain.river_distance(c.x, c.z) < 6.0:
			target = Vector3(c.x, w.terrain.water_level(c.z) + 0.02, c.z)
			found = true
			break
	if not found:
		Game.notify.emit("Oltayı atmak için suya dönük dur (nehir kenarı)", "warn")
		return
	_bait = "yapay_yem" if Game.has_item("yapay_yem") else ("solucan" if Game.has_item("solucan") else "")
	bobber.global_position = target
	bobber.visible = true
	state = WAIT
	var h: float = w.get_time()
	var mod := 1.0
	if (h > 5.0 and h < 8.5) or (h > 17.5 and h < 20.5): mod *= 0.65
	if w.weather.is_raining(): mod *= 0.8
	if _bait == "": mod *= 2.2
	elif _bait == "yapay_yem": mod *= 0.85
	_t = randf_range(4.0, 13.0) * mod
	Audio.play("click", -10.0, 0.6)
	Game.world.hud.panels.fish_hint("Bekle... vuruş gelince SOL TIK")

func cancel() -> void:
	state = IDLE
	bobber.visible = false
	Game.world.hud.panels.fish_ui(false)
	Game.world.hud.panels.fish_hint("")

func _pick_fish() -> void:
	var w: Node = Game.world
	var pp: Vector3 = Game.player.global_position
	var legend_ok: bool = _bait == "yapay_yem" and not Game.flags.get("efsane_balik", false) \
		and Vector2(pp.x, pp.z).distance_to(legend_spot()) < 90.0 \
		and (w.weather.is_raining() or w.get_time() < 8.0 or w.get_time() > 19.0)
	if legend_ok and randf() < 0.4:
		fish = LEGEND
	else:
		var night: bool = w.is_night()
		var total := 0.0
		var ws := []
		for f in FISH:
			var wt: float = f.w
			if f.id == "yayin" and night: wt *= 2.5
			if _bait == "yapay_yem" and f.id != "alabalik": wt *= 1.8
			ws.append(wt); total += wt
		var r := randf() * total
		fish = FISH[0]
		for i in FISH.size():
			r -= ws[i]
			if r <= 0.0:
				fish = FISH[i]; break
	weight = randf_range(fish.min, fish.max)
	if _bait == "yapay_yem": weight = lerpf(weight, fish.max, 0.25)

func _process(delta: float) -> void:
	if state == IDLE: return
	var p: Player = Game.player
	var panels = Game.world.hud.panels
	if p == null or Game.weapon != "olta" or not Input.is_action_pressed("aim") or p.mounted:
		if state != IDLE:
			Game.notify.emit("Oltayı topladın", "info")
		cancel()
		return
	match state:
		WAIT:
			bobber.global_position.y += sin(Time.get_ticks_msec() * 0.004) * 0.0008
			_t -= delta
			if _t <= 0.0:
				_pick_fish()
				state = BITE
				_t = 1.3
				bobber.global_position.y -= 0.08
				Audio.play("drink", -4.0, 1.4)
				panels.fish_hint("VURDU! Hemen SOL TIK")
		BITE:
			_t -= delta
			bobber.global_position.y = bobber.global_position.y + sin(Time.get_ticks_msec() * 0.05) * 0.01
			if Input.is_action_just_pressed("shoot"):
				state = REEL
				progress = 22.0
				tension = 25.0
				_surge_t = randf_range(0.8, 2.0)
				panels.fish_ui(true)
				panels.fish_hint("SOL TIK basılı tut: sar  •  Gerilim kırmızıya çıkınca bırak")
			elif _t <= 0.0:
				Game.notify.emit("Balık yemi alıp kaçtı", "warn")
				_consume_bait()
				state = WAIT
				_t = randf_range(5.0, 12.0)
				panels.fish_hint("Bekle... vuruş gelince SOL TIK")
		REEL:
			var g: float = fish.guc * (1.0 + weight / 12.0)
			_surge_t -= delta
			if _surge_t <= 0.0:
				_surging = not _surging
				_surge_t = randf_range(0.5, 1.0) if _surging else randf_range(0.9, 2.2)
			var reeling := Input.is_action_pressed("shoot")
			if reeling:
				progress += delta * 19.0 / g
				tension += delta * (26.0 * g) * (2.3 if _surging else 1.0)
			else:
				progress -= delta * (7.0 if _surging else 3.0) * g
				tension -= delta * 42.0
			tension = clampf(tension, 0.0, 120.0)
			var toward: Vector3 = p.global_position + Vector3(0, 0.0, 0)
			bobber.global_position = bobber.global_position.lerp(Vector3(toward.x, bobber.global_position.y, toward.z), delta * 0.04 * (1.0 if reeling else 0.0))
			panels.fish_progress(progress, tension, _surging)
			if tension >= 100.0:
				Game.notify.emit("Misina koptu! (%s kaçtı)" % Game.ITEMS[fish.id].ad, "warn")
				Audio.play("click", -2.0, 0.5)
				_consume_bait()
				cancel()
			elif progress <= 0.0:
				Game.notify.emit("Balık kurtuldu", "warn")
				_consume_bait()
				cancel()
			elif progress >= 100.0:
				_caught()

func _consume_bait() -> void:
	if _bait == "solucan": Game.remove_item("solucan")

func _caught() -> void:
	_consume_bait()
	Game.add_item(fish.id, 1, true)
	Game.stat_add("balik")
	if weight > Game.stat("en_buyuk_balik"): Game.stats["en_buyuk_balik"] = weight
	if fish.id == "efsane_balik":
		Game.flags["efsane_balik"] = true
		Game.unlock("efsane_balik")
		Game.world.hud.banner("EFSANEVİ BALIK", "Kızıl Turna — %.2f kg" % weight)
	else:
		Game.world.hud.banner("", "%s — %.2f kg" % [Game.ITEMS[fish.id].ad, weight])
	Audio.play("pickup", 0.0, 1.1)
	cancel()
