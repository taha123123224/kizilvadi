extends Node
## Bölüm 1: "Kül ve Toz" — görevler, diyaloglar ve seçimler.
##
## Hikâye: 1899. Wade Callahan, Silas Crane çetesinin başarısız tren soygunundan sonra
## yaralı halde dağılmış eski arkadaşlarıyla birlikte saklanıyor. Kampı yöneten yaşlı Ezra Bell
## onu ölümden döndürmüş. Çetenin geri kalanı Kızıl Kanyon'da toplanıyor ve kampın erzağını çalmış.

const QUESTS := {
	"uyanis": {"ad": "Uyanış", "adim": ["Ezra ile konuş", "Yaralarını sar  (Tab > Bandaj ya da 3)"]},
	"ates": {"ad": "Ateş ve Ekmek", "adim": ["Kampın çevresinden 3 kuru odun topla (%d/3)", "Kamp ateşini yak", "Ezra ile konuş"]},
	"av": {"ad": "Av Vakti", "adim": ["Doğudaki ovada bir geyik avla  (Sağ tık: nişan, Sol tık: ateş)", "Geyiğin postunu yüz", "Kampa dön ve eti ateşte pişir", "Pişmiş eti Ezra'ya götür"]},
	"kasaba": {"ad": "Dust Hollow", "adim": ["Atını çağır (H), bin (E) ve Dust Hollow'a git", "Genel mağazada postu sat ve Doktor Toniği al", "Şerif Amos Reed ile konuş"]},
	"eski_dostlar": {"ad": "Eski Dostlar", "adim": ["Kızıl Kanyon'daki haydut kampına git", "Haydutları etkisiz hale getir (%d kaldı)", "Jesse Holt ile yüzleş", "Haydut sandığını ara", "Kampa dön ve Ezra'ya anlat"]},
	"serbest": {"ad": "Serbest Dolaşım", "adim": ["Bölüm 1 tamamlandı. Vadiyi keşfet, avlan, hayatta kal."]},
}

var jesse: Node = null

# ------------------------------------------------------------------ Görev UI bilgisi
func title() -> String:
	return QUESTS.get(Game.quest_id, {"ad": ""}).ad

func step_text() -> String:
	var q: Dictionary = QUESTS.get(Game.quest_id, {})
	if q.is_empty(): return ""
	var s: String = q.adim[clampi(Game.quest_step, 0, q.adim.size() - 1)]
	if s.contains("%d"):
		if Game.quest_id == "ates": s = s % mini(Game.count("odun"), 3)
		elif Game.quest_id == "eski_dostlar": s = s % _bandits_left()
	return s

func target() -> Variant:
	if Game.world == null: return null
	var sp: Dictionary = Game.world.locations.spots
	match Game.quest_id:
		"uyanis": return Game.world.npc_pos("ezra") if Game.quest_step == 0 else null
		"ates": return [null, sp.camp, Game.world.npc_pos("ezra")][Game.quest_step] if Game.quest_step > 0 else Game.world.nearest_firewood()
		"av":
			match Game.quest_step:
				0: return Game.world.nearest_animal_pos(Vector3(-60, 0, 140))
				1: return Game.world.last_kill_pos
				2: return sp.camp
				3: return Game.world.npc_pos("ezra")
		"kasaba": return [sp.town, sp.store_door, Game.world.npc_pos("sheriff")][Game.quest_step]
		"eski_dostlar":
			match Game.quest_step:
				0, 1: return sp.bandit
				2: return jesse.global_position if jesse and is_instance_valid(jesse) else sp.bandit
				3: return sp.bandit_chest
				4: return Game.world.npc_pos("ezra")
	return null

func _set_quest(qid: String, step: int) -> void:
	Game.quest_id = qid
	Game.quest_step = step
	Game.quest_changed.emit()

func _advance() -> void:
	Game.quest_step += 1
	Game.quest_changed.emit()
	Audio.play("pickup", -6.0, 0.8)
	_quest_tip()

