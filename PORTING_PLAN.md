# Nuru — Phase 0: Porting Plan (audit and architecture)

> **Roadmap Pointer (2026-12-25):** This file is preserved as the **Phase 0–6 historical archive**.
> The ordered master roadmap from **Phase 7 onward** (aligned with Kioo Phase 7, Clipchamp modular UI, grouping, Photo Studio, Voice Recorder, Multi-Display, and Manual `v2.0`) lives in [`PLAN.md`](./PLAN.md).
> Shared visual tokens & parity specs live in [`docs/design/DESIGN_SYSTEM.md`](./docs/design/DESIGN_SYSTEM.md) and [`docs/design/design-tokens.json`](./docs/design/design-tokens.json).

Target: native macOS (Apple Silicon first) editor for Lumix S5II / S5IIX footage.
Upstream source: `The-Cate-Tech/phosphor-film` v0.2.1 (commit `d110846`), `GPL-3.0-or-later`,
copyright Dennis Walter Godowsky. This repository is a git fork of upstream:
`upstream` = `The-Cate-Tech/phosphor-film`, `origin` = `wakilibaraka/Nuru`.
Name: **Nuru** (bundle ID `baraka.nuru.id`).
Branding, license and attribution rules: see section 6.

---

## Operating rules (effective from Slice 1.2)

1. **Run everything; do not ask the user to run terminal commands.** Run all builds,
   `cargo test`, `swift test`, CLI harnesses and automated benchmarks directly, and
   report the measured result.
2. **Pause only when human action is truly needed:** visual UI review on the user's
   screen, physical hardware (Lumix S5II, SD card, Android phone with Kioo, Wi-Fi),
   or a major design tradeoff that needs approval. Everything else proceeds without
   asking.
3. **Every slice ships at once.** When a slice builds and its automated checks pass,
   create a Conventional Commit and run `git push origin main` immediately. Never leave
   verified work uncommitted or unpushed, and never wait for permission to commit/push.
4. **Maintain `STATUS_LOG.md`** (same pattern as Kioo): one entry per completed slice
   with date, commit, what was verified, benchmark numbers (frame time, scrub latency,
   RAM, export speed), and known gaps.
5. **Living User Manual:** `docs/manual/` holds the Kioo-matched 8-chapter Markdown
   manual and a printable Contact-Sheet A4 HTML + PDF built by
   `docs/manual/scripts/build_manual.py` into
   `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`. Screenshots come from the built
   app on real S5II media through `docs/manual/scripts/capture_screenshots.py`.
   Every user-facing slice updates the affected chapter (feature, keyboard shortcuts,
   workflow notes), recaptures affected shots and rebuilds the book before its commit.
   The macOS app has **Help → Nuru Quick Guide** showing the quick-start text.
6. **Test like a filmmaker/editor.** Automated checks are not enough. Phase 7 gates run
   the End-to-End Creative Workflow Benchmark below, and any friction, latency spike or
   memory growth is logged in `STATUS_LOG.md` and fixed.

---

## 0. Machine and toolchain audit

| Item | Status (refreshed at Slice 3.2, 2026-12-24) |
|---|---|
| OS / CPU | macOS arm64 (Apple Silicon, Apple M3) |
| Xcode / Swift | Swift 6.4.4 (`arm64-apple-macosx`) |
| Rust | **Installed**: rustc 1.100.1 (20ddd0171 2026-11-25), cargo 1.100.1 (installed in `~/.cargo`, loaded with `. "$HOME/.cargo/env"`) |
| Other tools | Homebrew, ffmpeg/ffprobe (`/opt/homebrew/bin`), python3, headless Google Chrome (manual PDF) |
| Test media | **Populated, 3 tiers** under `test-media/` (git-ignored, prepared by `scripts/prepare-test-media.sh`) |

`test-media/` tiers:

1. **Real Kioo/Lumix media** — `kioo-live/Movies/Kioo/Camera/P1011097.MP4` (3840×2560 HEVC Main 10 open gate, 4.8 s, AAC 48 kHz stereo), `kioo-live/Music/Kioo/Audio/KIOO_S01A-T*.wav/.m4a` backup recordings, `kioo-live/s5ii-mov/` Lumix `.MOV` clips, `kioo-live/DCIM` + `Download` phone/Kioo handoff files, indexed in `kioo-live/SOURCE.txt`.
2. **Synthetic fixtures** — `synthetic/S5II_4K_10bit_422.MOV`, `S5II_1080p_10bit_422.MOV`, `anamorphic_1.6x_squeezed_1920x1280.MOV`, `Kioo_backup_clap_offset_350ms.wav` (48 kHz mono PCM, 2.0 s, clap at 0.350 s), recipes in `synthetic/RECIPES.txt`.
3. **LUTs** — `luts/VLog_to_V709_forV35_ver100.cube` (official 33³ V-Log reference LUT) plus the editable `luts/` library installed to `~/Library/Application Support/Nuru/luts` (133 `.cube` files in 12 categories by `scripts/fetch-luts.sh`); export benchmark outputs land in `export-bench/`.

Rust setup on a new machine (already done here):
```
curl --proto '=https' --tlsv1.2 -sSf https://sh.rustup.rs | sh -s -- -y --default-toolchain stable
rustup target add aarch64-apple-darwin
. "$HOME/.cargo/env"
```

---

## 1. Dependency audit (`Cargo.toml`, `src/`, 22,446 lines)

Upstream crate is a single bin+lib (`src/lib.rs` re-exports everything, including `ui`).
Linux dependencies: `gtk4 0.11`, `libadwaita 0.9`, `gstreamer* 0.25` (base, video, audio, app,
pbutils, gl, controller, editing-services `ges`), `gst-plugin-gtk4` (patched in `third_party/`),
`gl 0.14`, `gif`, `libc`.
Portable dependencies worth keeping: `serde`, `serde_json`, `rustfft`, `rayon`, `dirs`, `once_cell`.

### 1a. Pure Rust — KEEP (move to `core-rs` as-is, small edits only)

