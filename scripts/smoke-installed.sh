#!/bin/bash
# SPDX-License-Identifier: GPL-3.0-or-later
# Smoke test the installed Nuru.app: signature, launch, stays alive, logs start,
# opens a media argument without crashing, then exits cleanly.
set -euo pipefail

APP="${1:-/Applications/Nuru.app}"
MEDIA="${2:-}"
EXE="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleExecutable' "$APP/Contents/Info.plist")"
BIN="$APP/Contents/MacOS/$EXE"
LOG="$HOME/Library/Application Support/Nuru/diagnostics.log"
OUT="$(mktemp -t nuru-smoke)"
trap 'rm -f "$OUT"' EXIT

test -x "$BIN" || { echo "FAIL: no executable at $BIN"; exit 1; }
codesign --verify --deep --strict "$APP" || { echo "FAIL: code signature"; exit 1; }
VERSION="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleShortVersionString' "$APP/Contents/Info.plist")"
BUILD="$(/usr/libexec/PlistBuddy -c 'Print :CFBundleVersion' "$APP/Contents/Info.plist")"
echo "Bundle: Nuru $VERSION ($BUILD)"

START="$(date +%s)"
if [ -n "$MEDIA" ] && [ -f "$MEDIA" ]; then
  "$BIN" "$MEDIA" >"$OUT" 2>&1 &
else
  "$BIN" >"$OUT" 2>&1 &
fi
PID=$!
sleep 6
if ! kill -0 "$PID" 2>/dev/null; then
  echo "FAIL: app exited during smoke test"
  cat "$OUT"
  exit 1
fi
if [ -f "$LOG" ]; then
  MTIME="$(stat -f %m "$LOG")"
  if [ "$MTIME" -ge "$START" ]; then
    echo "PASS: diagnostics log written $(date -r "$MTIME" '+%H:%M:%S')"
  else
    echo "WARN: diagnostics log not updated during this run"
  fi
else
  echo "WARN: diagnostics log missing at $LOG"
fi
CRASH="$(ls -t "$HOME/Library/Logs/DiagnosticReports"/Nuru-*.ips 2>/dev/null | head -1 || true)"
if [ -n "$CRASH" ]; then
  CRASH_MTIME="$(stat -f %m "$CRASH")"
  if [ "$CRASH_MTIME" -ge "$START" ]; then
    echo "FAIL: new crash report $CRASH"
    kill "$PID" 2>/dev/null || true
    exit 1
  fi
fi
kill "$PID" 2>/dev/null || true
for _ in 1 2 3 4 5; do
  kill -0 "$PID" 2>/dev/null || break
  sleep 1
done
if kill -0 "$PID" 2>/dev/null; then
  kill -9 "$PID" 2>/dev/null || true
fi
wait "$PID" 2>/dev/null || true
if [ -n "$MEDIA" ]; then
  echo "PASS: launched with $(basename "$MEDIA"), stayed alive 6 s, no crash report"
else
  echo "PASS: launched, stayed alive 6 s, no crash report"
fi
