<p align="center">
  <img src="docs/media/logo.png" alt="Nuru app icon" width="180">
</p>

<h1 align="center">Nuru</h1>

<p align="center">
  Native macOS video editor for <strong>Lumix S5II / S5IIX</strong> footage.<br>
  SwiftUI, AVFoundation, VideoToolbox, Metal and a pure Rust editing core.
</p>

<p align="center">
  <a href="LICENSE"><img alt="License: GPL-3.0-or-later" src="https://img.shields.io/badge/license-GPL--3.0--or--later-e8a33d"></a>
  <img alt="Platform: macOS Apple Silicon" src="https://img.shields.io/badge/platform-macOS%20Apple%20Silicon-9aa0ad">
  <img alt="Tests: Rust 111, Swift 8 passing" src="https://img.shields.io/badge/tests-Rust%20111%20%C2%B7%20Swift%208%20passing-1f9d55">
  <img alt="Status: Phase 3 timeline in progress" src="https://img.shields.io/badge/status-Phase%203%20%C2%B7%20timeline-3b82f6">
</p>

**Nuru** means *light* in Swahili. It is a native macOS port of
[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film) by Dennis Walter Godowsky,
rebuilt for shooting and cutting Panasonic Lumix S5II / S5IIX footage on Apple Silicon:
10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K open gate, anamorphic lenses, and a
shoot-to-edit handoff from the **Kioo** field monitor.

> **Status:** Phase 2 is complete and Phase 3 is in progress. The macOS app plays
> Lumix 10-bit clips through a zero-copy VideoToolbox → Metal pipeline, with a
> real-time 33³ `.cube` LUT, colour grade and live anamorphic desqueeze; a native
> timeline plays multiple clips, scrubs, splits and undoes (Slices 3.1). Trim /
> drag / delete and autosave are next. Local app bundle: `./scripts/package-app.sh --run`.
> No notarised release yet.

## Concept UI

<p align="center">
  <img src="docs/media/concept-ui.png" alt="Nuru concept UI: media bin, viewer with reference wipe, grade and lens inspector, timeline" width="900">
</p>

*Concept UI — target layout for Phases 2–3. Not built yet.*

## Repository layout

```
Nuru/
├── core-rs/            # nuru-core: pure Rust engine (no GTK, no GStreamer) + UniFFI bridge
│   ├── src/            # project, edit, grade, lut, desqueeze, fx, titles,
│   │                   # captions, autosync, commands, settings, autosave, ffi, history, ...
│   └── Cargo.toml
├── macos-app/          # SwiftPM: NuruCore bindings, NuruPlayer, NuruApp (nuru), NuruBench
│   ├── Sources/NuruPlayer/  # zero-copy 10-bit AVFoundation → Metal player
│   ├── Sources/NuruApp/     # SwiftUI shell, About Nuru, Help → Nuru Quick Guide
│   └── Tests/               # XCTest: core bridge + player pipeline
├── scripts/            # build-rust-macos.sh, prepare-test-media.sh, playback-benchmark.sh, package-app.sh
├── docs/manual/        # Living User Manual (chapters + A4 HTML/PDF builder)
├── docs/media/         # logo and concept images
├── docs/               # upstream design notes (desqueeze, export, audio sync, commands)
├── src/, tests/        # upstream Rust and Linux sources, kept for reference
├── PORTING_PLAN.md     # audit, blueprint, operating rules, Phase 1–7 plan
├── STATUS_LOG.md       # slice log, benchmark numbers, known gaps
├── LICENSE             # GPL-3.0-or-later
├── TRADEMARKS.md       # upstream trademark notice
└── THIRD-PARTY.md      # third-party notices
```

## Requirements

- macOS on Apple Silicon (arm64)
- Xcode 16 or later (Swift 6)
- Rust 1.92 or later (`rustup target add aarch64-apple-darwin`)
- A Lumix S5II / S5IIX for real-media tests (`.MOV` test clips go in `test-media/`, gitignored)

## Build and test

Test the Rust core (works today):

```bash
git clone https://github.com/wakilibaraka/Nuru.git
cd Nuru
cargo test --manifest-path core-rs/Cargo.toml
```

Expected: `111 passed; 0 failed`.

Build the Rust → Swift bridge (static library + XCFramework + `NuruCore` bindings):

```bash
./scripts/build-rust-macos.sh
swift test --package-path macos-app
```

Expected: `Executed 8 tests, with 0 failures` (2 core bridge tests + 6 player pipeline
tests: zero-copy BGRA, 10-bit YUV shader, 10-bit playback, GPU-vs-core LUT/grade
parity, anamorphic grid geometry, 12-clip timeline playback + scrub). Prepare real
test media and run the benchmarks:

```bash
./scripts/prepare-test-media.sh      # 3-tier: Galaxy S22+ adb, online, synthetic
./scripts/playback-benchmark.sh     # real Lumix 10-bit clip + 4:2:2 10-bit clip
./scripts/timeline-benchmark.sh     # 12-clip timeline: playback + 12 scrub seeks
./scripts/package-app.sh --run      # build macos-app/build/Nuru.app and open it
```

