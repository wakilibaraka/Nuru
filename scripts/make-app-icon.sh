#!/usr/bin/env bash
# Build Nuru's macOS app icon (macos-app/Resources/Nuru.icns) from docs/media/logo.png.
set -euo pipefail
ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
SRC="$ROOT/docs/media/logo.png"
OUT="$ROOT/macos-app/Resources/Nuru.icns"
TMP="$(mktemp -d)"
trap 'rm -rf "$TMP"' EXIT
mkdir -p "$TMP/Nuru.iconset" "$(dirname "$OUT")"
for size in 16 32 128 256 512; do
  sips -s format png -z "$size" "$size" "$SRC" --out "$TMP/Nuru.iconset/icon_${size}x${size}.png" >/dev/null
  double=$((size * 2))
  sips -s format png -z "$double" "$double" "$SRC" --out "$TMP/Nuru.iconset/icon_${size}x${size}@2x.png" >/dev/null
done
iconutil -c icns "$TMP/Nuru.iconset" -o "$OUT"
echo "Built $OUT"
