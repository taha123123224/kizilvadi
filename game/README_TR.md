# KIZIL VADİ — Bölüm 1: Kül ve Toz

1899'da geçen, RDR2 esinli, hikâyeli bir western hayatta kalma oyunu (Godot 4.7, 3D).

## 1) Kurulum (5 dakika)

1. **Godot 4.7.2** indir (standart sürüm, .NET değil): https://godotengine.org/download
2. Bu klasördeki **`tools/ASSETLERI_INDIR.bat`** dosyasına çift tıkla.
   Poly Haven'dan (CC0) gerçekçi 2K arazi/ahşap dokuları ve 60'tan fazla 3D model iner:
   çam ve kuru ağaçlar, kayalar, kaya duvarları, sukulentler, çimen öbekleri, kamp ateşi çukuru,
   varil, sandık, fener, balta, kova, masa, sandalye, sallanan sandalye ve daha fazlası. İndirme yaklaşık 300–600 MB tutar.
   - 4 GB ekran kartı için modeller 1K iner. Daha yüksek kalite için PowerShell'de: `tools\indir.ps1 -ModelRes 2k`
3. Godot'yu aç → **İçe Aktar** → bu klasördeki `project.godot` dosyasını seç.
   İlk açılışta dosyalar içe aktarılır (birkaç dakika sürebilir).
4. **F5** ile oyna. Ana menünün altında kaç Poly Haven asset'inin yüklendiği yazar.

> Asset'leri indirmeden de oyun çalışır, ama basit yedek modeller ve dokular görünür.

## 2) Kontroller

| Tuş | İşlev |
|---|---|
| WASD | Hareket |
| Shift | Koş / atla dörtnala |
| Alt | Yürü |
| Boşluk | Zıpla |
| Sağ tık | Nişan al |
| Sol tık | Ateş et |
| R | Şarjör doldur |
| E | Etkileşim (konuş, topla, ata bin/in, su iç) |
| H | Atı ıslıkla çağır |
| Tab / I | Heybe (envanter) |
| M | Harita |
| 1 / 2 / 3 / 4 | Yiyecek / matara / bandaj-tonik / kahve |
| F5 / F9 | Hızlı kayıt / yükleme |
| Esc | Duraklat, ayarlar |

## 3) Oyunda neler var

- **1 km²'lik açık dünya:** batıda çamlı tepeler, kuzeyde sarp dağlar, ortada nehir vadisi ve altın otlaklar,
  doğuda kızıl çöl, mesalar ve Kızıl Kanyon. Tümü prosedürel; arazi 7 katmanlı PBR shader ile boyanıyor
  (eğime göre triplanar kaya, yol, nehir çakılı, yağmurda ıslak zemin).
- **Sky3D** ile gerçek güneş/ay hareketi, yıldızlar, hacimsel bulutlar. Bir oyun günü 24 dakika sürüyor.
- **Dinamik hava:** açık, bulutlu, sisli (şafak sisi), yağmurlu, fırtına (şimşek + gök gürültüsü).
- **Hayatta kalma:** sağlık, tokluk, su, enerji, vücut ısısı. Gece ve yağmur üşütür, kamp ateşi ısıtır.
- **Hayatta kalma kiti:** bandaj, tonik, matara (nehir/kuyudan doldurulur), kibrit, odun, konserve,
  kurutulmuş et, kahve, yün battaniye, revolver mermisi.
- **Avcılık:** geyik sürüleri ürker ve kaçar. Vur, postunu yüz, eti ateşte pişir, postu sat.
- **At (Kestane):** ıslıkla gelir, dörtnala koşar, kendi dayanıklılığı var.
- **Mekânlar:** kamp, Dust Hollow kasabası (mağaza, salon, şerif, doktor, otel, banka, kilise, su kulesi, kuyu),
  terk edilmiş çiftlik, haydut kampı.
- **Hikâye:** 5 görev, seçimli diyaloglar, onur sistemi, Jesse Holt'un kaderini sen belirliyorsun
  (bağışla / teslim et / infaz et). Son, onuruna göre değişiyor.
- **Ayarlar:** 4 grafik kalitesi (Düşük ayarı RX 6500 XT için akıcı olacak şekilde ayarlandı), fare hassasiyeti, ses, FOV.

## 4) Daha da güzelleştirmek için (önerilen kaynaklar)

- **Karakter modeli:** şu an üç.js örneklerindeki Mixamo "Soldier" modeli kullanılıyor (animasyonlu ama western değil).
  mixamo.com'dan kovboy tarzı bir karakter ve Idle/Walk/Run animasyonları indirip `scripts/actors/Rig.gd`
  içindeki `HUMAN` yolunu değiştir. Animasyon adları `Idle`, `Walk`, `Run` olmalı.
- **At ve geyik:** three.js örneklerindeki galop animasyonlu at modeli kullanılıyor; geyik bu modelin küçültülmüş,
  boynuz eklenmiş hâli. Gerçekçi bir at paketiyle (bkz. Fab/CGTrader) `Rig.gd` içindeki `HORSE` yolunu değiştirebilirsin.
- **Sesler:** `assets/audio` içindeki sesler prosedürel olarak üretildi. Sonniss GDC paketinden (ücretsiz, telifsiz)
  aynı isimle (`gunshot.wav`, `fire_loop.wav`, `rain_loop.wav`, `wind_loop.wav`, `river_loop.wav`, `hoof.wav` ...)
  değiştirmen yeterli: https://gdc.sonniss.com
- **Megascans:** Fab'de artık ücretsiz. İstersen `assets/polyhaven/textures/<id>/albedo.jpg, normal.jpg, rough.jpg`
  düzeninde istediğin dokuyu koyabilirsin; `scripts/autoload/AssetDB.gd` içindeki ID'leri değiştir.

## 5) Proje yapısı

```
scripts/autoload/  Game (durum, envanter, kayıt), AssetDB (asset yükleyici), Audio
scripts/world/     World, Terrain, Vegetation, GrassField, Water, Weather, Locations, Campfire
scripts/actors/    Player, Horse, Animal, NPC, Bandit, Rig
scripts/story/     Story (görevler ve diyaloglar)
scripts/ui/        HUD (tüm arayüz)
shaders/           terrain, grass, water
tools/             ASSETLERI_INDIR.bat, indir.ps1, AutoTest.gd
```

Otomatik test: `godot --path . -- --autostart --test` (hikâyeyi baştan sona oynatır).