func _start_tip() -> void:
	_quest_tip()

## Göreve göre öğretici ipucu
func _quest_tip() -> void:
	var hud = Game.world.hud
	var k := HUD.key
	match [Game.quest_id, Game.quest_step]:
		["uyanis", 1]: hud.tip("%s ile heybeni aç, Bandaj'a tıkla ve Kullan'a bas. Kısayol: %s" % [k.call("Tab"), k.call("3")], "q_bandage")
		["ates", 0]: hud.tip("Kampın çevresindeki kuru dalların yanına git ve %s ile topla. Pusuladaki ok en yakınını gösterir." % k.call("E"), "q_wood")
		["ates", 1]: hud.tip("Kamp ateşinin başına geç ve %s ile yak (1 odun + 1 kibrit)." % k.call("E"), "q_fire")
		["ates", 2]: hud.tip("Ateşin yanında vücut ısın dolar. Ateşte et pişirebilir, uyuyabilir ve oyunu kaydedebilirsin.", "q_fire2")
		["av", 0]: hud.tip("%s nişan al, %s ateş et, %s doldur. %s ile çömelirsen geyikler seni geç fark eder." % [k.call("Sağ tık"), k.call("Sol tık"), k.call("R"), k.call("C")], "q_hunt")
		["av", 1]: hud.tip("Avının yanına git ve %s ile postunu yüz. Et ve post heybene girer." % k.call("E"), "q_skin")
		["av", 2]: hud.tip("Kampa dön, ateşte %s ile 'Et pişir'i seç. Pişmiş et çok daha besleyicidir." % k.call("E"), "q_cook")
		["kasaba", 0]: hud.tip("%s ile atını çağır, %s ile bin. %s ile dörtnala koşar. %s ile haritayı aç." % [k.call("H"), k.call("E"), k.call("Shift"), k.call("M")], "q_horse")
		["kasaba", 1]: hud.tip("Genel Mağaza'nın önündeki Pearson ile konuş: postu sat, Doktor Toniği al.", "q_shop")
		["eski_dostlar", 0]: hud.tip("Kızıl Kanyon doğuda. Haydutlar seni görünce ateş açar: siper al, nişan alıp vur.", "q_bandits")

func _start(qid: String) -> void:
	_set_quest(qid, 0)
	Game.world.hud.banner("YENİ GÖREV", QUESTS[qid].ad)
	_quest_tip()

func _bandits_left() -> int:
	var n := 0
	for b in get_tree().get_nodes_in_group("bandit"):
		if b.state != Bandit.DEAD and b.state != Bandit.SURRENDER:
			n += 1
	return n

# ------------------------------------------------------------------ Olaylar
func on_event(ev: String, data: Dictionary) -> void:
	var q := Game.quest_id
	var s := Game.quest_step
	match ev:
		"item_used":
			if q == "uyanis" and s == 1 and data.id == "bandaj":
				Game.world.hud.banner("GÖREV TAMAMLANDI", "Uyanış")
				_start("ates")
		"inventory":
			if q == "ates" and s == 0 and Game.count("odun") >= 3:
				_advance()
		"fire_lit":
			if q == "ates" and s == 1:
				_advance()
		"deer_killed":
			if q == "av" and s == 0:
				_advance()
		"deer_skinned":
			if q == "av" and s == 1:
				_advance()
		"meat_cooked":
			if q == "av" and s == 2:
				_advance()
		"bought":
			if q == "kasaba" and s == 1 and data.id == "tonik":
				_advance()
		"bandit_killed", "leader_surrender":
			if ev == "leader_surrender":
				jesse = data.node
				Game.world.on_leader_surrender(jesse)
			if q == "eski_dostlar" and s <= 1:
				Game.quest_changed.emit()
				if _bandits_left() == 0:
					Game.quest_step = 2
					Game.quest_changed.emit()
					if jesse == null or not is_instance_valid(jesse):
						Game.quest_step = 3
						Game.quest_changed.emit()
					else:
						Game.world.hud.banner("", "Jesse Holt silahını bıraktı")

