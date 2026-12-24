# SPDX-License-Identifier: GPL-3.0-or-later
# Nuru macOS build and checks (replaces the upstream Linux packaging helpers).
.PHONY: build test core manual package

build:
	./scripts/package-app.sh

core:
	./scripts/build-rust-macos.sh

test:
	cargo test --manifest-path core-rs/Cargo.toml
	swift test --package-path macos-app

manual:
	python3 docs/manual/scripts/build_manual.py

package: build
