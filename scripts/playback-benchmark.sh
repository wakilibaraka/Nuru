#!/usr/bin/env bash
# Slice 2.1 playback benchmark: real Lumix 10-bit HEVC + synthetic 4:2:2 10-bit.
# Usage: scripts/playback-benchmark.sh [max-seconds]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
MAX_SECONDS="${1:-10}"

cd "$ROOT/macos-app"
swift build -c release --product nuru-bench
BIN=".build/release/nuru-bench"

"$BIN" "$ROOT/test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4" "$MAX_SECONDS"
echo
"$BIN" "$ROOT/test-media/synthetic/S5II_4K_10bit_422.MOV" "$MAX_SECONDS"
