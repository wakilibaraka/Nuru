#!/usr/bin/env bash
# Build the Nuru SwiftUI app and wrap it as macos-app/build/Nuru.app (baraka.nuru.id).
# Usage: scripts/package-app.sh [--run]
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT/macos-app"

swift build -c release --product nuru

APP="$ROOT/macos-app/build/Nuru.app"
rm -rf "$APP"
mkdir -p "$APP/Contents/MacOS" "$APP/Contents/Resources"
cp ".build/release/nuru" "$APP/Contents/MacOS/nuru"
cp "Resources/Info.plist" "$APP/Contents/Info.plist"
if [ -f "Resources/Nuru.icns" ]; then
    cp "Resources/Nuru.icns" "$APP/Contents/Resources/Nuru.icns"
fi
codesign --force --sign - "$APP" >/dev/null 2>&1 || true
/usr/bin/touch "$APP"
echo "Built $APP"

if [ "${1:-}" = "--run" ]; then
    open "$APP"
fi