func tick(_delta: float) -> void:
	# konuma bağlı adımlar
	var p := Game.player
	if p == null or Game.world == null: return
	var sp: Dictionary = Game.world.locations.spots
	if Game.quest_id == "kasaba" and Game.quest_step == 0 and p.global_position.distance_to(sp.town) < 75.0:
		_advance()
		Game.world.hud.banner("DUST HOLLOW", "Nüfus: 212")
	elif Game.quest_id == "kasaba" and Game.quest_step == 1 and p.global_position.distance_to(sp.store_door) < 25.0:
		var st: NPC = Game.world.npc_node("store")
		if st and not st.is_available():
			Game.world.hud.tip("Mağaza kapalı (07:00–21:00). Otelde uyuyabilir ($2) ya da sabahı bekleyebilirsin. Doktor da tonik satar (08:00–19:30).", "store_closed")
	elif Game.quest_id == "eski_dostlar" and Game.quest_step == 0 and p.global_position.distance_to(sp.bandit) < 60.0:
		_advance()
		Game.flags["bandits_hostile"] = true
		Game.world.hud.banner("KIZIL KANYON", "Silas Crane'in adamları")

# ------------------------------------------------------------------ Diyaloglar
func talk(id: String) -> void:
	var hud = Game.world.hud
	var q := Game.quest_id
	var s := Game.quest_step
	match id:
		"ezra":
			if q == "uyanis" and s == 0:
				hud.dialog("Ezra Bell", "Hele şükür, gözlerini açtın Wade. Üç gündür ateşler içinde sayıklıyordun. Tren soygunu... Silas'ın planı hepimizi ateşe attı.", [
					["Diğerleri nerede?", func(): hud.dialog("Ezra Bell", "Dağıldılar. Bir kısmı Silas'la Kızıl Kanyon'a gitti. Biz kaldık: ben, sen ve Lottie. Önce şu yarayı sar, kanaman yeniden başlamış.", [["Tamam.", func(): _advance()]])],
					["Silas... Onu bulacağım.", func(): hud.dialog("Ezra Bell", "Öfke seni doyurmaz evlat. Önce yaşaman lazım. Yaranı sar, sonra konuşuruz.", [["Haklısın.", func(): _advance()]])],
				])
			elif q == "ates" and s == 2:
				hud.dialog("Ezra Bell", "İşte böyle. Ateş, umut demektir. Ama erzak bitti; Silas'ın adamları kaçarken kampı da soydu. Al şu mermileri. Doğudaki ovada geyikler otlar. Rüzgârı arkana alma, seni koklarlar.", [
					["Akşama et olacak.", func():
						Game.add_item("mermi", 12)
						Game.world.hud.banner("GÖREV TAMAMLANDI", "Ateş ve Ekmek")
						_start("av")],
				])
			elif q == "av" and s == 3:
				if Game.has_item("pismis_et"):
					Game.remove_item("pismis_et")
					hud.dialog("Ezra Bell", "Hmm... Yıllardır böyle güzel et yememiştim. Dinle Wade: Lottie'nin ilacı bitti, öksürüğü kötüleşiyor. Dust Hollow'daki doktor tonik satar. Postu mağazada satarsın. Atın Kestane dere kenarında, ıslık çal yeter (H).", [
						["Hemen gidiyorum.", func():
							Game.add_honor(5)
							Game.world.hud.banner("GÖREV TAMAMLANDI", "Av Vakti")
							_start("kasaba")],
						["Önce kendi karnımı doyurayım.", func():
							Game.world.hud.banner("GÖREV TAMAMLANDI", "Av Vakti")
							_start("kasaba")],
					])
				else:
					hud.dialog("Ezra Bell", "Pişmiş et nerede evlat? Çiğ eti ateşte pişir.", [["Tamam.", func(): pass]])
			elif q == "eski_dostlar" and s == 4:
				_ending()
			else:
				var lines := ["Kamp senin de evin Wade. Ateşin yanında ısın.", "Silas'a güvenmemeliydik... Hepimiz.", "Gece kurtlar yaklaşır, ateşi söndürme.", "Vadide yağmur başladı mı, nehir kabarır."]
				var ln: String = lines[randi() % lines.size()] + _mem("ezra")
				ln += "\n\n[color=#a89a80]Kamp seviyesi %d/3 • Erzak %d[/color]" % [Game.camp_level, Game.camp_supply]
				hud.dialog("Ezra Bell", ln, [
					["Kampa $10 bağışla", func(): Events.donate("para")],
					["Erzak sandığına yiyecek bırak", func(): Events.donate("et")],
					["Görüşürüz.", func(): pass]])
		"lottie":
			if q == "kasaba" or q == "eski_dostlar" or q == "serbest":
				if Game.has_item("tonik") and not Game.flags.get("tonik_verildi", false):
					hud.dialog("Lottie Hale", "(öksürür) Wade... Bu tonik mi? Bunu benim için mi aldın?", [
						["Senin için. İç hadi.", func():
							Game.remove_item("tonik"); Game.flags["tonik_verildi"] = true; Game.add_honor(15)
							hud.dialog("Lottie Hale", "Sen iyi bir adamsın Wade Callahan. Silas'tan çok daha iyi.", [["...", func(): pass]])],
						["Bana lazım olabilir.", func(): Game.add_honor(-5)],
					])
					return
			hud.dialog("Lottie Hale", ["(öksürür) İyileşmene sevindim Wade.", "Ezra yine dertli... Bu kamp daha ne kadar dayanır bilmiyorum.", "Geceleri kanyondan silah sesleri geliyor."][randi() % 3], [["Kendine iyi bak.", func(): pass]])
		"sheriff":
			if q == "kasaba" and s == 2:
				hud.dialog("Şerif Amos Reed", "Yabancı... Yüzün bir yerden tanıdık geliyor. Geçen hafta Blackwater hattında bir tren soyuldu. Silas Crane çetesi. Sen ne iş yaparsın?", [
					["Doğruyu söyle: \"O çetedeydim. Ama artık değilim.\"", func():
						Game.add_honor(15)
						Game.flags["sheriff_truth"] = true
						hud.dialog("Şerif Amos Reed", "Dürüstlüğün hayatını kurtardı evlat. Crane'in adamları Kızıl Kanyon'da kamp kurdu. Onları temizlersen geçmişini unuturum. Ayrıca 25 dolar ödül var.", [["Anlaştık.", func(): _to_bandits()]])],
					["Yalan söyle: \"Sığır çobanıyım.\"", func():
						Game.add_honor(-10)
						hud.dialog("Şerif Amos Reed", "Hı hı. Çoban... Peki çoban, Kızıl Kanyon'daki haydutları temizlemek ister misin? 25 dolar ödül var. Yapmazsan seni bir daha kasabamda görmeyeyim.", [["Hallederim.", func(): _to_bandits()]])],
				])
			else:
				_sheriff_default()
		"doctor":
			hud.open_shop("Doktor Harlow", ["bandaj", "tonik", "bitki_iksiri"], {"civanpercemi": 2, "ginseng": 5, "adacayi": 1})
		"store":
			hud.open_shop("Genel Mağaza", ["konserve", "kuru_et", "kahve", "kibrit", "mermi", "bandaj", "battaniye", "tonik", "solucan", "havuc", "bandana", "firca"],
				{"deri_kotu": 4, "deri": 9, "deri_iyi": 18, "efsane_post": 80, "pismis_et": 5, "cig_et": 2, "alabalik": 3, "levrek": 4, "yayin": 7,
				"efsane_balik": 70, "cep_saati": 12, "altin_yuzuk": 15, "altin_kulce": 45, "bogurtlen": 1, "post_ceket": 30})
		"gunsmith":
			hud.panels.gunsmith()
		"stranger":
			if not Game.flags.get("stranger_done", false):
				hud.dialog("Gizemli Yabancı", "Senin gibileri bilirim. Gözlerinde ateş var, cebinde değil. Kanyondaki Jesse Holt'u tanırsın değil mi? Onu öldürmek kolay... affetmek zor.", [
					["Jesse'yi neden anıyorsun?", func(): hud.dialog("Gizemli Yabancı", "Çünkü yakında kararı sen vereceksin. Al şunu, gecenin soğuğunda işine yarar.", [["Teşekkürler.", func():
						Game.flags["stranger_done"] = true
						Game.add_item("battaniye", 1)]])],
					["Uzak dur benden.", func(): Game.flags["stranger_done"] = true],
				])
			else:
				hud.dialog("Gizemli Yabancı", "Rüzgâr dönüyor, Wade.", [["...", func(): pass]])
		"bartender":
			hud.dialog("Barmen Gus", "Viski 1 dolar, laf ücretsiz. Ne istersin?" + _mem("bartender"), [
				["Kart masasına otur (Blackjack)", func(): hud.panels.blackjack()],
				["Sıcak yemek ($2)", func():
					if Game.money >= 2:
						Game.add_money(-2); Game.hunger = minf(100, Game.hunger + 60); Game.warmth = minf(100, Game.warmth + 10); Game.stats_changed.emit()
					else: Game.notify.emit("$2 gerekli", "warn")],
				["Viski ver ($1)", func():
					if Game.money >= 1:
						Game.add_money(-1); Game.warmth = minf(100, Game.warmth + 25); Game.stamina = minf(100, Game.stamina + 15); Game.stats_changed.emit()
						hud.dialog("Barmen Gus", "Afiyet olsun. Kanyondaki haydutlar geçen gün buraya da uğradı. Biri Jesse diye bağırıyordu.", [["İlginç.", func(): pass]])
					else:
						hud.dialog("Barmen Gus", "Paran yoksa su iç.", [["...", func(): pass]])],
				["Sadece bakıyorum.", func(): pass],
			])
		"jesse":
			_jesse_choice()

