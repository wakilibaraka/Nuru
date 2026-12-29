#!/usr/bin/env bash
# Verify the Kioo <-> Nuru handoff contract end-to-end.
set -euo pipefail

KIOO_DIR="${KIOO_DIR:-/Users/baraka/Desktop/Lumix/lumix_monitor}"
NURU_DIR="${NURU_DIR:-/Users/baraka/Desktop/Lumix/Nuru}"

echo "=== Kioo contract tests ==="
(cd "$KIOO_DIR" && flutter test test/slice611_test.dart test/multi_camera_test.dart test/cloud_sync_test.dart test/plugin_manifest_test.dart test/slice112_director_mode_test.dart test/slice113_voice_presets_test.dart test/slice114_exif_watermark_looks_test.dart test/slice115_handoff_l10n_desktop_test.dart test/slice116_ui_ergonomics_test.dart)

echo "=== Nuru Rust core tests ==="
(cd "$NURU_DIR" && cargo test --manifest-path core-rs/Cargo.toml)

echo "=== Nuru Swift tests ==="
(cd "$NURU_DIR" && swift test --package-path macos-app)

echo "HANDOFF CONTRACT OK"
