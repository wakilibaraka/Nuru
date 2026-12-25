# 1. Quick-Start

## What Nuru is

Nuru (Swahili for *light*) is a native macOS video editor made for footage from the
**Lumix S5II / S5IIX**: 10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K open gate and
anamorphic lenses. It also receives shoot data from the **Kioo** Android field monitor.

## Experience modes at a glance

| Mode | Preview | Limits and tools | Performance warning |
|---|---|---|---|
| **Essential** | 1/4 (fixed) | Max 2 picture clips + 2 separate audio clips; grade, LUT, crop, basic cut and export; no desqueeze, effects or pro monitoring | Lightest; export still takes longer for long or 4K films |
| **Creator** | 1/2 (adjustable) | More clips and tracks, titles, templates, effects, group, grade, crop, export | More tracks and effects can slow playback and export |
| **Cinema Pro** | Full (adjustable) | All tools: desqueeze, scopes, wipe, Clean Feed, Kioo, Local AI, voiceover | Full preview and all tools use the most power |

See [Experience modes and tutorials](06_experience_modes_and_tutorials.md) for the full
comparison table, screenshots and step-by-step lessons. Hover a mode button in the
top header to read its performance warning.

## What works today (Slices 3.2–3.5 + 5.1)

| Part | Status | Where |
|---|---|---|
| Pure Rust editing core (`nuru-core`) | **Available** | `core-rs/` |
| Undo / redo history stack | **Available** | `core-rs/src/history.rs` |
| Swift bridge (`NuruCore` module: create, load, save, add, trim, split, undo, redo) | **Available** | `core-rs/src/ffi.rs` |
| macOS app shell (`baraka.nuru.id`), About Nuru, Help → Nuru Quick Guide | **Available** | `macos-app/Sources/NuruApp/` |
| Zero-copy 10-bit player (AVFoundation → CVMetalTextureCache → Metal) | **Available** | `macos-app/Sources/NuruPlayer/` |
| 3D LUT + colour grade in the player (A/B bypass, WB, exposure, shadows, highlights, contrast, saturation) | **Available** | `NuruPlayer` + grade bar |
| Desqueeze presets and geometry from `nuru-core` via UniFFI | **Available** | `core-rs/src/ffi.rs` |
| Anamorphic desqueeze in the player (1.01×–3.00×, Sirui presets, real-time vertex/viewport, no re-encode) | **Available** | grade bar → Desqueeze |
| Native timeline playback: multi-clip video track with audio, playhead scrub, frame step, Split, Undo / Redo | **Available** | Timeline bar |
| Quick edits: select clip, rename (double-click), Trim In (`Q`), Trim Out (`W`), drag trim handles, drag move/reorder, Copy/Paste (⌘C/⌘V), ripple Delete (⌫) | **Available** | Timeline bar + `nuru-core` |
| Audio playback with mute (`M`); playback pauses and rewinds to start at the end | **Available** | Player controls |
| Autosave + crash/power-cut recovery (core crash-safe session in `~/Library/Application Support/Nuru/recovery/`); New (`⌘N`), Open Project… (`⇧⌘O`), Save (`⌘S`), Save As… (`⇧⌘S`) for `.pfilm` | **Available** | File menu + recovery copy |
| Range selection (Shift-drag): copy, cut, ripple delete, slow 0.5× / fast 2.0× stretch; bounded thumbnail cache (24 thumbnails, 160 px) | **Available** | Timeline bar |
| Crop presets with aspect + social + output-size readout: 16:9, 9:16, 1:1, 4:5, 4:3, 2.39:1, 2.76:1 | **Available** | grade bar → Crop |
| Guides (`G`): Off / Thirds / Social safe (90 %); Preview quality: Full / 1/2 / 1/4 (viewer only) | **Available** | Player controls |
| Local AI: captions (`whisper.cpp` / faster-whisper), GGUF assistant (`llama.cpp`), command bus (`--cmd`) | **Available** (Phase 6) | Tools → Local AI… |
| Workspace tools: scopes (waveform / RGB parade / vectorscope), before/after wipe, auto-reframe, per-clip Save/Restore Look, project canvas, timeline zoom, recovery snapshots, relink missing media, portable copy with Media, diagnostics | **Available** (0.5.1) | Effect row → Tools |
| Per-clip mute/solo saved in `.pfilm` with undo/redo; per-clip LUT looks in export; letterboxed mixed-size export; export presets | **Available** (0.5.1) | M / S on selected clip, Tools, Export… |
| LUT Library: 133 free LUTs in 12 categories (LUMIX V-Log, photo styles, cinematic, film stocks, …) | **Available** | grade bar → LUT Library + `scripts/fetch-luts.sh` |
| Multi-track audio: camera + Audio 1–4 + Narration via AVAudioEngine; narration meter; pitch-preserved speed 10–800 % (`AVAudioUnitTimePitch`); 1-click Clap Sync (8 kHz decode + Rust `audiosync`) | **Available** | Add Audio menu, clip context menus, mixer |
| Titles via CoreText + 2 overlay/PiP tracks; one-click aspect presets (16:9, 9:16 Short, 4:5, 1:1, Scope); GPU B&W, grain, vignette, blur, chroma key | **Available** | Effect row + `TitleRenderer`, `OverlayCompositor`, Metal shader |
| Hardware export (⌘E): HEVC 10-bit MOV, H.264 MP4, ProRes 422 + PCM; title/PiP/FX/grade/LUT/desqueeze/crop baked; core planner sizes + multi-size batch; atomic `.part` files; ffmpeg fallback AVI/MKV/GIF/FLAC/Opus; Nuru `.icns` icon | **Available** | Export sheet + `scripts/export-benchmark.sh` |
| Speed ramps, transitions, side panels, freehand crop, Kioo import | **Planned** — Phase 7 | — |

## Requirements

- macOS on Apple Silicon (arm64), Xcode 16 or later
- Rust 1.92 or later (`rustup target add aarch64-apple-darwin`)
- A Lumix S5II / S5IIX for real-media checks; put clips in `test-media/` (gitignored)

## Build and test today

```bash
git clone https://github.com/wakilibaraka/Nuru.git
cd Nuru

# 1. Rust core tests (expected: 121 passed)
cargo test --manifest-path core-rs/Cargo.toml

# 2. Build the Rust → Swift bridge (static library + XCFramework + NuruCore bindings)
./scripts/build-rust-macos.sh

# 3. Swift tests: core bridge (2) + player pipeline (41)
swift test --package-path macos-app

# 4. Build the app bundle (macos-app/build/Nuru.app, bundle ID baraka.nuru.id)
./scripts/package-app.sh          # add --run to open it

# 5. Playback benchmark on the real Lumix clip + 4:2:2 10-bit clip
./scripts/prepare-test-media.sh  # fills test-media/ (S22+ / online / synthetic)
./scripts/playback-benchmark.sh
```

The upstream Linux sources in `src/` and the root `Cargo.toml` are kept for reference
only and do not build on macOS.

## Concept UI

See `docs/media/concept-ui.png` for the target layout: media bin with Circle/NG badges,
viewer with LUT, desqueeze and reference wipe, grade inspector, and timeline. The
Slice 2.1 app is the player only; see [Player](05_player.md) for what it does now.