func _to_bandits() -> void:
	Game.world.hud.banner("GÖREV TAMAMLANDI", "Dust Hollow")
	_start("eski_dostlar")

func _jesse_choice() -> void:
	var hud = Game.world.hud
	if Game.quest_id != "eski_dostlar" or Game.quest_step != 2:
		return
	hud.dialog("Jesse Holt", "Wade! Dur, vurma! Biz... biz kardeş gibiydik. Silas beni zorladı. Erzağınız sandıkta, hepsi orada. Silas batıya, dağlara kaçtı.", [
		["Bağışla: \"Git, bir daha karşıma çıkma.\"", func():
			Game.add_honor(20); Game.flags["jesse"] = "affedildi"
			_jesse_leave(true)
			hud.dialog("Jesse Holt", "Bunu unutmayacağım Wade. Asla.", [["Git.", func(): _after_jesse()]])],
		["Şerife teslim et (+$25)", func():
			Game.add_honor(10); Game.flags["jesse"] = "teslim"
			Game.add_money(25)
			_jesse_leave(false)
			hud.dialog("Jesse Holt", "Kanun mu... Pekâlâ. Belki de hak ettim.", [["Yürü.", func(): _after_jesse()]])],
		["İnfaz et", func():
			Game.add_honor(-25); Game.flags["jesse"] = "olduruldu"
			Audio.play("gunshot")
			if jesse and is_instance_valid(jesse):
				jesse.die()
			_after_jesse()],
	])

