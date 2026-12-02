# Kızıl Vadi — Kalıcı Geliştirme Listesi

Bu dosya her oturumda güncellenir. Kaldığımız yerden devam etmek için önce buraya bakılır.
Durum: ✅ çalışıyor ve testli · 🟡 kısmen var · ⬜ henüz yok

Motor: Godot 4.7.2 (Forward+, Jolt). Mimari: autoload yöneticiler (Game, Story, Law, Events, Audio, AssetDB),
sistem sınıfları (`scripts/systems`), aktörler (`scripts/actors`), dünya (`scripts/world`), arayüz (`scripts/ui`).
Testler: `-- --autostart --test` (hikâye), `-- --autostart --systest` (52 sistem testi), `-- --autostart --shot13` (arayüz görüntüleri).

Gerçekçi not: RDR2 yüzlerce kişilik ekiplerin 8 yılda yaptığı bir oyun. Burada hedef, aynı sistem derinliğine
faz faz yaklaşmak; her faz oynanabilir ve testli bir güncelleme olarak launcher'a gider.

## Faz 0 — Temel (v1.0–v1.2) ✅
- ✅ Ana menü, yeni oyun, devam, ayarlar, kontroller, giriş sineması, öğretici ipuçları
- ✅ 1 km² prosedürel harita: dağlar, kanyon, nehir vadisi, çöl, orman; 7 katmanlı PBR arazi (Poly Haven)
- ✅ Sky3D gün/gece, bulutlar, hava durumu (açık/bulutlu/sis/yağmur/fırtına), ıslak yüzeyler
- ✅ Bölüm 1 hikâyesi (5 görev, seçimler, Jesse kararı, onura bağlı son)
- ✅ Hayatta kalma: açlık, susuzluk, ısı, enerji, sağlık; kamp ateşi, pişirme, uyku
- ✅ Av (geyik), at (çağırma, binme, dörtnala), kasaba, haydut kampı, dükkânlar
- ✅ Launcher (otomatik güncelleme), kurulum sihirbazı, GitHub Actions sürüm yayını

## Faz 1 — Çekirdek oyun sistemleri (v1.3.0) ✅
- ✅ Silahlar: revolver, karabina, Rolling Block tüfeği (dürbünlü hassasiyet), av tüfeği (saçma), yay (sessiz), bıçak, yumruk, olta
- ✅ Silah çarkı (Q, zaman yavaşlar), tekerlekle değiştirme, X ile kılıf; mühimmat türleri; tepme, sapma, hareket cezası
- ✅ Silah yıpranması (yağmurda hızlı), tutukluk, silah yağı ve silahçıda bakım
- ✅ Odak (V): yavaş zaman, sapma azalır, gösterge + Ginseng Toniği
- ✅ Yakın dövüş (F), çömelerek bıçakla gizli infaz, nişandayken yana atılma (Boşluk)
- ✅ Kanun: suç türleri, tanık sistemi (tanık susturulursa rapor yok), aranma seviyesi 1–3, kanun memurları ve takviye,
     kaçış (mesafe/süre), teslim olma (T), ödül ödeme, hapis (gün atlar), ölünce ödül tahsili, kasabada tanınma
- ✅ Bandana (G): maskeli suçlarda kalıcı ödül yazılmaz
- ✅ İtibar: Dust Hollow ve kanun itibarı; onur + itibar dükkân fiyatlarını değiştirir; NPC'ler saldırıyı hatırlar
- ✅ NPC günlük programları: mağazacı, doktor, silahçı, barmen, şerif, Ezra, Lottie (iş, mola, salon, gece eve giriş)
- ✅ Kasaba sakinleri (8): sabah çıkış, gün içi dolaşma, akşam salon, gece ev; yağmurda saçak altı; silah sesinde kaçış;
     selamlama / kışkırtma / soygun; tanıklık; ölüm = cinayet