| Module | Lines | Role | Notes |
|---|---|---|---|
| `project.rs` | 396 | `.pfilm` data model (`Project`, `Clip`, `TrackRef`, `Canvas`, `ClipKind`), JSON save/load | `FILE_VERSION = 1`; 4 audio tracks + Narration + 2 overlay tracks |
| `edit.rs` | 1300 | All non-destructive edits: cut/copy/paste/split/trim/reorder/speed/transitions/fx setters | 20 unit tests incl. 3,600 random edits |
| `desqueeze.rs` | 475 | Desqueeze maths, presets, `Lens`, 1.01–3.00×, S35 vs FF, even rounding | 11 tests |
| `anamorphic.rs` | 305 | Auto canvas from first clip, one-click apply to all clips, lens comment tag | 6 tests |
| `grade.rs` | 536 | `GradeParams`, `ChromaKey::detect`, `bake` to 3D table, CPU `apply` | GLSL `FRAGMENT` string must be ported to Metal MSL; maths stays |
| `fx.rs` | 483 | `ClipFx`, transitions, motion keyframes, layout, fade envelopes | pure |
| `titles.rs` | 343 | Title templates, credits, animation keyframes | `font_desc()` emits Pango syntax → map to CoreText in Swift |
| `captions.rs` | 253 | `Caption`, `CaptionStyle`, SRT read/write | 4 tests |
| `lut.rs` | 487 | `.cube` (1D/3D, domains) + `.lut` parser → `Lut3d { size, data, domain }`, max 65³ | 8 tests |
| `settings.rs` | 93 | JSON settings (`lenses`, dirs, flags) | `dirs` path → macOS Application Support; file name changes to Nuru |
| `autosave.rs` | 141 | Crash-recovery copy + file lock | 1 test; recovery dir changes to Nuru |
| `engines.rs` | 179 | Path search for llama/whisper binaries | adapt paths to macOS |
| `brain.rs` | 771 | Assistant: words → JSON command proposal, apply only edits | pure; 6 tests |
| `library.rs` | 345 | Built-in synthesized sounds/backgrounds | pure |
| `stills.rs` | 161 | RAW embedded JPEG extraction (RW2/DNG/ARW/CR2/CR3/NEF/RAF…) | pure bytes |
| `commands.rs` (part) | 1106 | `Command` enum, JSON `parse`, `catalogue`, `apply`, Unix socket `serve` | depends on `export::Options` and `media::MediaInfo` types → decouple those two types |
| `export.rs` (part) | 952 | Export planning: `Preset`, `Size`, `Options`, `Plan`, `plan()`, disc capacity/fill kbps, `keep_recorded_pixels`, `part_path`, `check_target` | the encoder factory lists (`nvh264enc`, `x264enc`, …) and `plan_with` are GStreamer-specific → drop/replace |
| `audiosync.rs` (part) | 310 | Onset curve, FFT cross-correlation ±120 s, polarity-safe refine, confidence | only `decode_to_8k_mono` (lines ~191–238) uses GStreamer → replace with AVFoundation decode in Swift, keep DSP in Rust; 5 tests |

### 1b. Linux-coupled — REPLACE

| Module | Lines | Upstream role | macOS replacement |
|---|---|---|---|
| `timeline.rs` | 1511 | GES/GStreamer `Engine`: rebuild timeline from `Project`, play/seek/position, `encoding_profile`, `render`, `frame_jpeg`, `render_blocking` | Swift: AVFoundation composition for audio/video timing + custom Metal frame compositor driven by `Project`; no GES |
| `media.rs` | 393 | GStreamer `Discoverer` probe (duration, size, fps, tags) | AVFoundation `AVURLAsset` probe; keep `MediaInfo` struct shape |
| `codecs.rs` | 388 | GStreamer factory/codec detection | VideoToolbox / AVFoundation capability check (S5II: H.264 4:2:2 10-bit, HEVC 4:2:0 10-bit, ProRes) |
| `capture.rs` | 594 | V4L2/GStreamer capture-card recording | AVFoundation `AVCaptureDevice` (not in current slices; later) |
| `fxelement.rs`, `speedelement.rs`, `gstplugin.rs` | 1211 | GStreamer elements (GstGL grade plugin, speed, FX) | Metal shader + `AVAudioUnitTimePitch` |
| `lookbin.rs`, `narration.rs` | 312 | GStreamer bins for live looks / narration | drop; logic lives in Metal/audio engine |
| `ui/*` (`mod.rs`, `timeline_view.rs`, `inspector.rs`, `dialogs.rs`, `tools.rs`, `capture_window.rs`) | 8,379 | GTK4 + libadwaita UI | SwiftUI + AppKit + `MTKView` |
| `theme.rs`, `icons.rs`, `main.rs` | 444 | GTK theme, icon lookup, CLI main | SwiftUI / AppKit; CLI re-implemented in Swift or Rust bin |
| `third_party/gst-plugin-gtk4` | — | patched GStreamer GTK4 sink | drop |

### 1c. Important findings

- **Undo/redo is not in the pure core.** `ui/mod.rs` keeps `undo`/`redo` stacks of
  `Project` snapshots (lines ~825–831) and `commands.rs` only forwards `Undo`. Slice 1.2 must
  add an `EditHistory` (snapshot stack + limit) to `core-rs`.
- **`export.rs` is mostly a pure planner.** Only encoder-factory selection and GStreamer
  pipeline building are tied to GStreamer. The preset/size/disc maths ports unchanged.
- **`grade.rs` holds one GLSL shader string** (`FRAGMENT`, line 343). The shader must be
  rewritten in MSL for Slice 2.2; the baked 3D-table maths is reusable as reference.
- **Test suites tied to GStreamer/GES:** `tests/engine.rs`, `look.rs`, `exports.rs`,
  `capture.rs`, `ears.rs`, `raw.rs` (need real GStreamer plugins). In `core-rs`, only the
  in-module unit tests of kept modules run with `cargo test` on macOS. The live tests for
  media output move to Swift tests + `benchmarks/` on real S5II clips.
- Upstream `tests/look.rs` and `tests/exports.rs` stay in the repo as a behaviour oracle
  (expected pixel/timing results) — not compiled on macOS.

---

## 2. Reuse check against upstream docs

