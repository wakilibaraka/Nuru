#!/usr/bin/env bash
# Playback benchmark:
#   1. real Lumix 10-bit HEVC open gate clip (raw)
#   2. 4:2:2 10-bit H.264 clip (raw)
#   3. real Lumix clip with official V-Log -> V-709 33^3 LUT + grade (Slice 2.2 gate)
# Usage: scripts/playback-benchmark.sh [max-seconds]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAX_SECONDS="${1:-10}"

REAL="$ROOT/test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4"
CLIP422="$ROOT/test-media/synthetic/S5II_4K_10bit_422.MOV"
LUT="$ROOT/test-media/luts/VLog_to_V709_forV35_ver100.cube"
ANAM="$ROOT/test-media/synthetic/anamorphic_1.6x_squeezed_1920x1280.MOV"

[ -s "$REAL" ] || { echo "Missing $REAL — run scripts/prepare-test-media.sh"; exit 2; }
[ -s "$CLIP422" ] || { echo "Missing $CLIP422 — run scripts/prepare-test-media.sh"; exit 2; }

cd "$ROOT/macos-app"
swift build -c release --product nuru-bench
BIN=".build/release/nuru-bench"

"$BIN" "$REAL" "$MAX_SECONDS"
echo
"$BIN" "$CLIP422" "$MAX_SECONDS"
if [ -s "$LUT" ]; then
    echo
    "$BIN" "$REAL" "$MAX_SECONDS" --lut "$LUT" --grade
else
    echo "No V-Log LUT at $LUT — run scripts/prepare-test-media.sh"
fi
if [ -s "$ANAM" ]; then
    echo
    "$BIN" "$ANAM" "$MAX_SECONDS" --desqueeze 1.6
else
    echo "No anamorphic fixture at $ANAM — run scripts/prepare-test-media.sh"
fi