func _jesse_leave(run: bool) -> void:
	if jesse and is_instance_valid(jesse):
		var j = jesse
		j.state = Bandit.DEAD
		j.get_node("CollisionShape3D").disabled = true
		var tw := j.create_tween()
		tw.tween_property(j, "global_position", j.global_position + j.global_basis.z * (35.0 if run else 3.0), 6.0 if run else 1.0)
		tw.tween_callback(j.queue_free)

func _after_jesse() -> void:
	Game.quest_step = 3
	Game.quest_changed.emit()

func open_chest() -> void:
	if Game.quest_id == "eski_dostlar" and Game.quest_step == 3:
		Game.add_money(30)
		Game.add_item("konserve", 3)
		Game.add_item("kahve", 2)
		Game.add_item("mermi", 12)
		Game.add_item("mektup", 1)
		Game.add_money(25 if not Game.flags.get("jesse", "") == "teslim" else 0)
		_advance()
	elif not Game.flags.get("chest_looted", false) and Game.quest_id == "serbest":
		Game.notify.emit("Sandık boş", "warn")
	else:
		Game.notify.emit("Sandık kilitli. Önce haydutlarla ilgilen.", "warn")

func _ending() -> void:
	var hud = Game.world.hud
	var j: String = Game.flags.get("jesse", "")
	var txt := "Erzakları geri getirdin. "
	match j:
		"affedildi": txt += "Jesse'yi bağışladın... Belki de içindeki adam hâlâ yaşıyor."
		"teslim": txt += "Jesse'yi kanuna teslim ettin. Şerif sözünü tuttu, adın temizlendi."
		"olduruldu": txt += "Jesse'yi öldürdün. Kardeşin gibiydi Wade... Bu kan kolay temizlenmez."
	if Game.honor >= 25: txt += "\n\nEzra gülümsüyor: \"Senden umudum vardı.\""
	elif Game.honor <= -15: txt += "\n\nEzra gözlerini kaçırıyor: \"Silas'a benzemeye başladın.\""
	hud.dialog("Ezra Bell", txt + "\n\nOkuduğun mektup... Silas batıda, Karlı Tepeler'de yeni bir iş planlıyor. Bu iş bitmedi.", [
		["Bitmedi.", func():
			Game.add_honor(5)
			hud.chapter_end(Game.honor)
			Game.unlock("bolum1")
			_set_quest("serbest", 0)],
	])