On Apple M3 the benchmark gives 0 dropped frames and 3.62 ms average per 3840×2560
frame with the official 33³ V-Log → V-709 LUT and grade active; the 1.6×
anamorphic fixture renders 100×160 grid cells as 160×160 squares with 0 dropped
frames; the 12-clip timeline plays 118/118 frames with 0 dropped and 19.0 ms
average scrub latency (numbers in [`STATUS_LOG.md`](STATUS_LOG.md)). The upstream Linux sources in
`src/` and the root `Cargo.toml` are kept for reference only and do not build on macOS.

## Roadmap

| Phase | What | Status |
|---|---|---|
| 0 | Audit, reuse check, workspace blueprint (`PORTING_PLAN.md`) | Done |
| 1.1 | Pure Rust core extracted into `core-rs` (`nuru-core`) | Done — 102 tests pass |
| 1.2 | Undo/redo in core, UniFFI bridge (`NuruCore`), `scripts/build-rust-macos.sh`, Swift test | Done — awaiting your test |
| 2 | Metal player: zero-copy VideoToolbox → Metal, 3D LUT, V-Log → V-709 grade, anamorphic desqueeze | Done — 2.1, 2.2, 2.3 (0 dropped frames, 3.62 ms/frame with LUT+grade) |
| 3 | Native timeline, non-destructive edits, autosave | In progress — 3.1 timeline playback + scrub done; trim/drag/delete, autosave next |
| 4 | Multi-track audio, pitch-preserved speed, clap sync, titles, overlays, effects | Planned |
| 5 | Hardware export (AVAssetWriter + VideoToolbox, ProRes; optional ffmpeg for extra formats) | Planned |
| 6 | Local captions (`whisper.cpp`), GGUF assistant (`llama.cpp`), JSON command bus | Planned |
| 7 | Kioo shoot-to-edit: session parser, Circle-take rough cut, proxy relink, reference wipe, Bonjour handoff | Planned |

Details: [`PORTING_PLAN.md`](PORTING_PLAN.md).

## Features

- **Playback (built, Slice 2.1):** zero-copy VideoToolbox decode straight into Metal
  textures (`CVPixelBuffer` → `CVMetalTextureCache` → shader → `MTKView`), 10-bit
  `x420` output, 0 dropped frames at 4K on Apple M3.
- **Color (built, Slice 2.2):** real-time 3D `.cube` / `.lut` LUTs (V-Log → V-709,
  loaded as an RGBA16Float 3D texture), white balance, exposure, shadows, highlights,
  contrast, saturation, A/B bypass; GPU math matches `nuru-core` (max error 0.0031).
- **Anamorphic (built, Slice 2.3):** 1.01×–3.00× live desqueeze in the viewer with
  Sirui presets from `nuru-core`, Metal vertex/viewport transform, no re-encode.
  Full Frame / Super 35 coverage, crop to 2.76–16:9, corner trim and "keep recorded
  pixels" export come with clip lens settings and export (Planned).
- **Timeline (built, Slice 3.1):** native multi-clip video track in SwiftUI, playback
  through an `AVMutableComposition`, click/drag playhead scrub, Split (`S`), Undo / Redo
  from the `nuru-core` stack; 12-clip scrub benchmark, 0 dropped frames.
- **Editing (planned, Phase 3+):** trim handles, drag, ripple delete, paste,
  transitions, speed 0.1×–8× with pitch preserved, 4 audio tracks + narration +
  overlays, crash-safe autosave.
- **Export:** hardware H.264/HEVC/ProRes via AVAssetWriter, presets from the upstream
  `docs/EXPORT.md`, batch sizes.
- **Assistant:** local GGUF model proposes edits as JSON over the command bus; local
  `whisper.cpp` captions.

## Kioo integration (Phase 7)

Nuru is the companion editor for **Kioo**
([`wakilibaraka/kioo-lumix-monitor`](https://github.com/wakilibaraka/kioo-lumix-monitor)),
the Android field monitor for the S5II. The link is a data contract only, so Kioo stays
free of GPL code.

- Imports Kioo take logs (current `KIOO_takes_*.json` and the planned `kioo_session_v1.json`)
  with takes, `CIRCLE` / `NG` ratings, lens and desqueeze, LUT name, shoot context, markers,
  backup audio offsets, and proxy ↔ camera links.
- **Build Rough Cut (Circle Takes Only)** places `CIRCLE` takes in shoot order with their
  Kioo LUT and desqueeze pre-applied.
- **Relink Proxies to S5II Originals** swaps `KIOO_*` proxies for full-res 10-bit `.MOV`
  files with no timeline drift.
- Reference stills from `DCIM/Kioo/*.png` as a Split L/R or Diff wipe in the viewer.
- Optional local Bonjour (`_nuru._tcp`) HTTP receiver so Kioo can push takes, stills and
  proxies over Wi-Fi.

## Credits & License

**Nuru** is a native macOS port (SwiftUI, Metal, VideoToolbox) derived from **[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film)**, originally created by **Dennis Walter Godowsky (The-Cate-Tech)**.

* **Original Project:** Phosphor Film — Copyright © 2026 Dennis Walter Godowsky
* **License:** GPL-3.0-or-later (see `LICENSE` and `THIRD-PARTY.md`)
* **Trademarks:** "Phosphor", "Phosphor Film", and its original icon are trademarks of their respective owner. Nuru is an independent macOS fork and is not officially affiliated with or endorsed by Cate-Tech.
