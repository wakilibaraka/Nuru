# 1. Quick-Start

## What Nuru is

Nuru (Swahili for *light*) is a native macOS video editor made for footage from the
**Lumix S5II / S5IIX**: 10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K open gate and
anamorphic lenses. It also receives shoot data from the **Kioo** Android field monitor.

## What works today (Slice 1.2)

| Part | Status | Where |
|---|---|---|
| Pure Rust editing core (`nuru-core`) | **Available** | `core-rs/` |
| Undo / redo history stack | **Available** | `core-rs/src/history.rs` |
| Swift bridge (`NuruCore` module: create, load, save, add, trim, split, undo, redo) | **Available** | `core-rs/src/ffi.rs` |
| macOS app window and player | **Planned** — Slice 2.1 | `macos-app/` |
| LUT, grade, desqueeze, timeline UI | **Planned** — Phases 2–3 | — |
| Audio, clap sync, export, captions, Kioo import | **Planned** — Phases 4–7 | — |

## Requirements

- macOS on Apple Silicon (arm64), Xcode 16 or later
- Rust 1.92 or later (`rustup target add aarch64-apple-darwin`)
- A Lumix S5II / S5IIX for real-media checks; put clips in `test-media/` (gitignored)

## Build and test today

```bash
git clone https://github.com/wakilibaraka/Nuru.git
cd Nuru

# 1. Rust core tests (expected: 109 passed)
cargo test --manifest-path core-rs/Cargo.toml

# 2. Build the Rust → Swift bridge (static library + XCFramework + NuruCore bindings)
./scripts/build-rust-macos.sh

# 3. Swift bridge tests (expected: Executed 2 tests, with 0 failures)
swift test --package-path macos-app
```

The upstream Linux sources in `src/` and the root `Cargo.toml` are kept for reference
only and do not build on macOS.

## Concept UI

See `docs/media/concept-ui.png` (in the repository) for the target layout: media bin
with Circle/NG badges, viewer with LUT, desqueeze and reference wipe, grade inspector,
and timeline. It is a design preview, not a screenshot of a built app.