- ✅ Dinamik olaylar (tekrar önleyici kuyruk): yaralı yolcu, pusu, gezgin satıcı (karaborsa), soyulan yolcu, kayıp yolcu (eşlik), düello
- ✅ Ödül avcılığı: ilan panosu (günlük 3 ilan), saklanma yerleri, teslim olan hedef, bağlayıp götürme, diri/ölü ödül
- ✅ Balıkçılık: 3 tür + efsanevi balık, yem/yapay yem, saat ve hava etkisi, vuruş + gerilim/sarma mini oyunu, ağırlık rekoru
- ✅ Bitki toplama (adaçayı, civanperçemi, ginseng, böğürtlen; biyoma göre; yeniden büyür)
- ✅ Üretim (K): 10 tarif — pişirme, et kurutma, güveç, iksirler, ok, bandaj, kürk ceket, efsanevi ceket
- ✅ Post kalitesi (silaha ve atış sayısına göre 3 kademe), efsanevi Ak Geyik
- ✅ Dinçlik/yorgunluk ve uyku (kamp ateşi, çadır, otel), çöl sıcağı, yük ağırlığı ve kapasite
- ✅ At: 4 ırk (hız/dayanıklılık), bağ seviyesi 0–4 (sürüş, fırçalama, besleme), kir, adım/tırıs/dörtnala, arazi ve su yavaşlatır,
     silah sesinde ürkme, ıslık menzili; ahırda satın alma/değiştirme
- ✅ Kamp: bağış ve erzak, 3 seviye, sabah erzak payı
- ✅ Blackjack (salon), düello mini oyunu
- ✅ Günlük (J): görevler, yan işler, karakter, kanun kaydı, silahlar, at, istatistikler, 17 başarım
- ✅ 4 kayıt yuvası (otomatik + 3 elle), yuva bilgisi; tüm yeni sistemler kayda dahil
- ✅ Grafik ön ayarları: Düşük, Orta, Yüksek, Ultra, Sinematik

## Faz 2 — Dünya ve ulaşım (sonraki) ⬜
- ⬜ İkinci kasaba + köy + maden + mağara; terk edilmiş yerleşim; göl ve bataklık bölgesi
- ⬜ Demiryolu: işleyen tren, istasyonlar, tren soygunu
- ⬜ Posta arabası ve at arabası (sürülebilir), yolcu taşıma işi
- ⬜ Girilebilir binalar (salon, mağaza, otel iç mekânları), kapılar, oturma, yatakta uyuma animasyonu
- ⬜ Çekmece/dolap arama, belge okuma, ipucu inceleme
- ⬜ Kar ve kum fırtınası, bölgesel sıcaklık, mevsim

## Faz 3 — Hikâye ve sinematik ⬜
- ⬜ Bölüm 2 ve 3 (Silas Crane'in peşinde), tren ve banka soygunu görevleri, gizlilik ve takip görevleri, başarısızlık durumları
- ⬜ Karaktere özel kamp görevleri, kamp sohbetleri, kamp savunması, kamp taşıma
- ⬜ Sinematik kamera sahneleri, diyalog senkronu, yüz ifadeleri

## Faz 4 — Derinlik ⬜
- ⬜ Avcı hayvanlar (kurt, puma, ayı), sürü davranışı, ayak izi ve kan izi takibi, koku/rüzgâr
- ⬜ Poker, domino, bıçak oyunu, at yarışı, atış yarışmaları
- ⬜ Siper sistemi, düşman siper kullanımı, at üstünde savaş, ikili tabanca
- ⬜ Silah özelleştirme, kıyafet değiştirme, at heybesi ayrı envanter
- ⬜ Hazine zincirleri, koleksiyonlar, fotoğraf modu

## Faz 5 — Görsel/ses kalitesi ⬜
- ⬜ Kasaba binalarının mesh birleştirmesi (çizim sayısı), daha iyi bina modelleri
- ⬜ Gerçekçi at/geyik modelleri, yüz/cilt dokuları, saç
- ⬜ Dinamik müzik, ortam sesleri, seslendirme

## Bilinen sınırlar
- Testler yazılımsal render ile yapılıyor; gerçek ekran kartında FPS kullanıcıdan ölçülüyor (F3).
- Yakın dövüş animasyonu prosedürel kol hareketi (ayrı yumruk animasyonu henüz yok).
