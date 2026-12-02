extends Node
## Oyunun global durumu: istatistikler, envanter, para, onur, görevler, kayıt.

signal stats_changed
signal inventory_changed
signal money_changed
signal honor_changed
signal notify(text: String, kind: String)
signal quest_changed
signal game_started

const SAVE_PATH := "user://kizilvadi_save.json"   # eski tek kayıt (v1.2)
const SLOT_PATH := "user://kizilvadi_slot_%d.json"
const SLOTS := 4   # 0 = otomatik, 1-3 elle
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
	"kibrit":      {"ad": "Kibrit", "acik": "Kamp ateşi yakmak için.", "fiyat": 1, "kg": 0.02},
	"odun":        {"ad": "Kuru Odun", "acik": "Kamp ateşi için yakacak, ok yapımı.", "fiyat": 1, "kg": 1.0},
	"mermi":       {"ad": "Revolver Mermisi", "acik": ".44 kalibre.", "fiyat": 1, "kg": 0.02},
	"deri":        {"ad": "Geyik Postu", "acik": "Genel mağazada iyi para eder.", "fiyat": 9, "kg": 2.0},
	"battaniye":   {"ad": "Yün Battaniye", "acik": "Gece soğuğuna karşı ısı kaybını yavaşlatır.", "fiyat": 15, "kg": 2.0},
	"mektup":      {"ad": "Yırtık Mektup", "acik": "Silas Crane'in adamlarından birinin cebinden çıktı.", "fiyat": 0, "kg": 0.0},
	# --- mühimmat ve silah bakımı
	"tufek_mermisi": {"ad": "Tüfek Mermisi", "acik": "Karabina ve Rolling Block için .44-40.", "fiyat": 1, "kg": 0.02},
	"sacma":       {"ad": "Av Fişeği", "acik": "Çift namlulu av tüfeği için saçma.", "fiyat": 1, "kg": 0.04},
	"ok":          {"ad": "Ok", "acik": "Sessiz avcılık. Kuru odundan üretilebilir.", "fiyat": 1, "kg": 0.05},
	"silah_yagi":  {"ad": "Silah Yağı", "acik": "Kuşanılı silahın durumunu %100 yapar. Bakımsız silah tutukluk yapar.", "fiyat": 3, "kullan": {"silah": 100}},
	# --- balıkçılık
	"solucan":     {"ad": "Solucan Yemi", "acik": "Balık yemi. Küçük ve orta balıkları çeker.", "fiyat": 1, "kg": 0.02},
	"yapay_yem":   {"ad": "Yapay Yem (Kaşık)", "acik": "Büyük balıkları çeker, tükenmez.", "fiyat": 9, "kg": 0.05},
	"alabalik":    {"ad": "Gökkuşağı Alabalığı", "acik": "Ateşte pişirilir ya da satılır.", "fiyat": 3, "kg": 0.8},
	"levrek":      {"ad": "Kocaağız Levrek", "acik": "Ateşte pişirilir ya da satılır.", "fiyat": 4, "kg": 1.4},
	"yayin":       {"ad": "Kanal Yayın Balığı", "acik": "Ağır ve lezzetli. İyi para eder.", "fiyat": 6, "kg": 3.0},
	"efsane_balik": {"ad": "Efsanevi Kızıl Turna", "acik": "Kızıl Nehir'in efsanesi. Koleksiyoncular servet öder.", "fiyat": 70, "kg": 6.0},
	"pismis_balik": {"ad": "Pişmiş Balık", "acik": "+40 tokluk, +10 sağlık.", "fiyat": 4, "kullan": {"tokluk": 40, "saglik": 10}, "kg": 0.5},
	# --- bitkiler ve tarifler
	"adacayi":     {"ad": "Çöl Adaçayı", "acik": "Eti korumak için kullanılır. Ovada yetişir.", "fiyat": 1, "kullan": {"enerji": 5}, "kg": 0.05},
	"civanpercemi": {"ad": "Civanperçemi", "acik": "Şifalı ot. İksir yapımında kullanılır.", "fiyat": 1, "kullan": {"saglik": 4}, "kg": 0.05},
	"ginseng":     {"ad": "Amerikan Ginsengi", "acik": "Ormanda yetişir. Odak iksirinin temeli.", "fiyat": 3, "kullan": {"odak": 10}, "kg": 0.05},
	"bogurtlen":   {"ad": "Böğürtlen", "acik": "+8 tokluk, +4 su. Nehir boyunca yetişir.", "fiyat": 1, "kullan": {"tokluk": 8, "su": 4}, "kg": 0.05},
	"bitki_iksiri": {"ad": "Şifalı Bitki İksiri", "acik": "+60 sağlık.", "fiyat": 8, "kullan": {"saglik": 60}, "kg": 0.3},
	"odak_iksiri": {"ad": "Ginseng Toniği", "acik": "Odak göstergesini ve enerjiyi doldurur.", "fiyat": 9, "kullan": {"odak": 100, "enerji": 40}, "kg": 0.3},
	"guvec":       {"ad": "Kamp Güveci", "acik": "+80 tokluk, +30 enerji, +15 ısı.", "fiyat": 6, "kullan": {"tokluk": 80, "enerji": 30, "isi": 15}, "kg": 0.6},
	# --- av
	"deri_kotu":   {"ad": "Yıpranmış Geyik Postu", "acik": "Delik deşik. Az para eder.", "fiyat": 4, "kg": 2.0},
	"deri_iyi":    {"ad": "Kusursuz Geyik Postu", "acik": "Tek temiz atış. Yüksek fiyat, kürk ceket yapımı.", "fiyat": 18, "kg": 2.0},
	"efsane_post": {"ad": "Ak Geyik Postu", "acik": "Efsanevi Ak Geyik'in postu. Eşi benzeri yok.", "fiyat": 80, "kg": 3.0},
	"post_ceket":  {"ad": "Kürk Ceket", "acik": "Giyilince soğuğa karşı +18 ısı. (Heybede durması yeter)", "fiyat": 30, "kg": 2.5},
	"efsane_ceket": {"ad": "Ak Geyik Ceketi", "acik": "Efsanevi ceket: +26 ısı, yabancılar sana saygı duyar.", "fiyat": 150, "kg": 2.5},
	# --- at
	"havuc":       {"ad": "Havuç", "acik": "Atına ver: bağ +, at enerjisi +40.", "fiyat": 1, "kg": 0.1},
	"yulaf":       {"ad": "Yulaf Torbası", "acik": "Atına ver: bağ ++, at sağlığı ve enerjisi tam.", "fiyat": 3, "kg": 0.5},
	"firca":       {"ad": "At Fırçası", "acik": "Atını temiz tut (B: At bakımı).", "fiyat": 2, "kg": 0.2},
	# --- değerli eşyalar, kılık
	"bandana":     {"ad": "Bandana", "acik": "Yüzünü gizler: suçlarında kimliğin tanınmaz (G ile tak/çıkar).", "fiyat": 2, "kg": 0.05},
	"cep_saati":   {"ad": "Gümüş Cep Saati", "acik": "Değerli. Satıcıya ya da yatakçıya sat.", "fiyat": 12, "kg": 0.1},
	"altin_yuzuk": {"ad": "Altın Yüzük", "acik": "Değerli.", "fiyat": 15, "kg": 0.02},
	"altin_kulce": {"ad": "Altın Külçe", "acik": "Çok değerli.", "fiyat": 45, "kg": 1.0},
	"hazine_haritasi": {"ad": "Hazine Haritası", "acik": "Bir yere bir şey gömülü. Günlükte (J) işaretli.", "fiyat": 15, "kg": 0.0},
	"av_kaniti":   {"ad": "Ödül Kanıtı", "acik": "Aranan kişinin rozeti. Şerife götür.", "fiyat": 0, "kg": 0.1},
}