| Doc | Reuse on macOS | Maps to |
|---|---|---|
| `DESQUEEZE.md` | **Full maths reused** (`desqueeze.rs`): S35 crop, vignette trim, desqueeze, crop-to-aspect, even rounding; FF presets 1.25/1.33/1.5/1.6/1.65/1.8/2.0; S35 presets 1.33/1.35/1.5/1.55/1.6/1.8/2.0; 1.01–3.00× exact | Slice 2.3: Metal vertex/viewport scale (Wider: w·f, Shorter: h/f); Slice 5.1: "Keep recorded pixels" → AVAssetWriter track `preferredTransform` / sample-aspect (no resample) or native desqueezed encode |
| `EXPORT.md` | **Planner reused** (presets, sizes 480p–6K, "Also make it in" multi-size, `.name.part` atomic write, disc fit 0.96 factor, Blu-ray 40 Mbit/s / archive 150 Mbit/s, keep recorded pixels) | Slice 5.1: `AVAssetWriter` + hardware H.264/HEVC (VideoToolbox) + ProRes; AAC/PCM native. **Gap:** AVI, GIF, MP3, FLAC, Opus, AC-3, MKV, Blu-ray player `.m2ts` have no native AVFoundation encoder → options: (a) ship MP4/MOV/M4A/WAV natively and call installed `ffmpeg` for the rest (already on this Mac via Homebrew), or (b) defer those presets. Decide in Phase 5. |
| `AUDIO-SYNC.md` | **Full algorithm reused** in Rust (`audiosync.rs` DSP + tests): 8 kHz mono, 2.5 ms onset curve, FFT ±120 s, sample refine, confidence ratio, ask under 35%, head-trim if before 0:00 | Slice 4.1: decode audio with `AVAssetReader` → pass PCM to Rust; importable audio from S5II `.MOV` LPCM and Kioo backup WAV |
| `COMMANDS.md` | **Full command bus reused** (`commands.rs`): JSON line per command, `{"ok":true,"data":…}` / `{"ok":false,"error":…}`, `list_commands` catalogue for model prompt, every command undoable | Slice 6.1: keep Unix socket (0600) in `~/Library/Application Support/Nuru/`; CLI `--cmd`; GGUF via `llama.cpp` `llama-server` |
| `LOCAL-AI.md` | Captions `.srt` + assistant propose/apply model | Slice 6.1: local `whisper.cpp` (Metal/CoreML) and `llama.cpp` GGUF; `captions.rs` SRT logic reused |

---

## 3. Workspace blueprint

```
Nuru/                      # git fork: origin wakilibaraka/Nuru, upstream The-Cate-Tech/phosphor-film
├── PORTING_PLAN.md            # this file
├── STATUS_LOG.md              # slice log, metrics, known gaps (Kioo pattern)
├── README.md                  # Nuru readme + Credits & License block
├── docs/manual/               # Living User Manual (chapters + A4 PDF builder)
├── LICENSE                    # GPL-3.0-or-later (upstream license kept)
├── TRADEMARKS.md              # upstream notice (kept)
├── THIRD-PARTY.md             # regenerated for Rust + Swift deps
├── .gitignore                 # test-media/, target/, build output, .DS_Store, *.xcuserstate
├── (upstream Rust source)     # Cargo.toml, src/, tests/, docs/, data/, scripts/, build-aux/, third_party/
│                              # → extracted into core-rs/, Linux parts removed; history kept in git
├── core-rs/                   # Cargo crate (lib, no GTK/GStreamer)
│   ├── Cargo.toml             # serde, serde_json, rustfft, rayon, dirs, once_cell, uniffi
│   ├── src/
│   │   ├── lib.rs             # pub mod project/edit/desqueeze/... + ffi
│   │   ├── project.rs, edit.rs, history.rs, ...   # ported pure modules
│   │   ├── kioo_import.rs     # Slice 7.1: Kioo session/take-log parser + .pfilm mapper
│   │   └── ffi.rs             # UniFFI exported functions / records
│   └── tests/                 # pure-Rust tests only
├── macos-app/                 # SwiftPM package + Xcode app target
│   ├── Package.swift
│   ├── Sources/Nuru/
│   │   ├── App/               # SwiftUI app shell, About Nuru panel
│   │   ├── Player/            # AVPlayer + AVPlayerItemVideoOutput + CVMetalTextureCache + MTKView
│   │   ├── Metal/             # shaders (.metal): LUT 3D, grade, desqueeze, FX
│   │   ├── Timeline/          # NSView/Canvas timeline, thumbnails, waveforms
│   │   ├── Audio/             # AVAudioEngine, AVAudioUnitTimePitch, clap sync bridge
│   │   ├── Export/            # AVAssetWriter pipeline
│   │   ├── AI/                # whisper.cpp, llama.cpp wrappers
│   │   ├── Kioo/              # Slice 7.2: session ingest, Circle rough cut, proxy relink
│   │   ├── Reference/         # Slice 7.3: Metal Split L/R + Diff reference wipe
│   │   ├── Handoff/           # Slice 7.3: Bonjour _nuru._tcp HTTP receiver
│   │   └── Bridge/            # generated UniFFI Swift bindings (NuruCore)
│   ├── Sources/NuruPlayer/    # Slice 2.1: AVPlayer + VideoOutput + CVMetalTextureCache + Metal
│   ├── Sources/NuruApp/       # SwiftUI app, menus, Help → Nuru Quick Guide
│   └── Tests/                 # XCTest (bridge, player, export)
├── benchmarks/                # live scripts + fixtures (Kioo shoot bundle, E2E workflow)
├── scripts/
│   └── build-rust-macos.sh    # cargo build aarch64-apple-darwin + uniffi swift bindings
└── test-media/                # user drops S5II .MOV clips here (gitignored)
```

Git: one Conventional Commit per slice. UniFFI: `core-rs` exposes `create_project`,
`load_pfilm`, `add_clip`, `trim_clip`, `undo`, `redo` in Slice 1.2, then grade/LUT/desqueeze/
clap-sync/command APIs in later slices.

---

## 4. Kioo ↔ Nuru interoperability

Kioo is the Flutter field monitor in `~/Desktop/Lumix/lumix_monitor/` (Android-first,
package `com.lumix.lumix_monitor`). Its `PLAN.md` Phase 8 keeps a full desktop editor in a
**separate companion repo** so Kioo stays free of GPL-3.0 code. Nuru is that companion.
Therefore the tie is a **data-file contract only**: no Kioo code is copied into Nuru
and no GPL code goes into Kioo. This keeps Kioo's clean-room status intact.

### What Kioo already writes (verified in source)