func _mem(id: String) -> String:
	if Game.flags.get("npc_mem", {}).get(id, "") == "saldiri":
		return "\n\n[color=#ff9070](Sana soğuk bakıyor: saldırını unutmadı.)[/color]"
	return ""

func _sheriff_default() -> void:
	var hud = Game.world.hud
	var opts := []
	if Law.wanted > 0:
		opts.append(["Teslim ol", func(): Law.surrender()])
	if Law.bounty > 0:
		opts.append(["Başımdaki ödülü öde ($%d)" % Law.bounty, func():
			if Law.pay_bounty():
				hud.dialog("Şerif Amos Reed", "Borcun kapandı. Temiz bir sayfa aç evlat.", [["Açacağım.", func(): pass]])])
	var b: Dictionary = Events.bounty
	if not b.is_empty():
		opts.append(["Ödül avını teslim et (%s)" % b.ad, func():
			var r := Events.deliver_bounty()
			if r > 0:
				hud.dialog("Şerif Amos Reed", "İyi iş. Al ödülünü: $%d. Panoda yenileri var." % r, [["Teşekkürler.", func(): pass]])
			else:
				hud.dialog("Şerif Amos Reed", "Getirdiğin bir şey yok. Diri getirirsen tam ödül, ölüyse rozetini getir.", [["Tamam.", func(): pass]])])
	opts.append(["İlan panosuna bak", func(): hud.panels.bounty_board()])
	opts.append(["Şerif.", func(): pass])
	var line: String = ["Kasabamda sorun istemem.", "Kanyon yolunda dikkatli ol.", "Onurlu adam, kanunu korkmadan selamlar."][randi() % 3]
	if Law.bounty > 0: line = "Başında $%d ödül var. Ya ödersin ya da hücreyi boylarsın." % Law.bounty
	elif Game.honor >= 40: line = "Callahan. Seninle gurur duyuyorum. Kasaba sana borçlu."
	hud.dialog("Şerif Amos Reed", line + _mem("sheriff"), opts)