const DEFAULT_KG := 0.3
const CAPACITY := 35.0

const BREEDS := {
	"morgan":    {"ad": "Morgan", "hiz": 13.0, "dayan": 8.0, "fiyat": 0, "renk": Color(0.62, 0.42, 0.28)},
	"tennessee": {"ad": "Tennessee Walker", "hiz": 12.5, "dayan": 5.5, "fiyat": 45, "renk": Color(0.32, 0.22, 0.16)},
	"mustang":   {"ad": "Mustang", "hiz": 14.5, "dayan": 7.0, "fiyat": 75, "renk": Color(0.78, 0.66, 0.5)},
	"arap":      {"ad": "Beyaz Arap", "hiz": 16.0, "dayan": 9.0, "fiyat": 140, "renk": Color(0.9, 0.88, 0.84)},
}

const ACHIEVEMENTS := {
	"ilk_av": ["İlk Av", "İlk geyiğini avla."],
	"avci": ["Usta Avcı", "10 geyik avla."],
	"temiz_atis": ["Temiz Atış", "Kusursuz bir post elde et."],
	"efsane_av": ["Efsanenin Sonu", "Efsanevi Ak Geyik'i avla."],
	"ilk_balik": ["Oltaya Geldi", "İlk balığını tut."],
	"buyuk_balik": ["Dev Avı", "3 kilodan ağır bir balık tut."],
	"efsane_balik": ["Kızıl Turna", "Efsanevi balığı tut."],
	"bitkici": ["Şifacı", "15 bitki topla."],
	"usta": ["Kamp Ustası", "10 eşya üret."],
	"kumarbaz": ["Şanslı El", "Blackjack'te 50$ kazan."],
	"odul_avcisi": ["Ödül Avcısı", "3 ödül ilanını tamamla."],
	"yardimsever": ["İyi Samaritan", "Yolda 5 kişiye yardım et."],
	"kanun_kacagi": ["Aranıyor", "Başına 50$ ödül konulsun."],
	"saygin": ["Saygın Adam", "Onurun 60'a ulaşsın."],
	"at_dostu": ["Sadık Dost", "Atınla bağ seviyesi 4'e ulaş."],
	"zengin": ["Cebi Dolu", "Aynı anda 250$ biriktir."],
	"bolum1": ["Kül ve Toz", "Bölüm 1'i bitir."],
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
var rest := 80.0           # dinçlik 0-100 (uyku ile dolar)
var focus := 100.0         # odak (yavaş zaman) 0-100
var money := 6
var honor := 0              # -100..100
var inventory := {}
var flags := {}
var quest_id := ""
var quest_step := 0
var day := 1
var deer_killed := 0
var bandits_killed := 0
# silahlar
var weapons: Array = ["yumruk", "bicak", "revolver"]
var weapon := "revolver"
var weapon_cond := {}       # id -> 0..100
var clip := {}              # id -> şarjördeki mermi
# itibar
var rep := {"dust_hollow": 0, "kanun": 0}
# at
var horse := {"irk": "morgan", "ad": "Kestane", "bag": 0.0, "kir": 0.0, "saglik": 100.0}
var owned_horses: Array = ["morgan"]
# kamp
var camp_level := 0
var camp_supply := 0
# istatistik / başarım
var stats := {}
var achievements := {}
var masked := false
var current_slot := 0

var _stats_t := 0.0
var _ach_t := 0.0
var world: Node = null      # World.gd referansı
var player: Node3D = null

var settings := {"kalite": 1, "fare_hassasiyeti": 0.25, "ses": 0.8, "fov": 70.0, "vsync": true}

func _ready() -> void:
	process_mode = Node.PROCESS_MODE_ALWAYS
	_register_inputs()
	load_settings()
	_migrate_old_save()

func _register_inputs() -> void:
	var keys := {
		"jump": [KEY_SPACE], "sprint": [KEY_SHIFT], "interact": [KEY_E], "inventory": [KEY_TAB, KEY_I],
		"map": [KEY_M], "horse_call": [KEY_H], "reload": [KEY_R], "pause": [KEY_ESCAPE],
		"slot1": [KEY_1], "slot2": [KEY_2], "slot3": [KEY_3], "slot4": [KEY_4], "walk": [KEY_ALT],
		"crouch": [KEY_C], "quicksave": [KEY_F5], "quickload": [KEY_F9], "photo": [KEY_P],
		"journal": [KEY_J], "craft": [KEY_K], "weapon_wheel": [KEY_Q], "focus": [KEY_V], "melee": [KEY_F],
		"horse_care": [KEY_B], "mask": [KEY_G], "surrender": [KEY_T], "holster": [KEY_X],
	}
	for a in keys:
		if not InputMap.has_action(a):
			InputMap.add_action(a)
		for k in keys[a]:
			var ev := InputEventKey.new()
			ev.physical_keycode = k
			InputMap.action_add_event(a, ev)
	for pair in [["aim", MOUSE_BUTTON_RIGHT], ["shoot", MOUSE_BUTTON_LEFT], ["weapon_next", MOUSE_BUTTON_WHEEL_DOWN], ["weapon_prev", MOUSE_BUTTON_WHEEL_UP]]:
		if not InputMap.has_action(pair[0]):
			InputMap.add_action(pair[0])
		var mb := InputEventMouseButton.new()
		mb.button_index = pair[1]
		InputMap.action_add_event(pair[0], mb)

# ---------------------------------------------------------------- Yeni oyun
func new_game() -> void:
	health = 40.0; hunger = 55.0; thirst = 50.0; stamina = 100.0; warmth = 70.0; rest = 70.0; focus = 60.0
	money = 6; honor = 0; day = 1; deer_killed = 0; bandits_killed = 0
	inventory = {"bandaj": 1, "kibrit": 3, "matara_bos": 1, "kuru_et": 1, "mermi": 6, "firca": 1}
	flags = {}
	weapons = ["yumruk", "bicak", "revolver"]
	weapon = "revolver"
	weapon_cond = {"revolver": 85.0}
	clip = {"revolver": 6}
	rep = {"dust_hollow": 0, "kanun": 0}
	horse = {"irk": "morgan", "ad": "Kestane", "bag": 0.0, "kir": 0.0, "saglik": 100.0}
	owned_horses = ["morgan"]
	camp_level = 0; camp_supply = 0
	stats = {}; achievements = {}; masked = false
	quest_id = "uyanis"; quest_step = 0
	Law.reset()
	Events.reset()
	emit_all()

func emit_all() -> void:
	stats_changed.emit(); inventory_changed.emit(); money_changed.emit(); honor_changed.emit(); quest_changed.emit()

func stat_add(k: String, n := 1.0) -> void:
	stats[k] = float(stats.get(k, 0.0)) + n

func stat(k: String) -> float:
	return float(stats.get(k, 0.0))

# ---------------------------------------------------------------- Envanter
func has_item(id: String, n := 1) -> bool:
	return inventory.get(id, 0) >= n

func count(id: String) -> int:
	return inventory.get(id, 0)

func item_name(id: String) -> String:
	if ITEMS.has(id): return ITEMS[id].ad
	return Weapons.ad(id)

func add_item(id: String, n := 1, silent := false) -> void:
	inventory[id] = inventory.get(id, 0) + n
	if inventory[id] <= 0:
		inventory.erase(id)
	inventory_changed.emit()
	if not silent and n > 0:
		notify.emit("+%d %s" % [n, item_name(id)], "item")
		Audio.play("pickup")
	Story.on_event("inventory", {})

func remove_item(id: String, n := 1) -> bool:
	if not has_item(id, n):
		return false
	add_item(id, -n, true)
	return true

func carry_weight() -> float:
	var w := 0.0
	for id in inventory:
		w += float(ITEMS.get(id, {}).get("kg", DEFAULT_KG)) * inventory[id]
	return w

func overloaded() -> bool:
	return carry_weight() > CAPACITY

func use_item(id: String) -> void:
	if not has_item(id) or not ITEMS[id].has("kullan"):
		return
	var eff: Dictionary = ITEMS[id]["kullan"]
	health = clampf(health + eff.get("saglik", 0), 0, 100)
	hunger = clampf(hunger + eff.get("tokluk", 0), 0, 100)
	thirst = clampf(thirst + eff.get("su", 0), 0, 100)
	stamina = clampf(stamina + eff.get("enerji", 0), 0, 100)
	warmth = clampf(warmth + eff.get("isi", 0), 0, 100)
	focus = clampf(focus + eff.get("odak", 0), 0, 100)
	if eff.has("silah"):
		if not weapon_cond.has(weapon) or Weapons.DEFS[weapon].tur != "atesli":
			notify.emit("Önce bakım yapılacak ateşli silahı kuşan", "warn")
			return
		weapon_cond[weapon] = 100.0
	remove_item(id)
	if ITEMS[id].has("donusur"):
		add_item(ITEMS[id]["donusur"], 1, true)
	Audio.play("drink" if eff.has("su") else ("eat" if eff.has("tokluk") else "pickup"))
	notify.emit(ITEMS[id]["ad"] + " kullanıldı", "info")
	stats_changed.emit()
	Story.on_event("item_used", {"id": id})

# ---------------------------------------------------------------- Silahlar
func give_weapon(id: String) -> void:
	if not weapons.has(id):
		weapons.append(id)
		weapon_cond[id] = 100.0
		clip[id] = Weapons.clip_size(id)
		notify.emit("Yeni silah: " + Weapons.ad(id), "item")
		inventory_changed.emit()

func has_weapon(id: String) -> bool:
	return weapons.has(id)

func cond(id: String) -> float:
	return float(weapon_cond.get(id, 100.0))

# ---------------------------------------------------------------- Para / onur / itibar
func add_money(n: int) -> void:
	money = max(0, money + n)
	money_changed.emit()
	if n != 0:
		notify.emit(("+$%d" if n > 0 else "-$%d") % abs(n), "money")

func add_honor(n: int) -> void:
	honor = clampi(honor + n, -100, 100)
	honor_changed.emit()
	notify.emit(("Onur +%d" if n > 0 else "Onur %d") % n, "honor_up" if n > 0 else "honor_down")

func add_rep(region: String, n: int) -> void:
	rep[region] = clampi(int(rep.get(region, 0)) + n, -100, 100)

func honor_title() -> String:
	if honor >= 50: return "Saygın"
	if honor >= 15: return "Dürüst"
	if honor > -15: return "Yabancı"
	if honor > -50: return "Şüpheli"
	return "Kanun Kaçağı"

## Dükkân fiyat çarpanı: onur ve kasaba itibarı indirim/zam getirir
func price_mod() -> float:
	var r := float(rep.get("dust_hollow", 0)) + honor * 0.5
	return clampf(1.0 - r / 400.0, 0.85, 1.3)

func horse_bond_level() -> int:
	var b := float(horse.bag)
	if b >= 100: return 4
	if b >= 55: return 3
	if b >= 25: return 2
	if b >= 8: return 1
	return 0

func add_horse_bond(n: float) -> void:
	var before := horse_bond_level()
	horse.bag = minf(120.0, float(horse.bag) + n)
	if horse_bond_level() > before:
		notify.emit("%s ile bağın güçlendi: seviye %d" % [horse.ad, horse_bond_level()], "honor_up")

# ---------------------------------------------------------------- Hayatta kalma
func tick_survival(delta: float, ctx: Dictionary) -> void:
	# ctx: running(bool), near_fire(bool), sheltered(bool), raining(bool), night(bool), mounted(bool)
	var game_min := delta * 1.0   # 1 gerçek saniye = 1 oyun dakikası (gün 24 dk)
	hunger = maxf(0.0, hunger - game_min * 0.055 * (1.6 if ctx.get("running", false) else 1.0))
	thirst = maxf(0.0, thirst - game_min * 0.085 * (1.5 if ctx.get("running", false) else 1.0))
	rest = maxf(0.0, rest - game_min * 0.042 * (1.4 if ctx.get("running", false) else 1.0))
	var target := 72.0
	if ctx.get("night", false): target -= 30.0
	if ctx.get("raining", false): target -= 22.0
	if ctx.get("desert", false) and not ctx.get("night", false): target += 12.0
	if ctx.get("sheltered", false): target = maxf(target, 70.0)
	if has_item("battaniye"): target += 14.0
	if has_item("efsane_ceket"): target += 26.0
	elif has_item("post_ceket"): target += 18.0
	if ctx.get("near_fire", false): target = 100.0
	warmth = move_toward(warmth, clampf(target, 0, 100), delta * (4.0 if ctx.get("near_fire", false) else 0.9))
	if not ctx.get("focusing", false) and rest > 20.0:
		focus = minf(100.0, focus + delta * 0.6)
	var dmg := 0.0
	if hunger <= 0.0: dmg += 0.35
	if thirst <= 0.0: dmg += 0.55
	if warmth < 18.0: dmg += 0.3
	if warmth > 96.0 and ctx.get("desert", false): thirst = maxf(0.0, thirst - delta * 0.05)
	if dmg > 0.0:
		health = maxf(0.0, health - dmg * delta)
	elif hunger > 50 and thirst > 50 and warmth > 40 and rest > 15 and health < 100:
		health = minf(100.0, health + 0.25 * delta)
	_stats_t -= delta
	if _stats_t <= 0.0:
		_stats_t = 0.2
		stats_changed.emit()
	_ach_t -= delta
	if _ach_t <= 0.0:
		_ach_t = 2.0
		check_achievements()

# ---------------------------------------------------------------- Başarımlar
func unlock(id: String) -> void:
	if achievements.has(id) or not ACHIEVEMENTS.has(id): return
	achievements[id] = day
	notify.emit("BAŞARIM: " + ACHIEVEMENTS[id][0], "honor_up")
	if world and world.hud: world.hud.banner("BAŞARIM", ACHIEVEMENTS[id][0])
	Audio.play("pickup", -2.0, 1.3)

func check_achievements() -> void:
	if deer_killed >= 1: unlock("ilk_av")
	if deer_killed >= 10: unlock("avci")
	if stat("balik") >= 1: unlock("ilk_balik")
	if stat("en_buyuk_balik") >= 3.0: unlock("buyuk_balik")
	if stat("bitki") >= 15: unlock("bitkici")
	if stat("uretim") >= 10: unlock("usta")
	if stat("kumar_kazanc") >= 50: unlock("kumarbaz")
	if stat("odul") >= 3: unlock("odul_avcisi")
	if stat("yardim") >= 5: unlock("yardimsever")
	if Law.bounty >= 50: unlock("kanun_kacagi")
	if honor >= 60: unlock("saygin")
	if horse_bond_level() >= 4: unlock("at_dostu")
	if money >= 250: unlock("zengin")

# ---------------------------------------------------------------- Kayıt (yuvalar)
func slot_path(slot: int) -> String:
	return SLOT_PATH % slot

func _migrate_old_save() -> void:
	if FileAccess.file_exists(SAVE_PATH) and not FileAccess.file_exists(slot_path(0)):
		DirAccess.copy_absolute(ProjectSettings.globalize_path(SAVE_PATH), ProjectSettings.globalize_path(slot_path(0)))

func slot_info(slot: int) -> Dictionary:
	var p := slot_path(slot)
	if not FileAccess.file_exists(p): return {}
	var d = JSON.parse_string(FileAccess.get_file_as_string(p))
	if typeof(d) != TYPE_DICTIONARY: return {}
	return {"gun": int(d.get("day", 1)), "gorev": str(d.get("quest_name", "")), "para": int(d.get("money", 0)),
		"tarih": str(d.get("saved_at", "")), "onur": int(d.get("honor", 0))}

func latest_slot() -> int:
	var best := -1
	var bt := 0
	for i in SLOTS:
		var p := slot_path(i)
		if FileAccess.file_exists(p):
			var t := FileAccess.get_modified_time(p)
			if t >= bt:
				bt = t; best = i
	return best

func save_game(slot := -1) -> bool:
	if world == null or player == null:
		return false
	if slot < 0: slot = 0
	var d := {
		"v": 2, "health": health, "hunger": hunger, "thirst": thirst, "stamina": stamina, "warmth": warmth,
		"rest": rest, "focus": focus,
		"money": money, "honor": honor, "inventory": inventory, "flags": flags,
		"quest_id": quest_id, "quest_step": quest_step, "day": day, "quest_name": Story.title(),
		"deer_killed": deer_killed, "bandits_killed": bandits_killed,
		"weapons": weapons, "weapon": weapon, "weapon_cond": weapon_cond, "clip": clip,
		"rep": rep, "horse": horse, "owned_horses": owned_horses, "camp_level": camp_level, "camp_supply": camp_supply,
		"stats": stats, "achievements": achievements, "masked": masked,
		"law": Law.to_dict(), "events": Events.to_dict(),
		"pos": [player.global_position.x, player.global_position.y, player.global_position.z],
		"time": world.get_time(), "weather": world.weather.state,
		"saved_at": Time.get_datetime_string_from_system(false, true),
	}
	var f := FileAccess.open(slot_path(slot), FileAccess.WRITE)
	if f == null:
		return false
	f.store_string(JSON.stringify(d))
	current_slot = slot
	notify.emit("Oyun kaydedildi" + (" (otomatik)" if slot == 0 else " (yuva %d)" % slot), "info")
	return true

func has_save() -> bool:
	return latest_slot() >= 0

func load_game(slot := -1) -> bool:
	if slot < 0: slot = latest_slot()
	if slot < 0 or not FileAccess.file_exists(slot_path(slot)):
		return false
	var d = JSON.parse_string(FileAccess.get_file_as_string(slot_path(slot)))
	if typeof(d) != TYPE_DICTIONARY:
		return false
	health = d.health; hunger = d.hunger; thirst = d.thirst; stamina = d.stamina; warmth = d.warmth
	rest = float(d.get("rest", 80.0)); focus = float(d.get("focus", 60.0))
	money = int(d.money); honor = int(d.honor); day = int(d.day)
	inventory = {}
	for k in d.inventory: inventory[k] = int(d.inventory[k])
	flags = d.flags; quest_id = d.quest_id; quest_step = int(d.quest_step)
	deer_killed = int(d.get("deer_killed", 0)); bandits_killed = int(d.get("bandits_killed", 0))
	weapons = d.get("weapons", ["yumruk", "bicak", "revolver"])
	weapon = str(d.get("weapon", "revolver"))
	weapon_cond = d.get("weapon_cond", {})
	clip = {}
	for k in d.get("clip", {"revolver": 6}): clip[k] = int(d.clip[k])
	rep = d.get("rep", rep)
	horse = d.get("horse", horse)
	owned_horses = d.get("owned_horses", ["morgan"])
	camp_level = int(d.get("camp_level", 0)); camp_supply = int(d.get("camp_supply", 0))
	stats = d.get("stats", {}); achievements = d.get("achievements", {}); masked = bool(d.get("masked", false))
	Law.from_dict(d.get("law", {}))
	Events.from_dict(d.get("events", {}))
	current_slot = slot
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