| Artifact | Location on phone | Format |
|---|---|---|
| Take log | `Downloads/Kioo/KIOO_takes_<stamp>.json` and `.csv` | JSON: `{app:"Kioo", exportedAt, takeCount, takes:[{id, scene, shot, take, slate, startedAt, endedAt, durationSeconds, lensLabel, aperture, shutter, iso, wb, shootContext, rating, notes, autoLogged, proxyFile, audioFile, audioOffsetMs, cameraFile, bCamFile, slateMarkersMs, takeMarkers:[{type,ms,slate}], settingMarkers:[{offsetMs,category,field,previousValue,nextValue,isBaseline}], micRig, lightingRig}]}` (`rating`: `none`/`circle`/`keep`/`ng` as of Kioo `6.5`) |
| Resolve markers | `Downloads/Kioo/KIOO_resolve_markers_<stamp>.csv` | `Marker Name,Description,Timecode In,Timecode Out,Duration,Color,Notes`; timecode built from wall-clock `startedAt` at 24 fps default (`KEEP` = `Yellow`) |
| Proxy clip | `Movies/Kioo/KIOO_<slate>_<stamp>[_lens].mkv` *(legacy `.mp4`)* | Crash-safe Matroska H.264 proxy (Kioo `6.8` default, with `.inprogress.json` TakeLog/marker recovery planned in Kioo `6.11`), auto-synced to S5II REC |
| Proxy sidecar | JSON | `{app:"Kioo", kind:"proxy_markers_sidecar", slate, proxyFile, fps, baseline:{lens,iris,shutter,iso,wb,context}, settingMarkers:[]}` |
| B-Cam / Dual-REC clip | `Movies/Kioo/BCam/BCam_*.mp4` | Video-only phone B-Cam recorded synced to S5II REC (Kioo `6.4`), linked via `bCamFile` for Nuru Overlay/PiP track |
| Backup audio | `Music/Kioo/Audio/` | WAV 48 kHz, AAC, or lossless **FLAC 48 kHz** (Kioo `6.8`), linked via `audioFile` + `audioOffsetMs` (+ Clap-Sync confidence) |
| Camera stills / offloaded files | `DCIM/Kioo/Camera/` (stills, RAW), `Movies/Kioo/Camera/` (video) | Original S5II file names kept (`cameraFile` in take log) |
| Reference stills & Double Exposure | `DCIM/Kioo/KIOO_<stamp>[_lens].png`, `*_A/_B/_C.png` + `*_manifest.json` | Clean or LUT-baked reference grabs (`1.5`) and atomic Double Exposure Studio bundles (`6.9`) |
| Shot list & rig metadata | app prefs `kioo_shot_list_v1` / `Kioo_ShotList.json` | Kioo `6.5` LUMIX Flow shot list + storyboard links; Kioo `5.8` `micRig`/`lightingRig` gear tags |
| Lens registry & anamorphic | app prefs `kioo_manual_lenses_v1` & `kioo_anamorphic_v1` | `ManualLens {id, name, focalLengthMm, maxAperture, currentAperture, desqueezeFactor (clamp 1.0–2.5), mount, notes, minFocusM, maxMagnification}`; Kioo `6.8` adds `shot_in` (`FF`/`S35`), `lens_covers` (`FF`/`S35`), `squeeze_factor` (`1.01–3.00×`), `corner_trim_pct` (`0–40%`), `delivery_aspect` |
| Full config backup | `Downloads/Kioo/KIOO_config_<stamp>.json` | `{app:"Kioo", kind:"config_backup", version:1, settings, overlays, tools, presets}` — contains custom `.cube` LUT paths (`customLutPath`, `conversionLutPath`) but **not** the lens list |
| Custom & Lab LUTs | `Downloads/Kioo/*.cube` | Adobe `.cube`, incl. Kioo `6.6` LUMIX Lab exports (`lut_opacity`, `#LUMIXPHOTOSTYLE NAT` / `V-LOG` header tags) |

### Current Kioo export format vs the planned `kioo_session_v1.json`

Kioo today (verified in source at `a8b11ac`) exports `KIOO_takes_<stamp>.json` with `app:"Kioo"` and
`takes[]` in camelCase: `slate`, `rating` (`none`/`circle`/`keep`/`ng`), `lensLabel`, `shootContext`,
`proxyFile`, `cameraFile`, `bCamFile`, `audioFile`, `audioOffsetMs`, `slateMarkersMs`, `takeMarkers`,
`settingMarkers` (includes `lutName`), `micRig`, `lightingRig`, `notes`. Proxy names are
`KIOO_<slate>_<stamp>[_lens].mkv` (Kioo `6.8` crash-safe default) or legacy `.mp4` (not `*_PXY.mp4` yet).
Stills are `DCIM/Kioo/KIOO_<stamp>[_lens].png` (plus `6.9` Double Exposure `*_A/_B/_C.png` + `*_manifest.json`).
The Kioo repo remote is `wakilibaraka/kioo-lumix-monitor`.

**Kioo Slice `6.11`** (paired sender slice in `wakilibaraka/kioo-lumix-monitor`) adds the
`kioo_session_v1.json` Shoot Bundle export (`Downloads/Kioo/NuruSessions/<session>/`) covering
`CIRCLE`/`KEEP`/`NG` ratings, `.mkv`/`.mp4` `proxy_file` ↔ `camera_file`, `bcam_file` PiP,
`WAV`/`AAC`/`FLAC` + Clap-Sync `audio_offset_ms`/confidence, full `6.8` anamorphic geometry
(`shot_in`, `lens_covers`, `squeeze_factor` `1.01–3.00×`, `corner_trim_pct`, `delivery_aspect`),
`6.6` `.cube` LUT + `lut_opacity` + `#LUMIXPHOTOSTYLE NAT`/`V-LOG` tag, `5.0a`/`3.6` markers,
`6.5` shot list, `5.8` rig metadata (`mic_rig`, `lighting_rig`), and `1.5`/`6.9` reference stills,
plus the opt-in Bonjour (`_nuru._tcp`) HTTP Push sender and paired LAN Pull (LUT/reference still from Nuru).
Until Kioo `6.11` lands, the Nuru parser must accept **both** formats: `kioo_session_v1` (snake_case)
and current `KIOO_takes_*.json` (camelCase). The relink matcher must accept both proxy name patterns
(`*_PXY.{mkv,mp4}` and current `KIOO_*.{mkv,mp4}`).

Integration work is in Phase 7 below (replaces the earlier "Slice 1.3" idea).

---

## 5. Phase 7 — Kioo ecosystem integration (shoot-to-edit)

Goal: shoot on the S5II with Kioo → hand off to Nuru → rough cut and grade with no
manual re-entry. All Kioo interop stays a data-file contract (no Kioo code in Nuru,
no GPL code in Kioo).

### Slice 7.1 — Kioo session parser in Rust core (`core-rs`)
- Files: `core-rs/src/kioo_import.rs` (new), `core-rs/src/lib.rs`, `core-rs/src/ffi.rs`,
  `core-rs/tests/kioo.rs` (new), `core-rs/src/project.rs` (metadata field if needed).
