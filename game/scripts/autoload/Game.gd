extends Node
## Oyunun global durumu: istatistikler, envanter, para, onur, görevler, kayıt.

signal stats_changed
signal inventory_changed
signal money_changed
signal honor_changed
signal notify(text: String, kind: String)
signal quest_changed
signal game_started

const SAVE_PATH := "user://kizilvadi_save.json"
const SETTINGS_PATH := "user://kizilvadi_settings.json"

# ---------------------------------------------------------------- Eşyalar
const ITEMS := {
	"bandaj":      {"ad": "Bandaj", "acik": "Kanamayı durdurur. +35 sağlık.", "fiyat": 4, "kullan": {"saglik": 35}},
	"tonik":       {"ad": "Doktor Toniği", "acik": "Sağlığı ve enerjiyi tamamen doldurur.", "fiyat": 12, "kullan": {"saglik": 100, "enerji": 100}},
	"konserve":    {"ad": "Konserve Fasulye", "acik": "+40 tokluk.", "fiyat": 3, "kullan": {"tokluk": 40}},
	"kuru_et":     {"ad": "Kurutulmuş Et", "acik": "+25 tokluk, +10 enerji.", "fiyat": 3, "kullan": {"tokluk": 25, "enerji": 10}},
	"cig_et":      {"ad": "Çiğ Geyik Eti", "acik": "Kamp ateşinde pişirilmeli. Çiğ yenirse mide bozar.", "fiyat": 2, "kullan": {"tokluk": 10, "saglik": -10}},
	"pismis_et":   {"ad": "Pişmiş Geyik Eti", "acik": "+55 tokluk, +20 enerji, +10 sağlık.", "fiyat": 5, "kullan": {"tokluk": 55, "enerji": 20, "saglik": 10}},
	"kahve":       {"ad": "Kahve", "acik": "+35 enerji, biraz ısıtır.", "fiyat": 2, "kullan": {"enerji": 35, "isi": 15}},
	"matara_dolu": {"ad": "Dolu Matara", "acik": "+45 susuzluk giderir. Nehirden doldurulur.", "fiyat": 0, "kullan": {"su": 45}, "donusur": "matara_bos"},
	"matara_bos":  {"ad": "Boş Matara", "acik": "Nehir veya kuyuda doldur (E).", "fiyat": 0},
	"kibrit":      {"ad": "Kibrit", "acik": "Kamp ateşi yakmak için.", "fiyat": 1},
	"odun":        {"ad": "Kuru Odun", "acik": "Kamp ateşi için yakacak.", "fiyat": 1},
	"mermi":       {"ad": "Revolver Mermisi", "acik": ".44 kalibre.", "fiyat": 1},
	"deri":        {"ad": "Geyik Postu", "acik": "Genel mağazada iyi para eder.", "fiyat": 9},
	"battaniye":   {"ad": "Yün Battaniye", "acik": "Gece soğuğuna karşı ısı kaybını yavaşlatır.", "fiyat": 15},
	"mektup":      {"ad": "Yırtık Mektup", "acik": "Silas Crane'in adamlarından birinin cebinden çıktı.", "fiyat": 0},
}

# ---------------------------------------------------------------- Durum
var playing := false
var in_menu := true
var ui_open := false        # envanter / diyalog / dükkân açıkken oyuncu durur

var health := 40.0
var hunger := 70.0         # tokluk 0-100
var thirst := 60.0         # su 0-100
var stamina := 100.0
var warmth := 70.0         # ısı 0-100
var money := 6
var honor := 0              # -100..100
var inventory := {}
var flags := {}
var quest_id := ""
var quest_step := 0
var day := 1
var deer_killed := 0
var bandits_killed := 0

var _stats_t := 0.0
var world: Node = null      # World.gd referansı
var player: Node3D = null

var settings := {"kalite": 1, "fare_hassasiyeti": 0.25, "ses": 0.8, "fov": 70.0, "vsync": true}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_inputs()
	load_settings()

func _register_inputs() -> void:
	var keys := {
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E], "inventory": [KEY_TAB, KEY_I],
		"map": [KEY_M], "horse_call": [KEY_H], "reload": [KEY_R], "pause": [KEY_ESCAPE],
		"slot1": [KEY_1], "slot2": [KEY_2], "slot3": [KEY_3], "slot4": [KEY_4], "walk": [KEY_ALT],
		"crouch": [KEY_C], "quicksave": [KEY_F5], "quickload": [KEY_F9], "photo": [KEY_P],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for pair in [["aim", MOUSE_BUTTON_RIGHT], ["shoot", MOUSE_BUTTON_LEFT]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)

# ---------------------------------------------------------------- Yeni oyun
func new_game() -> void:
	health = 40.0; hunger = 55.0; thirst = 50.0; stamina = 100.0; warmth = 70.0
	money = 6; honor = 0; day = 1; deer_killed = 0; bandits_killed = 0
	inventory = {"bandaj": 1, "kibrit": 3, "matara_bos": 1, "kuru_et": 1, "mermi": 6}
	flags = {}
	quest_id = "uyanis"; quest_step = 0
	emit_all()

func emit_all() -> void:
	stats_changed.emit(); inventory_changed.emit(); money_changed.emit(); honor_changed.emit(); quest_changed.emit()

# ---------------------------------------------------------------- Envanter
func has_item(id: String, n := 1) -> bool:
	return inventory.get(id, 0) >= n

func count(id: String) -> int:
	return inventory.get(id, 0)

func add_item(id: String, n := 1, silent := false) -> void:
	inventory[id] = inventory.get(id, 0) + n
	if inventory[id] <= 0:
		inventory.erase(id)
	inventory_changed.emit()
	if not silent and n > 0:
		notify.emit("+%d %s" % [n, ITEMS[id]["ad"]], "item")
		Audio.play("pickup")
	Story.on_event("inventory", {})

