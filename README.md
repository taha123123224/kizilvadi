# Kızıl Vadi

1899'da geçen, RDR2 esinli, hikâyeli bir western hayatta kalma oyunu (Godot 4.7.2, 3D).

## Oynamak
[Releases](../../releases) sayfasındaki ilk paketi indir, klasörü çıkar ve `KizilVadi.exe` dosyasına çift tıkla.
Launcher güncellemeleri ve Poly Haven (CC0) asset'lerini otomatik indirir.

## Depo yapısı
| Klasör | İçerik |
|---|---|
| `game/` | Oyunun Godot projesi (dünya, karakterler, hikâye, arayüz) |
| `launcher/` | Launcher: güncelleme kontrolü, asset indirme, oyunu başlatma |
| `tools/release.sh` | Yeni sürüm yayınlar (`KizilVadiOyun.pck` + `assets_manifest.json`) |

## Güncelleme nasıl çalışır
1. `tools/release.sh v1.0.1 "notlar"` → GitHub Release oluşturulur.
2. Oyuncu `KizilVadi.exe`'yi açar → launcher `releases/latest`'i okur → sürüm farklıysa
   `data/KizilVadiOyun.pck` indirilir ("Oyun güncelleniyor").
3. Eksik Poly Haven dokuları/modelleri `assets/polyhaven/` altına indirilir.
4. OYNA → `data/KizilVadiOyun.exe` başlar (yanındaki .pck otomatik yüklenir).

Lisanslar için `game/CREDITS.md` dosyasına bak.