- Parse `kioo_session_v1.json` and current `KIOO_takes_*.json` into a `KiooSession` model:
  takes (`slate`, scene/shot/take, startedAt, duration), `rating` (`CIRCLE`/`KEEP`/`NG`/none),
  `lens` (`name`, `focal_mm`, `shot_in` FF/S35, `lens_covers` FF/S35, `squeeze_factor` `1.01–3.00×`,
  `corner_trim_pct`, `delivery_aspect`), `lut_name`/custom `.cube` path, `lut_opacity`,
  `lut_style_tag` (`NAT`/`V-LOG`), `framing`, `shoot_context` (`Gimbal`/`Tripod`/`Handheld`/…),
  `proxy_file` (`.mkv`/`.mp4`) ↔ `camera_file`, `bcam_file` (Dual-REC PiP), `audio_file`
  (`WAV`/`AAC`/`FLAC`) + Clap-Sync `audio_offset_ms` + confidence, `slate_markers_ms`,
  `take_markers`, `setting_markers`, `shot_list`, `rig_metadata` (`mic_rig`, `lighting_rig`),
  `notes`, `reference_stills` (incl. Double Exposure bundles).
- Map to `.pfilm`: `KiooTake` → `Clip` (video), full `6.8` anamorphic geometry → `Desqueeze`
  (`shot_in`/`lens_covers`, `corner_trim_pct`, factor clamped `1.01–3.00×`), `lut_name`/path +
  `lut_opacity` → clip LUT, `framing`/`delivery_aspect` → canvas suggestion for the rough cut,
  `bcam_file` → optional Overlay Track 1 clip, ratings/context/markers/rig metadata → clip metadata
  and timeline markers. Expose `parse_kioo_session(path) -> KiooSession` and
  `kioo_build_rough_cut(project, session, circle_only) -> project` via UniFFI.
- Live test: `cargo test` on a real Kioo export from `Downloads/Kioo/` (add one sample to
  `core-rs/tests/data/`). Check every take, rating, desqueeze value and proxy↔camera link
  deserializes; add a synthetic `kioo_session_v1.json` fixture for the snake_case schema.
- Commit: `feat(kioo): add Kioo Take Log JSON parser and project mapper in Rust core`

### Slice 7.2 — 1-click Kioo ingest, Circle-take assembly, proxy relink
- Files: `macos-app/Sources/Nuru/Kioo/KiooIngest.swift`, `KiooMediaBinModel.swift`,
  `KiooRoughCut.swift`, `KiooRelink.swift`, SwiftUI `MediaBinView.swift` (new or existing),
  `macos-app/Tests/KiooIngestTests.swift`.
- **Import Kioo Session…** (folder or JSON drop) in the Media Bin. Show `CIRCLE` / `KEEP` / `NG` badges,
  lens/anamorphic tags, shoot contexts, and Dual-REC `bcam_file` availability.
- **Build Rough Cut (Circle Takes Only — or `CIRCLE + KEEP`):** place selected takes on the Video track in
  shoot order, with their Kioo `.cube` LUT (`lut_opacity`) and Metal anamorphic desqueeze pre-applied,
  and optionally place linked `bcam_file` clips onto Overlay Track 1; `NG` takes stay in the bin, not the timeline.
- **Relink Proxies to S5II Originals:** swap `KIOO_*_PXY.{mkv,mp4}` (and current
  `KIOO_<slate>_<stamp>[_lens].{mkv,mp4}`) for the full-res 10-bit `.MOV`/`.MP4` by take-log
  `camera_file`/`cameraFile` + filename + timecode, with a duration/fps guard. Keep the
  clip's timeline position, in/out points, LUT, desqueeze and markers, so there is zero
  timeline drift. If no exact match, show a picker; never guess silently.
- Live test: import a real Kioo shoot folder (proxies + take log), build the Circle rough
  cut, relink to S5II SD-card `.MOV` originals. Check frame-accurate swap and intact
  LUT/desqueeze; log in `benchmarks/metrics.md`.
- Commit: `feat(kioo): add Kioo session ingest, Circle-take rough cut, and proxy relinking`

### Slice 7.3 — Kioo reference wipe and wireless/USB drop
- Files: `macos-app/Sources/Nuru/Reference/ReferenceWipe.metal`,
  `ReferenceOverlay.swift`, `macos-app/Sources/Nuru/Handoff/BonjourReceiver.swift`,
  `HandoffServer.swift`, `macos-app/Tests/HandoffTests.swift`;
  `core-rs/src/kioo_import.rs` (receive-side parse hook).
