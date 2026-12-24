# Nuru — Status Log

Living log, same pattern as Kioo. One entry per completed slice: what was verified,
measured numbers, and known gaps. Update this file in the same commit as the slice.

Status keys: **Verified** = command was run and this is its output. **Human needed** =
cannot be checked without the user's screen or hardware. **Gaps** = known limits.

---

## 2026-12-24 — Phase 0: Audit & architecture

- Commit: `39f8cf7` (later renamed to Nuru, then `6f40608`/`bdd74ac`)
- Files: `PORTING_PLAN.md`, `README.md`, `.gitignore`, `docs/media/*`
- Verified: upstream `phosphor-film` v0.2.1 (`d110846`) audited; every module classified
  keep/replace; Kioo export formats read from source (`lumix_monitor/lib/models/take_log.dart`,
  `manual_lens.dart`, `proxy_recorder.dart`, `kioo_config_backup.dart`).
- Human needed: review of the plan and design choices (approved).
- Gaps: no code yet; no test media; Rust not installed at that point.

## 2026-12-24 — Slice 1.1: Pure Rust core (`core-rs`)

- Commit: `5dd00ba` — `refactor(core): decouple platform-agnostic engine from GTK4 and GStreamer`
- Files: `core-rs/` (18 modules + `nuru-core` crate), `.gitignore`
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml` on `aarch64-apple-darwin` (Rust 1.100.1):
    **102 passed, 0 failed**.
  - `cargo tree`: only `dirs`, `rayon`, `rustfft`, `serde`, `serde_json` (+ dev `tempfile`).
    No `gtk`, `gstreamer`, `libadwaita` crates.
  - Removed the GStreamer audio decoder from `audiosync.rs`; `commands.rs` uses a `Host`
    trait for green-screen frame lookup; Linux-only `prctl` is gated by `cfg`.
- Gaps: upstream Linux `src/`, `tests/` kept for reference (do not build on macOS).

## 2026-12-24 — Housekeeping: bundle ID and engines path

- Commit: `f570fd9` — `chore(config): set bundle ID to baraka.nuru.id and prefer Nuru engines path`
- Verified: grep for `com.baraka.nuru` / `com.wakilibaraka.nuru` = 0 matches.
  `engines.rs` checks `~/Library/Application Support/Nuru/engines` first, then
  `~/.local/share/phosphor`; new test `nuru_engines_win_over_upstream_fallback` passes.

## 2026-12-24 — Slice 1.2: Undo/redo + UniFFI Swift bridge

- Commit: `bdd74ac` — `feat(bridge): add undo/redo, UniFFI Rust-to-Swift bindings, and macOS build script`
- Files: `core-rs/src/history.rs`, `core-rs/src/ffi.rs`, `core-rs/src/lib.rs`,
  `core-rs/Cargo.toml`, `core-rs/uniffi.toml`, `core-rs/src/bin/uniffi-bindgen-swift.rs`,
  `scripts/build-rust-macos.sh`, `macos-app/Package.swift`,
  `macos-app/Tests/NuruCoreTests/NuruBridgeTests.swift`
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **109 passed, 0 failed**
    (102 + 3 history + 3 bridge + 1 engines test).
  - `./scripts/build-rust-macos.sh`: builds `libnuru_core.a` (`aarch64-apple-darwin`),
    generates `NuruCore.swift` + `NuruCoreFFI.h` + `module.modulemap`, creates
    `macos-app/Frameworks/NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app`: **Executed 2 tests, 0 failures** (create
    project, add clip, trim, undo, redo, rejected edit, split, save + reload, audio track).
- Metrics: bridge round trip (add + trim + undo + redo + split + save + load) ≈ **2 ms**.
- Human needed: none for the automated checks.
- Gaps:
  - Swift test uses a fake clip path; no real S5II `.MOV` decode yet (Slice 2.1).
  - Undo history is in memory only; not saved in `.pfilm` (matches upstream).
  - Generated bindings and XCFramework are gitignored; run the build script after clone.

## 2026-12-24 — Slice 2.1: Zero-copy 10-bit playback + macOS app shell

- Commit: `feat(player): add zero-copy 10-bit AVFoundation to Metal playback pipeline`
- Files: `macos-app/Package.swift`, `macos-app/Sources/NuruPlayer/{MetalFrameRenderer,
  VideoPlaybackEngine,PlayerRenderView,Benchmark}.swift`, `macos-app/Sources/NuruApp/
  {NuruApp,PlayerScreen,QuickGuideView}.swift`, `macos-app/Sources/NuruBench/main.swift`,
  `macos-app/Tests/NuruPlayerTests/PlaybackPipelineTests.swift`,
  `macos-app/Resources/Info.plist`, `scripts/{playback-benchmark,package-app}.sh`,
  `docs/manual/{README.md,chapters/01_quickstart.md,chapters/04_shortcuts_help.md,chapters/05_player.md}`
- Verified:
  - `swift test --package-path macos-app`: **5 tests pass** (3 NuruPlayerTests +
    2 NuruCoreTests). Player tests cover BGRA zero-copy wrap/render, 10-bit P010
    biplanar YUV shader (grey + red readback from Metal texture), and AVFoundation
    10-bit playback (1920x1080 x420, 0 drops, avg 3.7 ms debug render).
  - `scripts/playback-benchmark.sh 10` (release, Apple M3):
    - **P1011097.MP4** (real Lumix open gate 3840×2560, HEVC Main 10, 25 fps, 4.8 s):
      120/120 frames rendered, output **x420 (10-bit biplanar video range)**,
      avg **5.04 ms** / max 156.09 ms (first frame warm-up), **0 dropped frames**,
      **8.4 % CPU**, **49.9 MB** peak RAM.
    - **S5II_4K_10bit_422.MOV** (3840×2160, H.264 High 4:2:2 10-bit, 23.976 fps):
      95/95 frames rendered, output **x420 10-bit**, avg **5.10 ms** / max 204.36 ms
      (first frame), **0 dropped frames**, **8.6 % CPU**, **49.5 MB** peak RAM.
  - `./scripts/package-app.sh`: builds `macos-app/build/Nuru.app` with
    `CFBundleIdentifier = baraka.nuru.id`.
- Notes: `AVPlayerItemVideoOutput` with a 10-bit request (`x420`) keeps 10-bit
  frames for both HEVC 4:2:0 and H.264 4:2:2 Lumix media. Requesting `x422`
  directly returned 0 frames for the H.264 4:2:2 file on this Mac.
- Human needed: visual check of Nuru.app on screen (planned after Slice 2.3).
- Gaps: no LUT/grade or desqueeze in the player yet (Slices 2.2 / 2.3); single
  clip only; no audio controls; first rendered frame spikes to ~150–200 ms.

## 2026-12-24 — Slice 2.2: Real-time 3D .cube LUT + colour grade shader

- Commit: `feat(metal): implement real-time 3D .cube LUT and color grading shader`
- Files: `core-rs/src/ffi.rs` (LUT + grade reference exports), regenerated
  `NuruCore` bindings, `macos-app/Sources/NuruPlayer/{RenderParameters.swift,
  MetalFrameRenderer.swift,Benchmark.swift,PlayerRenderView.swift,VideoPlaybackEngine.swift}`,
  `macos-app/Sources/NuruApp/{PlayerScreen.swift,QuickGuideView.swift}`,
  `macos-app/Sources/NuruBench/main.swift`, `macos-app/Package.swift`,
  `macos-app/Tests/NuruPlayerTests/PlaybackPipelineTests.swift`,
  `scripts/playback-benchmark.sh`, `docs/manual/`.
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **110 passed, 0 failed**
    (new test: `load_lut` + `grade_reference` round trip, swap LUT + grade).
  - `swift test --package-path macos-app`: **6 tests pass** (4 player + 2 core).
    `testGradeMatchesCoreReference`: official `VLog_to_V709_forV35_ver100.cube`
    (33³) uploaded as `type3D` RGBA16Float, all controls active — GPU vs
    `nuru-core` CPU reference **max error 0.0031** (8-bit step = 0.0039;
    tolerance 0.025). Bypass render differs from graded (A/B works).
  - `scripts/playback-benchmark.sh 10` (release, Apple M3):
    - `P1011097.MP4` raw: 120/120 frames, x420 10-bit, avg **2.97 ms** / max 10.27 ms,
      0 dropped, 9.2 % CPU, 54.5 MB RAM.
    - `S5II_4K_10bit_422.MOV` raw: 95/95 frames, x420 10-bit, avg **2.90 ms** / max
      6.97 ms, 0 dropped, 10.2 % CPU, 53.9 MB RAM.
    - `P1011097.MP4` + 33³ V-Log LUT + grade (temp 15, tint -5, exposure 0.35 EV,
      shadows 12, highlights -10, contrast 15, saturation 8): 120/120 frames,
      x420 10-bit, avg **3.61 ms** / max 12.73 ms (**gate < 8 ms passed**),
      **0 dropped**, 10.2 % CPU, 57.1 MB RAM.
- Notes: LUT texture uses linear filtering at `(p*(n-1)+0.5)/n` so the GPU
  lattice matches `Lut3d::apply` exactly; shader is a line-for-line port of
  `grade.rs` (gamma 2.2 exposure, 0.435 contrast pivot, BT.709 luma). UI: grade
  bar with Load LUT…, 8 sliders, A/B Bypass (B), Reset Grade.
- Human needed: visual check of the grade controls and picture on screen (after
  Slice 2.3).
- Gaps: desqueeze not in player yet (2.3); grade per viewer, not yet stored in
  `.pfilm` clips; style presets and chroma key not exposed in the GPU shader yet.

## 2026-12-24 — Slice 2.3: Real-time anamorphic desqueeze

- Commit: `feat(metal): add real-time anamorphic desqueeze transform`
- Files: `core-rs/src/ffi.rs` (desqueeze presets, factors, geometry exports + test),
  regenerated `NuruCore` bindings, `macos-app/Sources/NuruPlayer/{RenderParameters.swift,
  MetalFrameRenderer.swift,Benchmark.swift}`, `macos-app/Sources/NuruApp/{PlayerScreen.swift,
  QuickGuideView.swift}`, `macos-app/Sources/NuruBench/main.swift`,
  `macos-app/Tests/NuruPlayerTests/PlaybackPipelineTests.swift`,
  `scripts/playback-benchmark.sh`, `docs/manual/`, `README.md`.
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **111 passed, 0 failed**
    (new test `desqueeze_presets_and_geometry`: Sirui Venus 1.6 preset present,
    min 1.01 / max 3.00, Full Frame quick factors contain 1.6, Super 35 contain 1.35,
    1920×1280 @ 1.6× → 3072×1280 with keep 0,0,1920,1280; 2.39 crop trims and
    reshapes; bad direction / coverage rejected).
  - `swift test --package-path macos-app`: **7 tests pass** (5 player + 2 core;
    0 failures). `testAnamorphicDesqueezeGridBecomesSquare`: plays
    `anamorphic_1.6x_squeezed_1920x1280.MOV`, geometry from `nuru-core`
    (3072×1280, output aspect 2.400), renders raw and desqueezed frames into
    offscreen Metal targets and measures grid-line spacing from luma profiles:
    **stored 100×160 px → rendered 160×160 px, ratio 1.000** (tolerance ±3 px,
    ±0.02), **43 frames, 0 dropped**, avg 3.04 ms debug render.
  - `scripts/playback-benchmark.sh 10` + standalone anamorphic run (release, Apple M3):
    - `anamorphic_1.6x_squeezed_1920x1280.MOV` with `--desqueeze 1.6`: 48/48 frames,
      x420 10-bit, geometry "desqueeze 1.60x, keep 0,0,1,1, output aspect 2.400",
      avg **2.17 ms** / max 4.97 ms (script run); standalone 5 s run: avg **1.93 ms** /
      max 4.53 ms, **0 dropped**, **7.1 % CPU**, **35.8 MB RAM**.
    - Regression runs unchanged: `P1011097.MP4` raw 2.96 ms, 0 dropped, 8.5 % CPU;
      `S5II_4K_10bit_422.MOV` 2.93 ms, 0 dropped, 9.6 % CPU; graded `P1011097.MP4`
      3.62 ms avg / 7.24 ms max, 0 dropped, 8.9 % CPU, 56.5 MB RAM.
  - `./scripts/package-app.sh`: builds `macos-app/build/Nuru.app`,
    `CFBundleIdentifier = baraka.nuru.id`.
- Notes: desqueeze is a Metal vertex-shader UV keep-rect plus a viewport aspect-fit
  (`out_w / out_h`); no pixel copy and no re-encode. UI: grade bar → Desqueeze row
  with Presets menu (Full Frame quick factors + Sirui lens presets from `nuru-core`),
  1.00×–3.00× slider, and **D** toggles 1.6× / Off. `nuru-bench --desqueeze 1.6`
  computes the geometry through `nuru-core`.
- Human needed: visual check of the running Nuru.app window (desqueeze control +
  picture) before Phase 3.
- Gaps: desqueeze UI uses Full Frame coverage, Stretch Width, no extra vignette or
  delivery-aspect crop (core supports them; UI comes with clip lens settings in
  Phase 3). Grade/desqueeze are viewer state, not yet stored in `.pfilm`.

## 2026-12-24 — Slice 3.1: Native timeline playback, scrub and edits

- Commit: `feat(timeline): add native multi-clip timeline playback, scrubbing and edits`
- Files: `macos-app/Sources/NuruPlayer/{VideoPlaybackEngine.swift,
  TimelineBenchmark.swift,Benchmark.swift}`, `macos-app/Sources/NuruApp/{PlayerScreen.swift,
  QuickGuideView.swift}`, `macos-app/Sources/NuruBench/main.swift`,
  `macos-app/Tests/NuruPlayerTests/TimelinePlaybackTests.swift`,
  `scripts/timeline-benchmark.sh`, `docs/manual/`, `README.md`.
- Verified:
  - `swift test --package-path macos-app`: **8 tests pass** (6 player + 2 core;
    0 failures), including new `testTimelinePlaysTwelveClipsAndScrubs`:
    12 clips × 0.3 s from `P1011097.MP4` built through `nuru-core`, mapped to
    `TimelineClip`, loaded as one `AVMutableComposition`; full real-time playback
    95 rendered frames, 10-bit, **0 dropped**; 12/12 scrub seeks; debug scrub
    avg **11.7 ms** / p95 30.6 ms / max 30.6 ms; split at 1.05 s → 13 clips,
    undo → 12 clips.
  - `scripts/timeline-benchmark.sh 12 12` (release, Apple M3): 12 clips of
    `P1011097.MP4` (0.4 s each, 4.80 s): 118/118 frames rendered, output
    **x420 10-bit**, **0 dropped frames**, **7.4 % CPU**, **48.6 MB RAM**,
    scrub seek-to-first-frame latency **avg 19.0 ms**, **p95 / max 42.3 ms**
    across 12 seeks. (Render avg 10.34 ms incl. 157.74 ms first-frame warm-up.)
  - Single-clip regression (`nuru-bench P1011097.MP4 10`): 119/119 frames,
    x420 10-bit, 0 dropped, 7.2 % CPU, 48.4 MB RAM.
  - `./scripts/package-app.sh`: builds `macos-app/build/Nuru.app` (`baraka.nuru.id`).
- Notes: timeline = `AVMutableComposition` on one video track with gaps as black,
  played by the existing zero-copy 10-bit video output; playhead scrub reads
  `AVPlayerItemVideoOutput.copyPixelBuffer(forItemTime:)` directly because
  `hasNewPixelBuffer` stays false while paused. UI: bottom Timeline bar with clip
  bars, playhead, click/drag scrub, Add Clip… (⌘O, multi-select, drag-drop),
  Split at Playhead (`S`), Undo (⌘Z), Redo (⇧⌘Z). Fixed `play()` to allow
  timeline loads (it guarded the single-clip URL).
- Human needed: visual check of the timeline bar, scrub, split/undo on screen.
- Gaps: video track only; no trim handles / drag / delete / reorder / copy-paste;
  no autosave or `.pfilm` open/save UI; mixed frame-size clips play at the first
  clip's natural size; grade and desqueeze are viewer-wide, not per clip; no
  audio tracks in playback yet.

## 2026-12-24 — Slices 3.2 + 5.1: Timeline quick edits + hardware export

- Commit: `feat(export): add hardware HEVC/H.264 export and quick timeline edits`
- Files: `core-rs/src/{project.rs,edit.rs,ffi.rs}` (`Clip.rename`, FFI rename / ripple
  delete / trim-to-playhead), regenerated `NuruCore` bindings,
  `macos-app/Sources/NuruPlayer/{RenderParameters.swift,MetalFrameRenderer.swift,
  VideoExporter.swift,VideoPlaybackEngine.swift,Benchmark.swift}`,
  `macos-app/Sources/NuruApp/{PlayerScreen.swift,QuickGuideView.swift}`,
  `macos-app/Sources/NuruBench/main.swift`, `macos-app/Tests/NuruPlayerTests/
  {PlaybackPipelineTests.swift,TimelinePlaybackTests.swift,ExportTests.swift}`,
  `scripts/export-benchmark.sh`, `docs/manual/`, `PORTING_PLAN.md`, `README.md`.
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **112 passed, 0 failed**
    (new `rename_trim_delete_quick_edits`: rename + blank clears name; trim head
    moves in-point and ripples later clip; trim tail ripples; ripple delete; undo
    restores; bad trims / missing id rejected).
  - `swift test --package-path macos-app`: **11 tests pass** (9 player + 2 core),
    0 failures:
    - `testCropGeometryAndExportTargets`: 4:3 → 1:1 crop keeps x=0.125 w=0.75
      aspect 1.0; cropped render cuts red side bars; renders into 32BGRA and
      64RGBAHalf CVPixelBuffer targets; output size 3840×2560 → 16:9 = 3840×2160.
    - `testTimelinePlaysTwelveClipsAndScrubs`: adds rename, trim in/out, ripple
      delete and undo through `NuruCore` (12 clips restored after undo).
    - `testExportBakesDesqueezeCropAndKeepsTenBit`: anamorphic fixture 1.0 s at
      1.6× + 1:1 crop exported to H.264 MP4 (1280×1280, 24 frames, decoded grid
      **159×160 px** → 1:1) and HEVC MOV (**10 bits per component**, Main 10).
    - `testExportBakesGradeAndIncludesAudio`: +1.5 EV export mean luma **76.6** vs
      bypass **49.1**; AAC stereo audio track written.
  - `scripts/export-benchmark.sh` (release, Apple M3, `P1011097.MP4` 4.80 s
    3840×2560, 33³ V-Log LUT + grade baked in, source AAC audio):
    - HEVC 10-bit MOV: **12.7 MB**, 120 frames, audio AAC stereo 48 kHz,
      **2.86 s = 1.68× realtime**; ffprobe `hevc,Main 10,3840,2560,yuv420p10le`.
    - H.264 MP4: **22.0 MB**, 120 frames, audio AAC stereo 48 kHz, **2.80 s =
      1.71× realtime**; ffprobe `h264,High,3840,2560,yuv420p`.
    - Gate > 1.5× realtime passed for both.
  - `./scripts/package-app.sh`: builds `macos-app/build/Nuru.app` (`baraka.nuru.id`).
- Notes: HEVC 10-bit export renders Metal into 64RGBAHalf IOSurface pixel buffers
  (AVAssetWriter + VideoToolbox converts to HEVC Main 10); H.264 exports use 32BGRA.
  Audio uses its own AVAssetReader and a second thread because AVAssetWriter
  interleaves inputs (a video-first pass stalled on 4K with sound); video output is
  still 10-bit x420 decoded and graded in Metal. Crop is a centred aspect crop
  combined with the desqueeze keep rect in the vertex shader/viewport. Quick cut
  ops use core ripple trim/delete. Rename stored in `Clip.rename` (serde default,
  old `.pfilm` files still load). Timecode now uses the timeline fps.
- Human needed: visual check of crop, clip selection/rename sheet, cut buttons and
  the export sheet/progress on screen.
- Gaps: timeline is video track only; drag move, trim handles, reorder, copy/paste,
  autosave and `.pfilm` save/open UI not built yet. Crop has aspect presets only
  (no freehand edges). Export assumes a gapless video track (gaps are skipped, not
  black-filled); speed ramps, transitions and titles are not in export; ProRes and
  extra formats are not built. Grade/LUT/desqueeze/crop are viewer-wide, not saved
  per clip in `.pfilm`.

---

## Known gaps (current)

- Real Lumix media exists only as open-gate HEVC `.MP4` + Kioo H.264 proxies; no
  Lumix `.MOV` original is on the phone yet.
- Timeline is Slices 3.1–3.2: video track only; play, scrub, frame step, split,
  trim in/out, ripple delete, rename, undo/redo. Drag move, trim handles, reorder,
  copy/paste, autosave and `.pfilm` save/open UI are next. Mixed frame sizes use
  the first clip's natural size.
- Crop is a centred aspect crop (presets), not freehand crop edges.
- Export skips gaps, has no ProRes/extra formats, and covers the video track + raw
  source audio (no mixer, speed ramps, transitions or titles).
- Desqueeze UI currently exposes Full Frame coverage, Stretch Width, no extra
  vignette crop or delivery-aspect crop; core supports them.
- Grade, desqueeze and crop are viewer state; not stored per clip in `.pfilm`.
- Living User Manual is v0.6 and marks unbuilt features **Planned**.
- Kioo sender side (`kioo_session_v1.json` export + Bonjour push) is not implemented in
  `kioo-lumix-monitor` yet; Slice 7.3 receiver will be tested with a local client first.

## Benchmarks (filled as slices land)

| Date | Slice | Metric | Result |
|---|---|---|---|
| 2026-12-24 | 1.2 | Swift bridge operation round trip | ≈ 2 ms |
| 2026-12-24 | 2.1 | Real Lumix 4K10 playback (P1011097.MP4) | 120/120 frames, 0 dropped, 8.4% CPU, 5.04 ms avg, 49.9 MB RAM |
| 2026-12-24 | 2.1 | H.264 4:2:2 10-bit playback (S5II_4K_10bit_422.MOV) | 95/95 frames, 0 dropped, 8.6% CPU, 5.10 ms avg, 49.5 MB RAM |
| 2026-12-24 | 2.2 | 33³ V-Log LUT + grade parity GPU vs core CPU | max error 0.0031 (8-bit step 0.0039) |
| 2026-12-24 | 2.2 | 4K10 playback with 33³ LUT + grade (target < 8 ms) | 3.61 ms avg, max 12.73 ms, 0 dropped, 10.2% CPU, 57.1 MB RAM |
| 2026-12-24 | 2.3 | Anamorphic 1.6× desqueeze grid geometry | stored 100×160 → rendered 160×160 px, ratio 1.000, 43 frames, 0 dropped |
| 2026-12-24 | 2.3 | Anamorphic fixture playback with desqueeze 1.6× | 48/48 frames, 0 dropped, 7.1% CPU, 2.17 ms avg, 35.8 MB RAM |
| 2026-12-24 | 3.1 | 12-clip timeline playback (P1011097.MP4, 4.80 s) | 118/118 frames, x420 10-bit, 0 dropped, 7.4% CPU, 48.6 MB RAM |
| 2026-12-24 | 3.1 | Scrub latency (12 clips, 12 seeks) | avg 19.0 ms, p95 / max 42.3 ms; test: avg 11.7 ms, 0 dropped, split+undo pass |
| 2026-12-24 | 3.2 | Crop 4:3 → 1:1 geometry + rename/trim/ripple delete | keep x=0.125 w=0.75 aspect 1.0; all edits undoable |
| 2026-12-24 | 5.1 | Export 4K10 4.80 s with 33³ LUT + grade, HEVC 10-bit MOV (gate > 1.5×) | 12.7 MB, 120 frames, AAC stereo, 2.86 s = **1.68× realtime** (Main 10 yuv420p10le) |
| 2026-12-24 | 5.1 | Export 4K10 4.80 s with 33³ LUT + grade, H.264 MP4 | 22.0 MB, 120 frames, AAC stereo, 2.80 s = **1.71× realtime** (High yuv420p) |
| 2026-12-24 | 5.1 | Baked desqueeze 1.6× + 1:1 crop export check | H.264 1280×1280, grid 159×160 px; HEVC Main 10 (10 bits/component) |
| — | 5.1 | 4K export speed (× realtime) | pending |
| — | 7.4 | E2E Kioo → Nuru shoot workflow | pending |