func remove_item(id: String, n := 1) -> bool:
	if not has_item(id, n):
		return false
	add_item(id, -n, true)
	return true

func use_item(id: String) -> void:
	if not has_item(id) or not ITEMS[id].has("kullan"):
		return
	var eff: Dictionary = ITEMS[id]["kullan"]
	health = clampf(health + eff.get("saglik", 0), 0, 100)
	hunger = clampf(hunger + eff.get("tokluk", 0), 0, 100)
	thirst = clampf(thirst + eff.get("su", 0), 0, 100)
	stamina = clampf(stamina + eff.get("enerji", 0), 0, 100)
	warmth = clampf(warmth + eff.get("isi", 0), 0, 100)
	remove_item(id)
	if ITEMS[id].has("donusur"):
		add_item(ITEMS[id]["donusur"], 1, true)
	Audio.play("drink" if eff.has("su") else ("eat" if eff.has("tokluk") else "pickup"))
	notify.emit(ITEMS[id]["ad"] + " kullanıldı", "info")
	stats_changed.emit()
	Story.on_event("item_used", {"id": id})

# ---------------------------------------------------------------- Para / onur
func add_money(n: int) -> void:
	money = max(0, money + n)
	money_changed.emit()
	if n != 0:
		notify.emit(("+$%d" if n > 0 else "-$%d") % abs(n), "money")

func add_honor(n: int) -> void:
	honor = clampi(honor + n, -100, 100)
	honor_changed.emit()
	notify.emit(("Onur +%d" if n > 0 else "Onur %d") % n, "honor_up" if n > 0 else "honor_down")

func honor_title() -> String:
	if honor >= 50: return "Saygın"
	if honor >= 15: return "Dürüst"
	if honor > -15: return "Yabancı"
	if honor > -50: return "Şüpheli"
	return "Kanun Kaçağı"

# ---------------------------------------------------------------- Hayatta kalma
func tick_survival(delta: float, ctx: Dictionary) -> void:
	# ctx: running(bool), near_fire(bool), sheltered(bool), raining(bool), night(bool), mounted(bool)
	var game_min := delta * 1.0   # 1 gerçek saniye = 1 oyun dakikası (gün 24 dk)
	hunger = maxf(0.0, hunger - game_min * 0.055 * (1.6 if ctx.get("running", false) else 1.0))
	thirst = maxf(0.0, thirst - game_min * 0.085 * (1.5 if ctx.get("running", false) else 1.0))
	var target := 72.0
	if ctx.get("night", false): target -= 30.0
	if ctx.get("raining", false): target -= 22.0
	if ctx.get("sheltered", false): target = maxf(target, 70.0)
	if has_item("battaniye"): target += 14.0
	if ctx.get("near_fire", false): target = 100.0
	warmth = move_toward(warmth, clampf(target, 0, 100), delta * (4.0 if ctx.get("near_fire", false) else 0.9))
	var dmg := 0.0
	if hunger <= 0.0: dmg += 0.35
	if thirst <= 0.0: dmg += 0.55
	if warmth < 18.0: dmg += 0.3
	if dmg > 0.0:
		health = maxf(0.0, health - dmg * delta)
	elif hunger > 50 and thirst > 50 and warmth > 40 and health < 100:
		health = minf(100.0, health + 0.25 * delta)
	_stats_t -= delta
	if _stats_t <= 0.0:
		_stats_t = 0.2
		stats_changed.emit()

# ---------------------------------------------------------------- Kayıt
func save_game() -> bool:
	if world == null or player == null:
		return false
	var d := {
		"v": 1, "health": health, "hunger": hunger, "thirst": thirst, "stamina": stamina, "warmth": warmth,
		"money": money, "honor": honor, "inventory": inventory, "flags": flags,
		"quest_id": quest_id, "quest_step": quest_step, "day": day,
		"deer_killed": deer_killed, "bandits_killed": bandits_killed,
		"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
		"time": world.get_time(), "weather": world.weather.state,
	}
	var f := FileAccess.open(SAVE_PATH, FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	notify.emit("Oyun kaydedildi", "info")
	return true

func has_save() -> bool:
	return FileAccess.file_exists(SAVE_PATH)

func load_game() -> bool:
	if not has_save():
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(SAVE_PATH))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	health = d.health; hunger = d.hunger; thirst = d.thirst; stamina = d.stamina; warmth = d.warmth
	money = int(d.money); honor = int(d.honor); day = int(d.day)
	inventory = {}
	for k in d.inventory: inventory[k] = int(d.inventory[k])
	flags = d.flags; quest_id = d.quest_id; quest_step = int(d.quest_step)
	deer_killed = int(d.get("deer_killed", 0)); bandits_killed = int(d.get("bandits_killed", 0))
	if world:
		world.load_state(d)
	emit_all()
	notify.emit("Kayıt yüklendi", "info")
	return true

func save_settings() -> void:
	var f := FileAccess.open(SETTINGS_PATH, FileAccess.WRITE)
	if f: f.store_string(JSON.stringify(settings))

func load_settings() -> void:
	if FileAccess.file_exists(SETTINGS_PATH):
		var d = JSON.parse_string(FileAccess.get_file_as_string(SETTINGS_PATH))
		if typeof(d) == TYPE_DICTIONARY:
			for k in d: settings[k] = d[k]
	AudioServer.set_bus_volume_db(0, linear_to_db(maxf(float(settings.ses), 0.0001)))
	DisplayServer.window_set_vsync_mode(DisplayServer.VSYNC_ENABLED if bool(settings.get("vsync", true)) else DisplayServer.VSYNC_DISABLED)