- Load Kioo stills (`DCIM/Kioo/*.png`) into the Metal viewer as a **Split L/R** or **Diff**
  reference (also Split T/B, opacity 0–1, split position 0.05–0.95, flip H/V — same
  controls as Kioo's Reference drawer).
- Lightweight local **Bonjour `_nuru._tcp` HTTP receiver** in Nuru, local network
  only, listening on 127.0.0.1/LAN, no cloud. Kioo pushes takes, stills, `.cube` LUTs,
  audio (`WAV`/`AAC`/`FLAC`), and proxies (`.mkv`/`.mp4`) into the active project (multipart or file
  POST with session JSON). Security: bind only when the user enables "Kioo Handoff", require a
  per-session token shown as a QR/6-digit code, accept only `JSON`/`PNG`/`MP4`/`MOV`/`MKV`/`WAV`/`FLAC`/`CUBE`,
  size cap, reject path traversal.
- **Paired LAN Pull Endpoints (for Kioo `6.11` matching reshoots):** expose token-authenticated
  read-only `GET /kioo/luts` (active project `.cube` LUT list + download) and `GET /kioo/reference`
  (current viewer reference frame PNG) so Kioo can pull grades and framing stills back onto the phone monitor.
- Live test: send a Kioo Take Log + still from Android over local Wi-Fi to Nuru on
  macOS; check it appears in the Media Bin and the reference wipe loads. Log transfer
  time and rate in `benchmarks/metrics.md`.
- Commit: `feat(kioo): add Split L/R reference wipe and local Bonjour handoff receiver`

Dependency: the sender side (Kioo exporting `kioo_session_v1.json` and pushing/pulling over
Bonjour/HTTP) is **Kioo Slice `6.11`** in `wakilibaraka/kioo-lumix-monitor`. 7.1–7.2 work
today with current Kioo exports; 7.3 receiver can be tested with a local test client until
Kioo Slice `6.11` lands.

### End-to-End Creative Workflow Benchmark (think like a filmmaker)

Core test standard for Phase 7 (and the Phase 5 export gate). Scripts live in
`benchmarks/`; numbers and friction notes go into `STATUS_LOG.md`.

1. **On-set (Kioo):** `benchmarks/fixtures/make_kioo_shoot.sh` generates a realistic
   Kioo shoot bundle: `KIOO_takes_*.json` + `kioo_session_v1.json`, H.264 proxy MP4s,
   clean-feed `.png` reference stills, V-Log `.cube` LUT, anamorphic lens (Sirui 1.6×),
   backup WAV audio, and matching S5II-like camera `.MOV` files (10-bit 4:2:2) for
   relinking.
2. **Ingest & assembly:** `benchmarks/e2e_kioo_workflow.sh` drops the session into Nuru:
   check Circle/NG badges, lens metadata, and 1-click **Build Rough Cut (Circle Takes
   Only)**.
3. **Edit & grade:** check instant V-Log → V-709 Metal LUT, live anamorphic desqueeze,
   Split L/R reference wipe against the Kioo still, clap sync with the backup WAV,
   trims/splits/speed ramps, and **0 dropped frames**.
4. **Relink & export:** **Relink Proxies to S5II Originals** (`.MOV`) with zero timeline
   drift → hardware VideoToolbox export (4K 10-bit) → check color accuracy, desqueeze
   pixel preservation, and export speed **> 1.5× realtime**.
5. **Optimize friction:** log every slower-than-expected step, latency spike, memory
   growth or extra click in `STATUS_LOG.md`, then fix it before the gate closes.

The benchmark must also pass with a real Kioo export from the user's phone and real
S5II `.MOV` files when hardware is available; until then the synthetic fixture is the
repeatable baseline.

---

## 6. Branding, license and attribution (Rule #8)

- **Name:** Nuru. **Bundle ID:** `baraka.nuru.id`.
- **License:** keep `GPL-3.0-or-later`. Keep every upstream copyright header
  (`SPDX-License-Identifier: GPL-3.0-or-later`, `Copyright (C) 2026 Dennis Walter Godowsky`)
  in ported Rust files, `LICENSE`, `TRADEMARKS.md` and `THIRD-PARTY.md`.
- **Credits:** Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech) is credited in
  `README.md`, `NOTICE` and the macOS "About Nuru" panel (text below).
