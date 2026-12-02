#!/usr/bin/env bash
# Yeni sürüm: game/VERSION ve game/CHANGELOG_LATEST.md güncellenip main'e push edilir.
# GitHub Actions (.github/workflows/release.yml) oyunu derler ve Release yayınlar.
# Kullanım: tools/release.sh v1.0.1 "- değişiklik 1" "- değişiklik 2"
set -euo pipefail
VER="${1:?sürüm gerekli, ör. v1.0.1}"; shift
ROOT="$(cd "$(dirname "$0")/.." && pwd)"
printf "%s\n" "$VER" > "$ROOT/game/VERSION"
printf "%s\n" "$@" > "$ROOT/game/CHANGELOG_LATEST.md"
git -C "$ROOT" add game/VERSION game/CHANGELOG_LATEST.md
git -C "$ROOT" commit -m "Sürüm $VER"
git -C "$ROOT" push
echo "Push edildi; GitHub Actions $VER sürümünü yayınlayacak."
