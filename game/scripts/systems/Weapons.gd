class_name Weapons
extends RefCounted
## Silah tanımları. hasar: tam sayı (geyik 2, haydut 3 can).
## sessiz: av hayvanlarını ve haydutları uyarmaz. kalite: post kalitesine etkisi (0-2).

const DEFS := {
	"yumruk":     {"ad": "Yumruk", "tur": "yakin", "hasar": 1, "menzil": 1.8, "cd": 0.55, "fiyat": 0},
	"bicak":      {"ad": "Av Bıçağı", "tur": "yakin", "hasar": 2, "menzil": 2.0, "cd": 0.5, "fiyat": 8},
	"revolver":   {"ad": "Cattleman Revolver", "tur": "atesli", "mermi": "mermi", "sarjor": 6, "hasar": 1, "cd": 0.42, "dolum": 1.6,
				   "tepme": 0.028, "sapma": 0.004, "menzil": 220.0, "ses": 1.0, "kalite": 1, "fiyat": 0},
	"karabina":   {"ad": "Lancaster Karabina", "tur": "atesli", "mermi": "tufek_mermisi", "sarjor": 10, "hasar": 2, "cd": 0.62, "dolum": 2.4,
				   "tepme": 0.035, "sapma": 0.002, "menzil": 320.0, "ses": 0.85, "kalite": 2, "fiyat": 48},
	"tufek":      {"ad": "Rolling Block Tüfeği", "tur": "atesli", "mermi": "tufek_mermisi", "sarjor": 1, "hasar": 5, "cd": 1.2, "dolum": 1.8,
				   "tepme": 0.07, "sapma": 0.0005, "menzil": 600.0, "ses": 0.7, "kalite": 2, "fiyat": 85, "durbun": true},
	"av_tufegi":  {"ad": "Çift Namlulu Av Tüfeği", "tur": "atesli", "mermi": "sacma", "sarjor": 2, "hasar": 1, "saçma": 7, "cd": 0.5, "dolum": 2.0,
				   "tepme": 0.09, "sapma": 0.045, "menzil": 45.0, "ses": 0.75, "kalite": 0, "fiyat": 55},
	"yay":        {"ad": "Av Yayı", "tur": "atesli", "mermi": "ok", "sarjor": 1, "hasar": 3, "cd": 0.9, "dolum": 0.7,
				   "tepme": 0.0, "sapma": 0.003, "menzil": 140.0, "sessiz": true, "kalite": 2, "fiyat": 24},
	"olta":       {"ad": "Olta", "tur": "olta", "fiyat": 12},
}

const ORDER := ["yumruk", "bicak", "revolver", "karabina", "tufek", "av_tufegi", "yay", "olta"]

static func ad(id: String) -> String:
	return DEFS.get(id, {"ad": id}).ad

static func clip_size(id: String) -> int:
	return int(DEFS.get(id, {}).get("sarjor", 0))