- **Trademark sweep (do before first Phase 2 build, finish before any release):**
  - remove "Phosphor" / "Phosphor Film" from UI strings, window titles, app display name,
    `CFBundleName`, menu items, Help/About text;
  - replace the app icon (`data/icons/**` is Phosphor's icon — do not reuse);
  - rename runtime identifiers: command socket `phosphor-film.sock` → `nuru.sock`,
    config dir `~/.config/phosphor-film` → Nuru Application Support, recovery dir
    `phosphor-film/recovery`, env var `PHOSPHOR_LLAMA_SERVER` → `NURU_LLAMA_SERVER`,
    crate name `phosphor-film` → `nuru-core`;
  - drop `data/io.github.the_cate_tech.PhosphorFilm.*` (metainfo, mime) and upstream
    `build-aux/` packaging. Upstream `docs/` and `THIRD-PARTY.md` stay for provenance.
  - The About panel must say Nuru is an independent port and is not affiliated with or
    endorsed by Cate-Tech.

macOS "About Nuru" credits text:
```
Nuru — Native macOS Video Editor for Lumix S5II / S5IIX
Built with SwiftUI, Metal, VideoToolbox, and Rust.

Based on Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).
Original Copyright © 2026 Dennis Walter Godowsky.
Licensed under the GNU General Public License v3.0 or later (GPL-3.0-or-later).
```

---

## 7. Decisions (approved before Phase 1)

1. **Project root:** `~/Desktop/Lumix/Nuru/` (fork of upstream, remotes set) — approved.
2. **Rust install:** rustup install in Slice 1.1 — approved.
3. **Kioo interop:** Phase 7 (Slices 7.1–7.3), parser accepts both current
   `KIOO_takes_*.json` and planned `kioo_session_v1.json`. The Kioo-side sender
   (`kioo_session_v1` export + Bonjour push) is a separate slice in `kioo-lumix-monitor` —
   approved.
4. **Export:** native AVFoundation/VideoToolbox first (MP4/MOV/M4A/WAV) + optional `ffmpeg`
   fallback for AVI/GIF/FLAC/Opus/MKV (and AC-3 / `.m2ts` if kept) — approved.

---

## 8. Added features — Slices 3.2 + 5.1 (2026-12-24)

These go beyond the original Phase 0 blueprint and are now part of the plan.

### Slice 3.2 — Timeline quick edits (cut, crop, rename, small UI wins)
- Core (`core-rs`): `Clip.rename` (optional, serde default, shows on `Clip::name`),
  FFI `rename_clip`, `delete_clip` (ripple delete), `trim_clip_start_to`,
  `trim_clip_end_to` (ripple trims to the playhead). All are undoable.
- Viewer: `CropParameters` (centred aspect crop combined with the desqueeze keep
  rect in `MetalFrameRenderer.frameGeometry`); Crop menu with Off, 16:9, 9:16,
  1:1, 4:5, 4:3, 2.39:1, 2.76:1.
- Timeline UI: click to select, double-click / Rename… sheet, Split (S), Trim In (Q),
  Trim Out (W), Delete (⌫), right-click menu.
- Small wins: frame step `←` / `→`, Home / End, frame-rate-aware timecode, clip
  highlight, clip count in the stats line, multi-file Add Clip.
- Planned next: drag to move, trim handles, reorder, copy/paste, autosave, `.pfilm`
  save/open UI, freehand crop edges.

### Slice 5.1 — Hardware export (AVAssetWriter + VideoToolbox)
- `VideoExporter.swift` (`runExport`, `ExportController`): `AVAssetReader` decodes
  10-bit frames; Metal bakes grade, LUT, desqueeze and crop; `AVAssetWriter` +
  VideoToolbox encodes:
  - **MOV · HEVC 10-bit** (Main 10, yuv420p10le): Metal renders into 64RGBAHalf
    IOSurface pixel buffers, encoder writes 10-bit HEVC.
  - **MP4 · H.264 High 8-bit** (yuv420p): Metal renders into 32BGRA pixel buffers.
  - Output size follows first-clip source × desqueeze × crop; BT.709 colour tags;
    bitrate ≈ 0.09 bpp (HEVC) / 0.18 bpp (H.264), clamped 6–160 Mbit/s.
  - Source audio is exported as AAC stereo 48 kHz; video and audio are fed on
    separate threads so the writer can interleave its inputs.
- UI: Export… (⌘E) sheet with codec choice, output size, progress and result summary.
- Benchmark gate: 4K open-gate export faster than 1.5× realtime (measured 1.68×
  HEVC 10-bit, 1.71× H.264 on Apple M3 with LUT + grade baked in).
- Planned next: ProRes and extra formats (via ffmpeg fallback), resolution presets,
  export range / selection only, black-fill for gaps, per-clip grades and audio mix.

## 9. Phase 3.3–3.5 + LUT library + side-panel plan (started 2026-12-24)

### Slice 3.3 — Complete timeline + session safety
- **Audio playback**: the timeline `AVMutableComposition` also gets an audio track
  from each clip that has sound, so `AVPlayer` plays audio in sync with video. Mute
  key `M`. Export already writes AAC stereo.
- **Autosave + recovery**: after each edit and viewer change a debounced copy of the
  project (`session.pfilm`) and viewer state (`viewer.json`: grade, LUT path,
  desqueeze, crop, playhead) is written to
  `~/Library/Application Support/Nuru/recovery/`. It is also written on quit. On the
  next launch Nuru restores it automatically (progress survives close / crash / power
  cut). **New Project, Open Project…, Save, Save As…** work with `.pfilm` files via
  the File menu.
- **Trim handles**: drag the left / right edge of the selected clip; committed once on
  release as one undo step (ripple trim like Q/W).
- **Drag move + reorder**: drag a clip bar; snaps to clip edges (0.25 s), never
  overlaps, lands in the nearest free gap (moving past another clip reorders it).
  One undo step per drop.
- **Copy / paste clip**: ⌘C / ⌘V; paste at the playhead pushes later clips right
  (core `Clipboard` + `edit::paste`).
- **Stress test**: long timeline bench + repeated seek/load/export loop, RAM, CPU,
  dropped frames, audio track present, end-of-play rewind.

### Slice 3.4 — LUT Library
- Built-in **LUT Library** menu in the grade bar, grouped by use/style. Reads
  `~/Library/Application Support/Nuru/luts/<Category>/*.cube` (and still supports
  Load LUT… for any `.cube`).
- `scripts/fetch-luts.sh` downloads free, licence-checked LUTs into
  `test-media/luts/` and installs them in the app LUT folder:
  - **LUMIX V-Log** — Panasonic official `VLog_to_V709_forV35_ver100` (verified
    official download) + LUMIX Color Lab creator V-Log LUTs (MIT LUMIX V-Log LUT
    collection mirror: dramaticviolet, cinebasemodeA, desert, sengo, HollywoodBlue
    Day/Night, Dramatic BlockBuster, Majestic Noir, Nostalgic BleachByPass,
    Realistic Cinetone, Realistic Filmtone).
  - **Natural / CineLike / Standard** — photo-style LUTs from the same free
    collection where available (Natural LUMIX, Filmlike-V2, Teal & Orange-D2,
    Old Cinema-S, Teal Flat-S, Dark Night-S); Panasonic's Color Lab site requires a
    LUMIX BASE TOKYO login for the original files, so the fetched copies come from
    the credited MIT collection; the app also loads files the user downloads.
  - **Cinematic, Film stocks, Portrait/Wedding, Travel & Nature, Moody, Black &
    White, Commercial, Vintage, Stylized, Log conversions** from the EditClips free
    pack (110 LUTs, free for commercial use, no credit needed) — at least 20 LUTs
    installed, 20+ categories.
- **LUMIX Lab Top 10**: Panasonic shows this ranking only inside the LUMIX Lab app
  (no public list/URLs). Plan: user exports/saves those `.cube` files from LUMIX Lab
  into the LUT folder; Nuru lists them automatically. Catalog file (`docs/luts.md` +
  `scripts/fetch-luts.sh`) records source and licence for every LUT.

### Slice 3.5 — Fast UI wins, aspect info, preview quality
- **Aspect ratio info**: Crop menu items name their use and the grade bar shows the
  current output shape and size, e.g. `16:9 · YouTube/TV · 3840×2160`,
  `9:16 · Reels/Shorts/TikTok · 1440×2560`, `1:1 · square post · 2560×2560`,
  `4:5 · portrait post`, `4:3 · classic`, `2.39:1 · scope`, `2.76:1 · ultra`.
  Export sheet repeats the social hint.
- **Guides (G)** (idea from Kioo frame guides / safe zones): cycle Off → Thirds →
  Social safe (90 %); drawn on the fitted picture area (works with crop/desqueeze).
- **Playback easy wins**: when playback reaches the end Nuru pauses and moves the
  playhead back to the start so Play restarts; mute `M`; Home / End, frame step
  already in. Current timecode fps-aware.
- **Preview quality** (Full / 1/2 / 1/4): scales the `MTKView` drawable size. Advice:
  hardware 4K decode and LUT shader cost stay the same; smaller drawable cuts GPU
  fragment + scanout/display work and battery/heat, not decoder load. Export always
  renders at full quality, so preview quality never affects output. Expect a modest
  GPU / thermal gain, not a large speed gain.
- **Export speed**: keep hardware VideoToolbox HEVC Main 10 / H.264 High; no bitrate
  or resolution cuts. Advise future quality-preserving wins: skip re-encode for
  untouched clips (smart render), background/queue export, ProRes hardware for
  masters. Do not lower quality for speed.

### Side-panel layout plan (empty left/right space)
Keep LUT, grade sliders, desqueeze + crop, timeline and export where they are for now.
- **Left rail (media + projects)**: recent `.pfilm` projects, Media bin (imported
  clips with thumbnails, double-click to add, drag to timeline), LUT Library browser
  with previews, recovery notice. Collapsible; hidden when window is narrow.
- **Right rail (inspector)**: selected-clip properties (name, trim, source), Crop /
  aspect + social output size with safe-zone preview, View options (preview quality,
  guides, mute), then Export presets (format, size, estimated time) and later audio
  mixer. Desqueeze can move here once the rail exists; LUT and grade stay in the
  grade bar.
- **Preferences**: remember rail visibility / width, preview quality, last LUT
  folder and default export codec (HEVC 10-bit).

## 10. Phase 6 — Local AI (implemented 2026-12-25)

Built native on macOS, without GStreamer. Both models are optional and never
downloaded by Nuru; everything stays on the machine.

### Slice 6.1 — Captions (`whisper.cpp` / faster-whisper)
- Engine discovery in `LocalEngines` mirrors core `engines.rs`: Nuru engines
  folder (`~/Library/Application Support/Nuru/engines`) first, upstream
  `~/.local/share/phosphor` fallback, `whisper-cli`/`whisper-cpp` on `PATH` with
  `ggml-*.bin` models, and faster-whisper `venv/bin/python` + `whisper/` models.
- `CaptionAudio.writeMixWAV` renders the same multi-track timeline mix as export
  (`AudioEngineMixer.renderMixToFile`), checks loudness through the master
  limiter, converts to 16 kHz mono 16-bit WAV (`AVAudioConverter`), and hands it
  to the speech process. `SpeechCaptioner` parses whisper.cpp timestamp lines or
  faster-whisper JSON lines, drops noise markers, and groups words into captions
  of at most 74 characters and 6 seconds (`CaptionText`).
- Core FFI: `captionsJson`, `setCaptionsJson`, `captionsToSrt`, `captionsFromSrt`
  reusing `core-rs/src/captions.rs`. Captions persist inside `.pfilm`, render
  through `OverlayCompositor` (bottom boxed text, track index 2) in the viewer and
  in export, and are one undoable step per batch.
- UI: Tools → Local AI… → Captions: engine/language pickers, Write Captions,
  Stop, Import SRT…, Export SRT…, Clear Captions, caption list.

### Slice 6.2 — GGUF assistant (`llama.cpp`)
- `LocalAssistant` finds `llama-server` (`NURU_LLAMA_SERVER`, Nuru engines
  folder, upstream fallback, `PATH`), validates the `.gguf` magic, picks a free
  127.0.0.1 port and random key, starts the server from a wrapper shell that
  kills the child on eject or parent exit, waits for `/health`, and talks to
  `/v1/chat/completions` with a JSON schema.
- `AssistantPrompt` gives the model the clip list, duration, canvas, captions
  and a fixed command list: `split`, `delete`, `speed`, `volume`, `rename`,
  `set_duration`. Unknown commands, bad values and unknown clip ids are dropped
  before the UI shows proposals.
- Core FFI `applyEdits` validates every command again and runs the whole batch
  in one `mutate` transaction, so one Undo reverts it and any invalid edit rolls
  the batch back. The assistant cannot open, save, export or delete files.
- UI: Local AI… → Assistant: Choose GGUF Model…, Eject, question field, answer
  text, proposal list, Apply / Discard.

### Slice 6.3 — Command bus
- Off by default. Toggle in the Local AI sheet persists in UserDefaults
  (`nuru.commandBusEnabled`). `LocalCommandServer` binds
  `~/Library/Application Support/Nuru/nuru.sock`, sets `0600`, and serves JSON
  lines on a background queue, dispatching each command to the main actor.
- `Nuru --cmd '<json>'` runs in `NuruApp.init()` before any window appears,
  connects to the socket, prints the reply and exits 0/1. Without the bus, the
  CLI prints a JSON error.
- Supported: `ping`, `list_commands`, `status`, `play`, `pause`, `seek`, `split`,
  `delete`, `speed`, `volume`, `rename`, `set_duration`, `caption.add`,
  `caption.clear`, `undo`, `redo`, `save`. `docs/COMMANDS.md` is current.
- Verified live on installed Nuru 0.5.0 (5): socket `srw-------`, `--cmd ping`
  → pong, `--cmd status` returned 4 clips and canvas, `--cmd seek` returned 0.5,
  `list_commands` returned the catalogue. Bus defaults restored off and socket
  removed after the check.

### Verified / gaps
- Automated: Rust 117 core + golden edit + 2 local-AI tests; Swift 39 tests
  including 7 local-AI tests (SRT round-trip, wrapping, whisper line parsing,
  caption grouping, schema/parse filtering, 16 kHz WAV conversion, 0600 socket
  ping, fake whisper-cli process, fake llama-server load/ask/eject).
- Gaps: no bundled models and no real speech/GGUF model was available in this
  environment, so real transcription and model answer quality were not checked;
  whisper.cpp captions keep model timestamps (no silence tightening); captions
  cannot be edited word-by-word in the sheet; no frame vision (`mmproj`); the
  command bus exposes the macOS app subset, not every upstream command.

## Phase 0 checklist

- [x] Upstream cloned and audited (fork of `The-Cate-Tech/phosphor-film`, commit `d110846`)
- [x] Every `src/` module classified (keep / replace)
- [x] Reuse check for DESQUEEZE, EXPORT, AUDIO-SYNC, COMMANDS
- [x] Workspace blueprint
- [x] Kioo audit and interop contract
- [x] Rule #8 branding, license and attribution applied to plan and README (Nuru)
- [x] Your approval → start Phase 1, Slice 1.1

## Progress snapshot

| Slice | What | Commit |
|---|---|---|
| Phase 0 | Audit, reuse check, blueprint | `39f8cf7` |
| 1.1 | Pure Rust core extracted into `core-rs` (102 tests) | `5dd00ba` |
| 1.2 | Undo/redo, UniFFI bridge (`NuruCore`), macOS build script (109 Rust + 2 Swift tests) | `bdd74ac` |
| 2.1 | Zero-copy VideoToolbox → Metal 10-bit player + app shell | `ea25d71` |
| 2.2 | Real-time 3D `.cube` LUT + colour grade (GPU parity 0.0031) | `626fdb8` |
| 2.3 | Anamorphic desqueeze, vertex/viewport, 160×160 grid check | `eeb885a` |
| 3.1 | Native timeline: multi-clip playback, scrub, split, undo/redo | `668c0be` |
| 3.2 | Quick edits: rename, trim in/out, ripple delete, crop presets, frame step | this commit |
| 5.1 | Hardware export: HEVC 10-bit MOV / H.264 MP4, AAC audio, edits baked | `203269b` |
| 3.3 | Audio playback, autosave/recovery, `.pfilm` New/Open/Save, trim handles, drag move, copy/paste | this work |
| 3.4 | LUT Library (grouped free LUTs, Panasonic official + LUMIX creator looks + free packs) | this work |
| 3.5 | Aspect/social info, guides, end-of-play rewind, preview quality (Full/1/2/1/4) | `7afc3a2` |
| 6 | Local AI: captions, GGUF assistant, 0600 command bus + CLI (120 Rust + 39 Swift tests) | Phase 6 commit |

