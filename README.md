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
  <img alt="Tests: Rust 138, Swift 113 passing" src="https://img.shields.io/badge/tests-Rust%20138%20%C2%B7%20Swift%20113%20passing-1f9d55">
  <img alt="Status: Phases 1–11 on macOS" src="https://img.shields.io/badge/status-Phases%201%E2%80%9311%20on%20macOS-3b82f6">
</p>

**Nuru** means *light* in Swahili. It is a native macOS port of
[Phosphor Film](https://github.com/The-Cate-Tech/phosphor-film) by Dennis Walter Godowsky,
rebuilt for shooting and cutting Panasonic Lumix S5II / S5IIX footage on Apple Silicon:
10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K open gate, anamorphic lenses, and a
shoot-to-edit handoff from the **Kioo** field monitor.

> **Status:** Phases 1–11 are complete. The Phase 11 release gate passed on
> 2026-12-27: a 901 s Essential soak on 4K S5II HEVC photos and video used 0.0%
> idle CPU, 4.95–6.90% playback CPU (median 5.94%), 214.6 MB peak memory and
> 0 dropped frames; 4K export ran at 2.23× realtime. Slice 11.1 rebuilds
> the living manual as a Kioo-matched 8-chapter **v2.0** (`docs/manual/`), adds
> `capture_screenshots.py` (seven real-media shots in Darkroom Film and Warm Paper
> Light), a Contact-Sheet A4 PDF and a synced **Help → Nuru Quick Guide**.
> Phase 10 adds **Photo Studio**: folder scan with APFS dual-view
> dedupe, P/K/X culling, compare, Metal grade/LUT/crop/rotate/straighten, before/after
> wipe, Gray-World auto-WB, linear-light double exposure, EXIF health audit, paper
> border frames, batch JPEG/HEIF/PNG, 4:5/1:1/9:16/3:2 carousels, `#LUMIXPHOTOSTYLE
> NAT` `.cube` bake, APFS clone albums and `kioo_session_v1` photo sync. Scopes gain
> Histogram, EL Zone 3.0, Dual Zebras, Clipping Map, Pre/Post-LUT and a vectorscope
> skin-tone I-line. The video side keeps the zero-copy VideoToolbox → Metal player,
> 33³ `.cube` LUT and grade, anamorphic desqueeze, crop presets, GPU effects,
> CoreText titles, PiP/overlay tracks, 265-LUT library, multi-track audio
> (AVAudioEngine mixer, 10–800 % speed, narration, Clap Sync), trim/reorder/range
> edits, autosave/recovery, `.pfilm` files, hardware HEVC/H.264/ProRes export with
> audio, Local AI captions/assistant and the 0600 Unix-socket command bus. The
> built app passed a 249-photo real S5II workflow gate (484 files → 235 APFS clones
> skipped → 249 unique photos, 113 Swift + 138 Rust tests; the Phase 11 15-minute 4K soak
> passed with 0.0% idle CPU, 4.95–6.90% playback CPU, 214.6 MB peak memory and
> 0 dropped frames). Scroll-wheel and trackpad gestures cover scrubbers, viewer/timeline
> zoom, timeline scrubbing, LUT cycling, colour controls and A/B; A/B is a draggable
> centre split line in video and photos, and the photo preview supports wheel/pinch zoom
> and drag pan. Local app bundle:
> `./scripts/package-app.sh --run`. No notarised release yet.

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
├── scripts/            # build-rust-macos.sh, prepare-test-media.sh, fetch-luts.sh, *-benchmark.sh, package-app.sh
├── docs/manual/        # Living User Manual v2.0 (8 chapters, capture_screenshots.py, A4 HTML/PDF builder)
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

Expected: `121 passed; 0 failed` (117 core tests + golden edit test + 2 local-AI tests + clip audio state test).

Build the Rust → Swift bridge (static library + XCFramework + `NuruCore` bindings):

```bash
./scripts/build-rust-macos.sh
swift test --package-path macos-app
```

Expected: `NuruPlayerTests` 41 + `NuruCoreTests` 2 = 43 tests, 0 failures (2 core
bridge tests + 41 player tests: zero-copy BGRA, 10-bit YUV shader, 10-bit playback, GPU-vs-core LUT/grade
parity, anamorphic grid geometry, crop/export targets, 12-clip timeline playback +
scrub + quick edits, export desqueeze/crop/10-bit, export grade + audio, per-clip
LUT export, mixed-size letterbox export, audio track + end-of-play rewind, viewer
snapshot recovery, LUT library scan, workspace tools, and local AI: SRT, caption
grouping, whisper.cpp line parsing, 16 kHz speech WAV, command socket permissions,
assistant schema/parse and fake-engine runs). Prepare
real test media, install the free LUT library and run the benchmarks:

```bash
./scripts/prepare-test-media.sh      # 3-tier: Galaxy S22+ adb, online, synthetic
./scripts/fetch-luts.sh              # 265 free LUTs → app LUT Library (14 categories) + 191-entry catalog
./scripts/playback-benchmark.sh     # real Lumix 10-bit clip + 4:2:2 10-bit clip
./scripts/timeline-benchmark.sh     # 12-clip timeline: playback + 12 scrub seeks
./scripts/export-benchmark.sh       # HEVC 10-bit MOV + H.264 MP4 with LUT + grade
./scripts/package-app.sh --run      # build macos-app/build/Nuru.app and open it
```

Optional preview-quality check (same 4K clip, LUT + grade): `--preview full|half|quarter`
on `nuru-bench`. LUT sources and licences: [`docs/luts.md`](docs/luts.md).

On Apple M3 the benchmark gives 0 dropped frames and 3.62 ms average per 3840×2560
frame with the official 33³ V-Log → V-709 LUT and grade active; the 1.6×
anamorphic fixture renders 100×160 grid cells as 160×160 squares with 0 dropped
frames; the 12-clip timeline with audio plays 119–120 frames with 0 dropped and
19.0 ms average scrub latency (24 clips: 0 dropped, 58.7 MB RAM); preview quality
cuts Metal render from 4.45 ms (Full) to 2.00 ms (1/2) and 1.77 ms (1/4) with 0
dropped frames; export runs at 1.68× realtime for HEVC 10-bit MOV (12.7 MB) and
1.73× for H.264 MP4 (22.0 MB) with audio and the edits baked in (numbers in
[`STATUS_LOG.md`](STATUS_LOG.md)). The upstream Linux sources in
`src/` and the root `Cargo.toml` are kept for reference only and do not build on macOS.

## Roadmap

| Phase | What | Status |
|---|---|---|
| 0 | Audit, reuse check, workspace blueprint (`PORTING_PLAN.md`) | Done |
| 1.1 | Pure Rust core extracted into `core-rs` (`nuru-core`) | Done — 102 tests pass |
| 1.2 | Undo/redo in core, UniFFI bridge (`NuruCore`), `scripts/build-rust-macos.sh`, Swift test | Done — awaiting your test |
| 2 | Metal player: zero-copy VideoToolbox → Metal, 3D LUT, V-Log → V-709 grade, anamorphic desqueeze | Done — 2.1, 2.2, 2.3 (0 dropped frames, 3.62 ms/frame with LUT+grade) |
| 3 | Native timeline, non-destructive edits, autosave | In progress — 3.1 playback/scrub, 3.2 quick edits/crop, 3.3 audio, autosave/recovery, `.pfilm` files, trim handles, drag move, copy/paste done; multi-track audio/mixer, speed, transitions next |
| 4 | Multi-track audio, pitch-preserved speed, clap sync, titles, overlays, effects | Planned |
| 5 | Hardware export (AVAssetWriter + VideoToolbox, ProRes; optional ffmpeg for extra formats) | In progress — 5.1 HEVC 10-bit MOV + H.264 MP4 with AAC audio done; ProRes/extra formats next |
| 6 | Local captions (`whisper.cpp` / faster-whisper), GGUF assistant (`llama.cpp`), JSON command bus | Done — SRT import/export, burned-in captions, one-undo assistant proposals, 0600 Unix socket + `--cmd` |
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
- **Timeline (built, Slices 3.1–3.3):** native multi-clip video track in SwiftUI,
  playback through an `AVMutableComposition` with audio, click/drag playhead scrub,
  trim handles, drag move/reorder (no overlap, snaps to edges), Copy/Paste (⌘C/⌘V),
  Split (`S`), Undo / Redo from the `nuru-core` stack; 12/24-clip benchmarks, 0
  dropped frames, 0.25 s snap.
- **Session safety (built, Slice 3.3):** autosave copy of the project + viewer state
  (grade, LUT, desqueeze, crop, playhead) every 0.7 s after edits and on quit,
  restored on launch; File → New (⌘N), Open Project… (⇧⌘O), Save (⌘S), Save As… (⇧⌘S)
  for `.pfilm`. Audio plays in sync, Mute (M).
- **LUT Library (built, Slice 3.4):** grouped LUT menu with 265 free LUTs from
  verified sources (Panasonic official V-Log→V709 + 35 VARICAM E-E cubes, 22 LUMIX
  Color Lab looks via the MIT collection, 110 EditClips LUTs incl. V-Log→Rec.709,
  20 PhotosByZack looks, 9 Panasonic Creator's LUTs, Bransford 33-point V-Log→709,
  the V-Log Alchemy S5II adapter and ARRI Classic 709 look, 5 Gabrielle Blackwood
  GB LUTs (33-point), 9 IWLTBAP V-Log L LUTs, 14 Ross & His JPEGs LUTs, 35 Nick
  Driftwood free V-Log Real Time LUTs and the two original Nuru log converters
  (V-Log→S-Log3, V-Log→ARRI LogC3, generated locally by
  `scripts/build_log_converters.py`)); `scripts/fetch-luts.sh`;
  own `.cube` files drop into the LUT folder. The shared Nuru/Kioo **191-entry
  S5 II LUT, recipe, preset & grade collection** is in `docs/lut-collection.md` and
  `data/lut_collection_v1.json`; the creator view (YouTube / Instagram / website
  links grouped by creator) is `docs/luts-creators.md`.
- **Aspect info, guides, fast preview (built, Slice 3.5):** crop readout shows
  aspect, social use and output size (e.g. `9:16 · Reels · Shorts · TikTok ·
  1440×2560`); Guides (G) Off/Thirds/Social safe; Preview Full/1/2/1/4 (2.00 ms vs
  4.45 ms Metal render at 4K, export always full quality); playback rewinds to start
  at the end; paused viewer draws on demand (idle CPU 40.7 % → 3.9–4.2 %).
- **Quick edits (built, Slice 3.2):** select a clip, rename it (double-click), split
  (`S`), Trim In (`Q`), Trim Out (`W`), ripple Delete (⌫), frame step (`←`/`→`),
  Home/End, fps-aware timecode, centred Crop presets (16:9, 9:16, 1:1, 4:5, 4:3,
  2.39:1, 2.76:1). Every edit is undoable in `nuru-core`.
- **Export (built, Slice 5.1):** Export… (⌘E) saves the timeline with the current
  grade, per-clip LUT looks, desqueeze and crop baked in: MOV · HEVC 10-bit (Main 10),
  MP4 · H.264 High 8-bit or MOV · ProRes 422 + PCM, plus optional ffmpeg formats;
  hardware speed 1.68×–1.71× realtime on 4K open gate on Apple M3. Clips of different
  sizes fit inside the project canvas with black bars (never stretched).
- **Workspace tools (built, follow-up):** Tools menu with scopes (waveform, RGB
  parade, vectorscope), before/after wipe, auto-reframe, per-clip Save/Restore Look,
  project canvas, timeline zoom, recovery snapshots, relink missing media, portable
  project copy, diagnostics and Local AI. Mute/solo for the selected clip persist in
  `.pfilm` across save, reopen and undo/redo. Export presets stay in sync with the
  chosen format, and missing/bad per-clip LUTs are logged and skipped.
- **Editing (planned, Phase 3+):** transitions, speed 0.1×–8× with pitch preserved,
  4 audio tracks + mixer + narration + overlays, titles, captions, side panels
  (left media/projects, right inspector; see `PORTING_PLAN.md` §9), freehand crop
  edges, smart-render/background export.
- **Export:** hardware H.264/HEVC/ProRes via AVAssetWriter, presets from the upstream
  `docs/EXPORT.md`, batch sizes.
- **Local AI (Phase 6):** local speech models (`whisper.cpp` or faster-whisper) write
  captions that are stored in `.pfilm`, show live, burn into export and round-trip as
  SRT. A local GGUF model runs through `llama-server` on 127.0.0.1 and proposes only
  validated, undoable edits; nothing changes until **Apply**. The opt-in command bus
  listens on a 0600 Unix socket and accepts `Nuru --cmd '{"cmd":"status"}'`. See
  `docs/LOCAL-AI.md` and `docs/COMMANDS.md`.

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
