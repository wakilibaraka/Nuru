#!/usr/bin/env bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Slice 3.1: timeline scrub benchmark. Builds a multi-clip timeline from the
# real Lumix clip, plays it in real time, then measures seek-to-frame latency.
# Usage: scripts/timeline-benchmark.sh [clip-count] [seek-count]
set -euo pipefail

ROOT="$(cd "$(dirname "$0")/.." && pwd)"
CLIPS="${1:-12}"
SEEKS="${2:-12}"
REAL="$ROOT/test-media/kioo-live/Movies/Kioo/Camera/P1011097.MP4"

if [ ! -s "$REAL" ]; then
    echo "Missing $REAL — run scripts/prepare-test-media.sh first"
    exit 2
fi

swift build --package-path "$ROOT/macos-app" -c release --product nuru-bench
BIN="$(swift build --package-path "$ROOT/macos-app" -c release --show-bin-path)/nuru-bench"

echo "Timeline benchmark: $CLIPS clips from $(basename "$REAL"), $SEEKS seeks"
"$BIN" "$REAL" --timeline "$CLIPS" --seeks "$SEEKS"
