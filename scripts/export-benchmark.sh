#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Slice 5.1: export benchmark. Exports the real Lumix clip with the V-Log LUT
# + grade baked in, once as HEVC 10-bit MOV and once as H.264 MP4, and checks
# the output codec/pixel format with ffprobe.
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
REAL="$ROOT/test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4"
LUT="$ROOT/test-media/luts/VLog_to_V709_forV35_ver100.cube"
OUT_DIR="$ROOT/test-media/export-bench"

if [ ! -s "$REAL" ]; then
    echo "Missing $REAL — run scripts/prepare-test-media.sh first"
    exit 2
fi
mkdir -p "$OUT_DIR"

swift build --package-path "$ROOT/macos-app" -c release --product nuru-bench
BIN="$(swift build --package-path "$ROOT/macos-app" -c release --show-bin-path)/nuru-bench"

EXTRA=()
[ -s "$LUT" ] && EXTRA+=(--lut "$LUT" --grade)

echo "== HEVC 10-bit MOV (V-Log LUT + grade baked in)"
"$BIN" "$REAL" "${EXTRA[@]}" --export hevc "$OUT_DIR/export_hevc10.mov"
echo "  codec: $(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,profile,pix_fmt,width,height -of csv=p=0 "$OUT_DIR/export_hevc10.mov")"
echo "  audio: $(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,channels,sample_rate -of csv=p=0 "$OUT_DIR/export_hevc10.mov" 2>/dev/null || echo none)"

echo
echo "== H.264 MP4 (V-Log LUT + grade baked in)"
"$BIN" "$REAL" "${EXTRA[@]}" --export h264 "$OUT_DIR/export_h264.mp4"
echo "  codec: $(ffprobe -v error -select_streams v:0 -show_entries stream=codec_name,profile,pix_fmt,width,height -of csv=p=0 "$OUT_DIR/export_h264.mp4")"
echo "  audio: $(ffprobe -v error -select_streams a:0 -show_entries stream=codec_name,channels,sample_rate -of csv=p=0 "$OUT_DIR/export_h264.mp4" 2>/dev/null || echo none)"
