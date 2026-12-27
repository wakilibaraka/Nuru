#!/usr/bin/env bash
# Build nuru-core for Apple Silicon, generate the Swift bindings (module
# NuruCore), and package the static library as an XCFramework for SwiftPM.
# Usage: scripts/build-rust-macos.sh
set -euo pipefail

ROOT="$(cd "$(dirname "${BASH_SOURCE[0]}")/.." && pwd)"
cd "$ROOT"

TARGET="${TARGET:-aarch64-apple-darwin}"
LIB="core-rs/target/$TARGET/release/libnuru_core.a"
APP="macos-app"
GEN="$APP/Sources/NuruCore/Generated"
BIND_OUT="core-rs/target/uniffi-swift"
HEADERS="core-rs/target/uniffi-headers"
XCFRAMEWORK="$APP/Frameworks/NuruCoreFFI.xcframework"

echo "==> cargo build (release, $TARGET)"
cargo build --manifest-path core-rs/Cargo.toml --release --lib --target "$TARGET"

echo "==> generate Swift bindings, header and modulemap"
rm -rf "$BIND_OUT" "$HEADERS"
mkdir -p "$BIND_OUT" "$HEADERS"
(cd "$ROOT/core-rs" && cargo run --quiet --features uniffi-bindgen --bin uniffi-bindgen-swift -- \
    --swift-sources --headers --modulemap \
    --module-name NuruCoreFFI --modulemap-filename module.modulemap \
    --config "$ROOT/core-rs/uniffi.toml" \
    "$ROOT/$LIB" "$ROOT/$BIND_OUT")

mkdir -p "$GEN" "$APP/Frameworks"
rm -f "$GEN"/*.swift
cp "$BIND_OUT"/*.swift "$GEN/"
cp "$BIND_OUT/NuruCoreFFI.h" "$HEADERS/"
cp "$BIND_OUT/module.modulemap" "$HEADERS/"

echo "==> XCFramework"
rm -rf "$XCFRAMEWORK"
xcodebuild -create-xcframework \
    -library "$LIB" \
    -headers "$HEADERS" \
    -output "$XCFRAMEWORK" >/dev/null

echo "Done:"
echo "  Swift bindings: $GEN"
echo "  XCFramework:    $XCFRAMEWORK"
