#!/usr/bin/env bash
# Yeni oyun sürümü yayınlar: oyun paketini dışa aktarır ve GitHub Release olarak yükler.
# Launcher açılışta bu sürümü görür ve "Oyun güncelleniyor" diyerek indirir.
# Kullanım: tools/release.sh v1.0.1 "Değişiklik notları"
set -euo pipefail
VER="${1:?sürüm gerekli, ör. v1.0.1}"
NOTES="${2:-Yeni sürüm}"
GODOT="${GODOT:-godot}"
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
OUT="$ROOT/build/release/$VER"
mkdir -p "$OUT"
"$GODOT" --headless --editor --quit --path "$ROOT/game" >/dev/null 2>&1 || true
"$GODOT" --headless --path "$ROOT/game" --export-pack "Windows Desktop" "$OUT/KizilVadiOyun.pck"
cp "$ROOT/launcher/assets_manifest.json" "$OUT/assets_manifest.json"
gh release create "$VER" "$OUT/KizilVadiOyun.pck" "$OUT/assets_manifest.json" \
  --repo taha123123224/kizilvadi --title "Kızıl Vadi $VER" --notes "$NOTES"
echo "Yayınlandı: $VER"
