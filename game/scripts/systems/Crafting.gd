class_name Crafting
extends RefCounted
## Üretim tarifleri. girdi: [[["alternatif", "id"], adet], ...]

const RECIPES := [
	{"id": "pismis_et", "ad": "Pişmiş Geyik Eti", "girdi": [[["cig_et"], 1]], "cikti": {"pismis_et": 1}, "ates": true},
	{"id": "pismis_balik", "ad": "Pişmiş Balık", "girdi": [[["alabalik", "levrek", "yayin"], 1]], "cikti": {"pismis_balik": 1}, "ates": true},
	{"id": "kuru_et", "ad": "Kurutulmuş Et (saklanır)", "girdi": [[["cig_et"], 2], [["adacayi"], 1]], "cikti": {"kuru_et": 3}, "ates": true},
	{"id": "guvec", "ad": "Kamp Güveci", "girdi": [[["konserve"], 1], [["cig_et", "alabalik", "levrek"], 1], [["bogurtlen"], 2]], "cikti": {"guvec": 1}, "ates": true},
	{"id": "odak_iksiri", "ad": "Ginseng Toniği", "girdi": [[["ginseng"], 2], [["kahve"], 1]], "cikti": {"odak_iksiri": 1}, "ates": true},
	{"id": "bitki_iksiri", "ad": "Şifalı Bitki İksiri", "girdi": [[["civanpercemi"], 3], [["matara_dolu"], 1]], "cikti": {"bitki_iksiri": 1, "matara_bos": 1}, "ates": false},
	{"id": "ok", "ad": "Ok (6 adet)", "girdi": [[["odun"], 1]], "cikti": {"ok": 6}, "ates": false},
	{"id": "bandaj", "ad": "Bandaj (battaniyeden 4)", "girdi": [[["battaniye"], 1]], "cikti": {"bandaj": 4}, "ates": false},
	{"id": "post_ceket", "ad": "Kürk Ceket", "girdi": [[["deri_iyi"], 2], [["deri", "deri_iyi"], 1]], "cikti": {"post_ceket": 1}, "ates": false},
	{"id": "efsane_ceket", "ad": "Ak Geyik Ceketi", "girdi": [[["efsane_post"], 1], [["deri_iyi"], 1]], "cikti": {"efsane_ceket": 1}, "ates": false},
]

static func input_text(r: Dictionary) -> String:
	var parts := []
	for g in r.girdi:
		var names := []
		for id in g[0]: names.append(Game.ITEMS[id].ad)
		parts.append("%d× %s" % [g[1], " / ".join(names)])
	return ", ".join(parts)

## Karşılanamayan ilk koşulun açıklaması ("" = üretilebilir)
static func missing(r: Dictionary, near_fire: bool) -> String:
	if r.ates and not near_fire:
		return "Yanan bir kamp ateşi gerekli"
	for g in r.girdi:
		var have := 0
		for id in g[0]: have += Game.count(id)
		if have < int(g[1]):
			return "Eksik: " + Game.ITEMS[g[0][0]].ad
	return ""

static func craft(r: Dictionary, near_fire: bool) -> bool:
	if missing(r, near_fire) != "":
		return false
	for g in r.girdi:
		var need: int = g[1]
		for id in g[0]:
			var take := mini(need, Game.count(id))
			if take > 0:
				Game.remove_item(id, take)
				need -= take
			if need <= 0: break
	for id in r.cikti:
		Game.add_item(id, r.cikti[id])
	Game.stat_add("uretim")
	if r.id == "pismis_et":
		Story.on_event("meat_cooked", {"n": 1})
	Audio.play("pickup", -4.0, 0.9)
	return true
