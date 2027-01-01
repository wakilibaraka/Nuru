# Nuru — Master Roadmap (`PLAN.md`)

**Nuru** (`baraka.nuru.id`) is a native macOS (**Apple Silicon**, SwiftUI + Metal + VideoToolbox + Rust `core-rs`) video & photo companion editor for the **Panasonic Lumix S5II / S5IIX**, paired with **Kioo** (`wakilibaraka/kioo-lumix-monitor`).

- **License & Clean-Room Boundary:** Nuru is `GPL-3.0-or-later` (fork of `The-Cate-Tech/phosphor-film`, commit `d110846`, copyright Dennis Walter Godowsky). Kioo is clean-room (**zero GPL-3.0 code**). Interop is **data-only** (`docs/design/design-tokens.json`, `kioo_session_v1.json`, `.cube` LUTs, `.kioo_photo.json` recipes).
- **Historical Archive:** Phases `0–6` architecture, dependency audit, and detailed porting notes live in [`PORTING_PLAN.md`](./PORTING_PLAN.md). This file is the **ordered master roadmap from Phase 7 onward**.
- **Shared Design & Parity Spec:** [`docs/design/DESIGN_SYSTEM.md`](./docs/design/DESIGN_SYSTEM.md) · [`docs/design/design-tokens.json`](./docs/design/design-tokens.json) — synced with Kioo Studio v2 token handoff `v2.5.0` on 2026-12-31 (`surface_textures`, `availability_states`, `essential_naming_map`, right-handed default, Director scenario plans; Nuru theme keys unchanged).
- **Real Test Media Corpus:** `/Users/baraka/Pictures/Lumix S5II/2026-12-19` (`249` S5II `6000×4000` JPGs + `27` `3840×2560` 10-bit HEVC Open-Gate `.MP4`/`.MOV` clips across 9 time sessions, Individuals/Groups/Scenes, 14 Outtakes, and 4 `Instagram_Ready` carousels).

## Operating Rules
1. **Run all builds, tests, and benchmarks directly** (`cargo test`, `swift test`, live app checks) and log measured numbers in `STATUS_LOG.md`.
2. **Minimal, cohesive slices (`/ponytail`):** Reuse `core-rs`, `MetalFrameRenderer`, `LutLibrary`, `AudioEngineMixer`, and `stills.rs` first; zero speculative abstractions or duplicate GPU pipelines.
3. **Commit & push each verified slice immediately** with Conventional Commits (explicit file paths only) and keep `STATUS_LOG.md` updated.
4. **Living Manual Rule:** Every user-facing slice updates the affected chapter in `docs/manual/` and rebuilds `Nuru-User-Manual-v2.{html,pdf}` (Kioo-matched 8-chapter `v2.0`; recapture shots with `capture_screenshots.py` when UI changes).
5. **Phase Gates:** Every phase closes with a live hardware/real-media verification pass (screenshots + CPU/RAM/FPS/export benchmarks) before starting the next phase.

---

> **Priority Execution Order (Locked 2026-12-29):** **`12.4` (Studio Audio + Offline Podcast/Voiceover Studio) → `13.1` (Director Mode & VO-Marker Auto-Assembly) → `13.2` (Full Kioo Gallery/Proxy Bulk Ingest & Look Parity) → `13.3` (All Lumix S5II Languages `l10n`) → `13.4` (Top-Right Toolbar & UX Polish) → resume queued `12.3b`, `12.5`, `12.6`, `12.7`.** Paired companion roadmap: [`../lumix_monitor/PLAN.md`](../lumix_monitor/PLAN.md) (Kioo Phase `11.1–11.6`).

## Slice Status Checklist

| Phase | Slice | Feature | Status | Commit / Evidence |
| --- | --- | --- | --- | --- |
| **0** | 0.1 | Upstream clone, dependency audit, reuse check & branding blueprint | `[x]` | `39f8cf7` |
| **1** | 1.1 | Pure Rust core extracted into `core-rs` (102 tests) | `[x]` | `5dd00ba` |
| **1** | 1.2 | `EditHistory` undo/redo, UniFFI bridge (`NuruCore`), macOS build script (109 Rust + 2 Swift tests) | `[x]` | `bdd74ac` |
| **2** | 2.1 | Zero-copy VideoToolbox → Metal 10-bit player + app shell (`5.04 ms` avg, 0 dropped, `49.9 MB`) | `[x]` | `ea25d71` |
| **2** | 2.2 | Real-time 3D `.cube` LUT + colour grade (GPU parity `0.0031`, `3.61 ms` avg, 0 dropped) | `[x]` | `626fdb8` |
| **2** | 2.3 | Anamorphic desqueeze vertex/viewport (`160×160` ratio `1.000`, `2.17 ms` avg, 0 dropped) | `[x]` | `eeb885a` |
| **3** | 3.1 | Native multi-clip timeline, scrub (`19.0 ms` avg), split, undo/redo (`7.4%` CPU) | `[x]` | `668c0be` |
| **3** | 3.2 | Quick edits: rename, trim In/Out, ripple delete, crop presets, frame step | `[x]` | Logged in `PORTING_PLAN.md` §8 |
| **3** | 3.3 | Audio playback, autosave/recovery, `.pfilm` New/Open/Save, trim handles, drag move, copy/paste | `[x]` | Logged in `PORTING_PLAN.md` §9 |
| **3** | 3.4 | LUT Library (`133` LUTs in `12` categories, Panasonic official V-Log + free packs) | `[x]` | Logged in `PORTING_PLAN.md` §9 |
| **3** | 3.5 | Aspect/social info, guides, end-of-play rewind, preview quality (Full/1/2/1/4) | `[x]` | `7afc3a2` |
| **4** | 4.1–4.2 | Multi-track audio mixer, titles/PiP/FX, aspect presets, workspace follow-ups | `[x]` | `526a6b9` / `554a746` / `996d4ec` |
| **5** | 5.1 | Hardware VideoToolbox export (`1.68×` HEVC 10-bit MOV, `1.71–1.73×` H.264 MP4, baked LUT/audio) | `[x]` | `203269b` / `4acade2` / `3491e70` |
| **6** | 6.1–6.3 | Local AI: `whisper.cpp` captions, `llama.cpp` GGUF assistant, `0600` Unix command bus + CLI (120 Rust + 39 Swift tests) | `[x]` | `423857c` |
| **7** | 7.0 | **Performance Foundation**: Split `PlayerScreen.swift` (`3,208` lines) into focused stores, off-`MainActor` `15 Hz` scope/wipe worker, true `<2%`-CPU idle pause | `[x]` | Slice 7.0 — `FrameAnalysisWorker` (`15 Hz` utility queue + paused dedupe), `.task(id: engine.isPlaying)` zero idle wakeups, `PlayerScreen.swift` (`3,208 → 1,949` lines) split into `PlayerGradeBar`/`PlayerTimelineView`/`PlayerSheets` |
| **7** | 7.1 | **Kioo Session Parser (`core-rs`)**: `kioo_session_v1.json` (incl. Photo Cull & Look Recipes) + legacy `KIOO_takes_*.json`, UniFFI bindings | `[x]` | Slice 7.1 — `core-rs/src/kioo_import.rs`, `ffi.rs` (`parse_kioo_session`, undoable `import_kioo_rough_cut`), `kioo.rs` (3/3), `NuruCore` XCFramework rebuilt, `testKiooSessionImportAndUndo` |
| **7** | 7.2 | **1-Click Kioo Ingest, Circle Rough Cut & Proxy Relink** (`KIOO_*.{mkv,mp4}` → S5II originals, zero drift) | `[x]` | Slice 7.2 — `KiooHandoff.swift`, `KiooSheet.swift`, `openURLs` session detection, `KiooHandoffTests` (2/2) |
| **7** | 7.3 | **Metal Reference Wipe (`Split L/R`, `Diff`) & Bonjour `_nuru._tcp` LAN Push/Pull** (`GET /kioo/luts`, `GET /kioo/reference`) | `[x]` | Slice 7.3 — `MetalFrameRenderer` GPU wipe (`splitLR`/`splitTB`/`diff`), `renderCurrentPNG`, `KiooLanServer`, `KiooLanAndWipeTests` |
| **7** | **Gate** | **Phase 7 Gate — Kioo ↔ Nuru Handoff & Idle Perf Sign-Off** (live S22+ Kioo `6.11` LAN round-trip + `7.0` CPU/RAM pass) | `[x]` | Passed 2026-12-25: `0.0%` idle CPU, `~131 MB` RSS, live Bonjour `_nuru._tcp` + `POST /kioo/session` + `133` LUTs (`mono-soft.cube`) + `3.88 MB` PNG ref over S22+ hotspot, `ZERO_KIOO_CRASHES` |
| **8** | 8.1 | **Shared Contact-Sheet Theme Engine** *(paired with Kioo `7.1`)*: `Darkroom Film` default + `Warm Paper Light` toggle (`design-tokens.json`), `Archivo` `tnum`, *Pencil Points Rule*, NLE naming | `[x]` | Slice 8.1 — `NuruTheme.swift`, `ThemeComponents.swift`, exact `design-tokens.json` v1.0.0 parity, `testThemeTokensMatchCanonicalDesignTokensJSON` |
| **8** | 8.2 | **Clipchamp-Inspired Modular Shell** *(paired with Kioo `7.2`)*: dual vertical icon rails, collapsible/resizable Sidebar 1 & Sidebar 2, floating Framing/Open-Gate icon, `|< -5s ▶ +5s >|` transport, `Details` bar | `[x]` | Slice 8.2 — `ModularShellViews.swift`, `SidebarResizeHandle`, persisted widths/collapsed state, zero backdrop blur over video |
| **8** | 8.3 | **Use-Case Workspaces, 3 Experience Modes & Export Dropdown**: `YouTube 16:9` / `Social 9:16·4:5` / `Open Gate 3:2` / `Photo Studio`, `Essential`/`Creator`/`Cinema Pro`, clean Export dropdown | `[x]` | Slice 8.3 — `WorkspaceConfig.swift`, 1-click workspace switcher, 3 Kioo-matched modes, `Export ▾` popover (`480p`/`720p`/`1080p`/`4K UHD`/`GIF`/`10-bit Master`) |
| **8** | 8.4 | **5 Selectable Keyboard Shortcut Presets**: `DaVinci Resolve` (default), `Final Cut Pro`, `Premiere Pro`, `CapCut`, `Custom` + searchable `?` cheat sheet | `[x]` | Slice 8.4 — `KeymapManager.swift`, `KeymapSheet.swift`, local `NSEvent` dispatcher, persisted custom overrides, `testKeymapPresetsResolutionAndCustomOverrides` |
| **8** | **Gate** | **Phase 8 Gate — Paired Visual Sign-Off** (side-by-side macOS Nuru + S22+ Kioo screenshots in `Darkroom Film` & `Warm Paper Light`) | `[x]` | Passed 2026-12-25: `0.1%` idle CPU, `160.8 MB` RSS, verified both `Darkroom Film` & `Warm Paper Light` live screenshots + all workspace/mode/keymap transitions |
| **8** | 8.5 | **Universal macOS Command Shortcuts & Multi-Clip Selection**: First-responder-safe `Edit`/`Clip`/`View` menus (`⌘C`/`⌘X`/`⌘V`/`⌘Z`/`⇧⌘Z`/`⌘A`/`⌘D`/`⌘I`/`⌘O`/`⌘S`/`⌘E`/`⌘=`/`⌘-`/`⌘0`, `⌥⌘C`/`⌥⌘V` Copy/Paste Grade, `⇧⌘L` Detach Audio), multi-select (`⌘`-click, `⇧`-click, `⌘A`) across all tracks | `[x]` | Slices 8.5–8.6 — `NuruTextResponderRouter`, `EditCommandReceivers`, `KeymapManager` (zero collisions across all 5 presets), `TimelineStackingAndShortcutsTests` |
| **8** | 8.6 | **Editroom-Inspired Multi-Track Video & Audio Stacking Timeline**: `V2`/`V1` + `A1`/`A2` + `+ Video`/`+ Audio` dynamic stacking, Eye/Lock/`M`/`S`/dB track headers, drag-between-tracks with snapping, filmstrip tiles, `Graded` badge, dense waveforms, draggable on-clip fade handles, transition hatches, bottom zoom-scroll range bar, stacked `V2`-over-`V1` playback & export | `[x]` | Slices 8.5–8.6 — `core-rs` `MAX_OVERLAYS=5`/`MAX_AUDIO_TRACKS=8` + `127/127` Rust tests, `AVMutableVideoComposition` + occlusion culling, `60/60` Swift tests |
| **9** | 9.0 | **Editroom Speed & Scrubbing Engine Pack**: `PlaybackGate` + bounded `BlockingWork` I/O queue, opaque occlusion culling, paged JPEG `ScrubCache`, hover Timeline Skimming + Audio Scrubbing, `keepAllTracks` live track toggle without player rebuild, `120,000`-tick NTSC grid alignment, `StallGuard` | `[x]` | Slice 9.0 — `PlaybackGate`, `CompositionPlan` keepAllTracks, `ScrubCache`, `AudioEngineMixer.scrubPreview`, `FrameGrid`, `StallGuard`, `SpeedPackTests` 5/5 |
| **9** | 9.1 | **Power-User Media Pool Grouping**: auto-group by Time Session, Media Type, Kioo Rating (`Circle`/`Keep`/`NG`/`Outtake`), Lens/Aspect, 8 Color Tags, Smart Bins, batch rename, zero-copy APFS clone export | `[x]` | Slice 9.1 — `MediaPoolOrganizer` + `MediaTagStore` + sidebar/detached organizer UI + `MediaPoolTests` 5/5; live scan 551 real S5II items / 23 groups |
| **9** | 9.2 | **Timeline Compound Groups & Multi-Item Editing**: `Group 1 [▶1 · 🖼1 · ↻1]` card in `core-rs` + UI, 8-color clip borders, smooth drag/drop, multi-select move/grade/delete, hover **Gap Removal** trash icon | `[x]` | Slice 9.2 — `ClipGroup` + FFI + undo/redo (`groups` 3/3), chips/borders, Sticky Edges, hover gap trash, Freeze Frame, Reverse Clip, Speed Ramps, live VU meters, Auto-Duck, clip EQ + Voice Isolation, −14 LUFS export; `Phase9CompletionTests` 5/5 + `audio_fx` 2/2 |
| **9** | 9.3 | **Basic Audio & Voiceover Recorder**: `AVAudioEngine` 48 kHz WAV straight onto `Narration` track at playhead or Media Pool Voice Note, live Peak/RMS VU, clip guard, `3-2-1` countdown, headphone guard | `[x]` | Slice 9.3 — `VoiceRecorder` + Audio sidebar + `VoiceAndDisplayTests` 4/4; live take recorded 17.8 s WAV with peak 0.387 / RMS 0.119 and landed on Narration |
| **9** | 9.4 | **Multi-Display Support**: full-screen 10-bit Metal **Clean Feed Output** on Display 2 (optional LUT/guides) + detachable **Scopes / Media Pool** utility window + unplug recovery | `[x]` | Slice 9.4 — `CleanFeedController` live on LG HDR 4K (2304×1296 borderless), detachable Scopes + Media Pool windows live, `DisplayPolicy` unplug fallback + `VoiceAndDisplayTests` |
| **9** | **Gate** | **Phase 9 Gate — Real S5II Shoot Sorting & Multi-Display Pass** (`/Users/baraka/Pictures/Lumix S5II/2026-12-19` video+photo sorting, VO take, Display 2 clean feed) | `[x]` | Live pass: 551 real S5II items / 23 sessions sorted, real VO take saved on Narration, Clean Feed on Display 2 + detached Scopes/Media Pool windows; cargo 132/132, Swift 83/83, manual rebuilt |
| **10** | 10.1 | **Lightweight Photo Studio (Field-to-Delivery)**: reuses `MetalFrameRenderer`/`LutLibrary`/`grade.rs`/`stills.rs` — fast Cull (`P`/`K`/`X`, Compare, `.RW2` preview), Edit (LUT/Grade/Crop/Rotate/Straighten/Wipe/Batch Copy-Paste), Carousel/EXIF-Frame/APFS Export, Kioo `kioo_session_v1` sync | `[x]` | Photo Studio sheet + `PhotoStudioTests`; 484 → 249 photo gate |
| **10** | 10.2 | **Kioo Pro Monitoring & Photo Parity Pack**: Histogram, EL Zone (`-6..+6`), Dual Zebras, Clipping Map, Pre/Post-LUT scopes, Vectorscope Skin-Tone I-Line, EXIF Health Audit + Gray-World Auto-WB, `#LUMIXPHOTOSTYLE NAT` `.cube` export, Linear-Light Double Exposure, Camera/Rig Card | `[x]` | Scopes + audit + sync; 35,942-line cube, 9 slow-shutter flags |
| **10** | **Gate** | **Phase 10 Gate — 249-Photo Real S5II Workflow Pass** (`/Users/baraka/Pictures/Lumix S5II/2026-12-19/Photos`: cull, batch grade, carousels, EXIF audit, zero UI jank) | `[x]` | 249/249 scan, 16 carousels, 4 clones; 133 Rust + 94 Swift tests |
| **11** | 11.1 | **Kioo-Matched Living User Manual (`v2.0`) & Screenshot Automation**: 8-chapter structure matching Kioo, `capture_screenshots.py` on real S5II media (`Darkroom Film` + `Warm Paper Light`), Contact-Sheet A4 PDF build, synced `Help → Nuru Quick Guide` | `[x]` | Slice 11.1 — 8 chapters, 7 real-media screenshots, 49-page Contact-Sheet A4 PDF v2.0, synced Quick Guide |
| **11** | 11.2 | **Final Mixed Photo+Video Stress & Efficiency Soak**: 15-min soak on `2026-12-19` verifying idle CPU `<2%`, playback CPU `<10%`, RAM `<300 MB`, 0 dropped frames, `>1.5×` 4K export, and rebuilt A4 PDF | `[x]` | 901 s Essential soak on 4K S5II HEVC: idle 0.0%, playback 4.95–6.90% (median 5.94%, mean 5.55%), peak RSS 214.6 MB, 0 dropped frames (21,799 rendered). 4K export 2.23× realtime (3,912 frames in 70.28 s). Manual rebuilt at `a08879d`. |
| **11** | **Gate** | **Phase 11 Final Release Gate** | `[x]` | Closed 2026-12-27: idle 0.0% (<2%), playback 4.95–6.90% (<10%), RAM 214.6 MB (<300 MB), 0 dropped, 4K export 2.23× (>1.5×), Rust 138 + Swift 105 pass (135 + 104 at the gate, re-verified after handoff fixes), rebuilt A4 PDF. A prior frontmost run measured 4.94–6.93% in 14 of 15 samples and one 10.85% sample during external system compile; paused autosave spikes are separate. See STATUS_LOG.md. |
| **12** | 12.1 | **Pure Rust Layer Graph & Keyframes (`core-rs`)**: `120,000`-tick `KeyframeTrack` + cubic-bezier easing, `FrameRenderPlan` with strict occlusion culling, 24 `BlendMode`s, `ShapeMask`, `ChromaKey`, `PanZoom`, `Slip`, extended `GradeParams`, `ClipKind::{Sticker, Handwriting, EffectLayer}`, dynamic overlay/audio lanes, undo transaction coalescing, `Bookmark`s, Multi-Aspect presets, `.pfilm` `schema_minor` v1 compat | `[x]` | Slice 12.1 — `keyframes.rs`, `render_plan.rs`, `core-rs` 122/122 pass, `evaluate_frame` 1.35 µs release (10.25 µs debug), XCFramework rebuilt, Swift 119/119 pass |
| **12** | 12.2 | **Hybrid Zero-Copy Metal Multi-Layer Compositor (`NuruPlayer`)**: shared shader library, `NuruMetalVideoCompositor` (`AVVideoCompositing`), 24 blend modes (gamma-encoded Rec.709/sRGB `rgba16Float`), YCbCr tunable Chroma Key + spill suppress, Shape/AI masks, per-layer LUT/grade, GPU transitions, direct Metal Capture Frame & chunk-cached reverse playback | `[x]` | Slice 12.2 — `MetalCompositorShaders.swift`, `NuruMetalVideoCompositor.swift`, `ReversePlaybackCache.swift`, `MetalCompositorTests` 10/10, Rust 122/122, Swift 129/129 |
| **12** | 12.3a | **Native Nuru UI Integration (Creator/Cinema Pro)**: `ViewerLayerStageOverlay` (drag/scale/rotate + snap guides), inline timeline diamond keyframes, `KeyframeEditorView` (playhead diamond + Bezier curve popover), Slip `[Y]`, Bookmarks/Beat Pins, Extract Audio, Capture/Freeze Frame, Reverse Clip, Multi-Aspect presets, Replace/Duplicate Media, numeric readouts, Finder drag-and-drop, ms/frame timecode toggle, expandable timeline height; Essential untouched | `[x]` | Complete (`6c3f88b` + follow-up: inline timeline diamonds, expandable timeline height toggle; Finder drop & slider numeric readouts verified existing) |
| **12** | 12.3b | **Offline Local Asset Library & Creative Overlays**: offline royalty-free LUTs/transitions/fonts/stickers/SFX/motion presets + user pack drop-in, Handwriting draw-in/erase-out texture cache, Stickers, Kinetic Captions (add word-level timestamps to `whisper-cli` before kinetic rendering; `faster-whisper` already emits word times) | `[x]` | Slice 12.3b — `LocalAssetLibrary.swift`, `OverlayCompositor.swift`, `LocalAI.swift` (`whisper-cli -ojf` sub-word merge + fallback), `Phase12UI`/`LocalAIViews`/`ModularShellViews`, `CreativeOverlaysTests` (`4/4`), Rust `130/130`, Swift `154/155` |
| **12** | 12.4 | **Studio Audio + Offline Podcast/Voiceover Studio** *(NEXT PRIORITY — runs ahead of `12.3b`/`12.5`/`12.6`; paired with Kioo `11.3`)*: per-buffer ramped Audio Envelopes, separated Voice Changer vs speed-ramp `TimePitch`, Reverb, 3D Spatial Sound, `AUSoundIsolation` PDC check, CoreML Vocal Separator, **plus Stage 1 offline DeepFilterNet (de-noise/de-reverb cached WAV) + Stage 2 live `AVAudioEngine` Voice Studio DSP Rack & presets** | `[x]` | Slice 12.4 — `speech_cleanup.rs`, `VoiceStudioProcessor.swift`, `AudioEngineMixer` envelope ramps/separated `TimePitch`/Reverb/3D Spatial/vocal separation, `VoiceStudioView.swift`, `audio_fx` (5/5) + `VoiceStudioTests` (5/5), Rust 126/126, Swift 137/138 (1 skip, 0 fail), idle `0.0–1.8%` CPU / `188–203 MB` RSS |
| **12** | 12.5 | **2-Pass Vision Stabilization & Hybrid Super Resolution**: `~640×360` Vision analysis, auto-zoom border clamp, App Support cache keyed by source hash/size/mtime/version; `MetalFX Fast Spatial 2×` default + optional CoreML `.mlpackage` | `[x]` | Slice 12.5 — `VisionStabilizer2Pass.swift`, `SuperResolutionUpscaler.swift`, `VideoStabilizer`/`RenderParameters`/`MetalFrameRenderer`/`NuruMetalVideoCompositor`/`VideoPlaybackEngine`/`VideoExporter`, `Phase12UI`/`ModularShellViews`/`PlayerScreen`, `VisionStabAndUpscaleTests` (`3/3`), Rust `130/130`, Swift `157 passed, 1 skipped`, smoke `0.2–1.7%` idle CPU / `194.7 MB` RSS |
| **12** | 12.6 | **On-Device Vision Magic Remover & Magic Mask**: macOS 14+ full-range luma MP4 cache bound plane-0 `.r8Unorm`, 2–3 frame temporal smoothing, `VNTrackObjectRequest` → `VNGenerateForegroundInstanceMaskRequest`, local `.mlpackage` import slot (unverified URLs left empty) | `[x]` | Slice 12.6 — `VisionMaskEngine.swift`, `RenderParameters`/`MetalCompositorShaders`/`MetalFrameRenderer`/`NuruMetalVideoCompositor`/`VideoPlaybackEngine`/`VideoExporter`, `Phase12UI`/`ModularShellViews`/`PlayerScreen`, `VisionMaskTests` (`4/4`), Rust `130/130`, Swift `161 passed, 1 skipped`, smoke `0.0%` idle CPU / `195.1 MB` RSS |
| **12** | 12.7 | **Stability Stress Suite, Living Manual `v2.2` & Phase 12 Gate**: real 4K 10-bit S5II (4:2:2 vs 4:2:0 decode check + V2+ auto-proxy fallback), pixel-parity + 100-frame leak soak tests, rebuilt A4 PDF, packaged smoke check | `[x]` | Complete (`4ebefe9`, 2026-12-29): `V2AutoProxyManager`, `Phase12StabilityTests` (`4/4`), `nuru-bench --livecheck-phase12` ALL PASS (`0.00392` parity, `pool=2→0` soak, `2.11×` 4K export, `0.0%` idle / `6.00%` Essential playback CPU, `174.3 MB` max RSS), Manual `v2.2` rebuilt |
| **13** | 13.1 | **Director Mode (`scene_plan_v1`) Auto-Assembly, VO-Marker Narration & Universal NLE Export** *(Priority 2 — right after `12.4`; paired with Kioo `11.2`)* | `[x]` | Slice 13.1 — `kioo_import.rs` (`scene_plan_v1` + polymorphic `scene_id`, `build_director_cut`, `[VO_LATER]` bookmarks), `DirectorExport.swift` (FCPXML 1.10 + CapCut APFS clones + `.srt`), `VoiceRecorder` VO-marker nav + 1-click Voice Studio enhance, Rust `128/128`, Swift `140/141` (`1` pre-existing skip), `verify-handoff.sh` OK, live 4K smoke (`0.0%` idle CPU, `177.9 MB` RSS) |
| **13** | 13.2 | **Full Kioo Gallery & Proxy Bulk Ingest, Zero-Watermark Guard & Pinned Film Looks** *(paired with Kioo `11.4`–`11.5`)* | `[x]` | Slice 13.2 — `kioo_import.rs` (`KiooGalleryItem` + `KiooLocation`), `KiooHandoff.swift` (`KiooGalleryIngester` + `KiooProxyRelinker.relinkGallery`), `KiooLanServer.swift`, `MediaPoolOrganizer` / `PhotoStudio` zero-watermark guard, `LutLibrary` pinned looks (`nuru.pinnedLutsSeeded`), Rust `129/129`, Swift `143/144` (`1` pre-existing skip), `verify-handoff.sh` OK, live 4K smoke (`0.0%` idle CPU, `178.2 MB` RSS) |
| **13** | 13.3 | **All Lumix S5II Languages Localization (`l10n` `.xcstrings` incl. RTL)** *(paired with Kioo `11.5`)* | `[x]` | Slice 13.3 — `Localizable.xcstrings` (96 keys × 26 Lumix S5II locales via `Bundle.module`), `NuruLocalization.swift` (`NuruL10n`, `NuruLanguageSettings`, `ar` RTL layout direction), in-app `Language` switcher (`View` menu, right-rail Preferences & Tools, `language.set` bus), `package-app.sh` `.bundle` packaging, `LocalizationTests` (`4/4`), Rust `129/129`, Swift `147/148` (`1` pre-existing skip), live 4K `ar` RTL smoke (`0.0%` idle CPU, `166.3 MB` RSS) |
| **13** | 13.4 | **Top-Right Toolbar & Gallery UX Polish** *(Priority 6 — Last; paired with Kioo `11.6`)* | `[x]` | Slice 13.4 — top-right **Video / Photo** + **Film / Paper** cluster (`ModularShellViews`, `WorkspaceConfig`, `PlayerScreen`), Photo Studio & Media Pool gallery `2..6` density slider + `MagnificationGesture` pinch-to-zoom, non-destructive `PhotoABCompareState` A/B toggle & hold, `ShellToolbarTests` (`3/3`), Rust `129/129`, Swift `150/151` (`1` pre-existing skip), live 4K smoke (`0.0%` idle CPU, `220.9 MB` RSS) |
| **Post-13** | **D1** | **Unified Video / Photo shell, reclaimed timeline space & 6-theme Kioo v2 polish**: merge titlebar + top bar (project left · Video/Photo centre · theme + single Export right), retire 3-mode UI with legacy decode preserved, aspect switch into viewer badge, compact icon-first timeline with collapsed empty tracks + always-rendered thumbnails, tokenized toggles/pills across all 6 surfaces, 22 px clickable status strip | `[x]` | Slice D1 — `swift build` OK, `swift test` **183 passed / 1 skipped**, `verify-handoff.sh`, `graphify update .`; legacy mode test `testLegacyExperienceModesDecodeIntoUnifiedShell` |
| **Post-13** | **D2** | **Kioo-style tactile scrubbers, collapsible drawers & Photo/Video parity**: reusable `NuruScrubber` (recessed tick track, 0.0 detent, accent fill from zero, tabular readout, double-click reset, Option-drag fine), applied to Video Color/FX/EQ/volume/guides/desqueeze and Photo adjustments; animated left/right drawers with `⌥⌘[` / `⌥⌘]`, smart aspect-based widths, collapsible Photo inspector and Rounded/Boxy corner tokens in Photo mode | `[x]` | Slice D2 — `swift build` OK, `swift test` **184 passed / 1 skipped**, `verify-handoff.sh`, `graphify update .`; `DrawerLayoutMetrics` tested by `testDrawerAutoSizingMaximizesVerticalAndWideStages` |
| **13** | **Gate** | **Phase 13 Creator OS End-to-End Live Gate** *(Kioo `11` ↔ Nuru `12.4`/`13`, Director Mode → VO → Voice Studio → NLE/4K export, `<2%` idle / `<10%` playback CPU, Manual `v2.2`)* | `[x]` | Closed 2026-12-29: Rust `129/129`, Swift `150/151` (`1` pre-existing skip), `verify-handoff.sh` OK (`Kioo 18/18` + Nuru); `Nuru.app` real S5II 4K livecheck: idle `0.0%` CPU, Essential playback `6.5%` median / `7.15%` mean (`0` dropped), peak RSS `180.2 MB` (`< 300 MB`), 4K H.264 export `2.21×` realtime (`266.2 MB`, `1,488` frames), Video/Photo + Film/Paper toggles, `235`-photo scan, `POST /kioo/session` `11.2`/`11.3`/`11.4` ingest (`received_count=1`), `ar` RTL (`is_rtl=true`), `0` crashes; 7 manual screenshots recaptured & `Nuru-User-Manual-v2.{html,pdf}` (53 pp.) rebuilt |
| **N** | N1 | **Studio v2.5.0 Theme Surfaces & Machined Chrome**: consume `surface_textures` (3 Dark + 3 Light), `Rounded`/`Boxy` corner tokens, and matte `#0A0B0D` media stage in Nuru's macOS theme layer | `[x]` | Slice N1 — `NuruTheme.swift`, `WorkspaceConfig.swift`, `ThemeComponents.swift`, `Phase8WorkspaceTests`, `HANDOFF CONTRACT OK` |
| **N** | N5 | **Dual-Aspect Export & Frame Guides with Adjustable Strength**: export 16:9 and 9:16 together, draggable 9:16 reframe, guide intensity slider, quick-export entry | `[x]` | Slice N5 — `DualAspectExport.swift`, `VideoExporter.swift`, `PlayerScreen.swift`, `PlayerSheets.swift`, `ModularShellViews.swift`, `PlayerGradeBar.swift`, `DualAspectExportTests`; checks: `swift build` + `swift test` |
| **N** | N4 | **Close-Out: Crash Log UI, Accessibility Audit, Embedded Photo Studio Docs & Manual Rebuild**: add crash log export/clear in Diagnostics, label icon-only controls, document Photo Studio shell + Film Effects + Photo-mode shortcuts, rebuild manual | `[x]` | Slice N4 — `WorkspaceViews.swift`, `ModularShellViews.swift`, `PhotoStudioView.swift`, `NuruOnboardingView.swift`, `DESIGN_SYSTEM.md`, manual chapters 05/07, rebuilt manual; `swift build` + `swift test` |
| **N** | N3 | **Photo Studio Kioo FilmEditEffects Rendering Parity & MediaEditMeta Round-Trip**: render grain/fade/halation/glow/relight/blur/mask and double-exposure blend modes; write recipe fields back to `kiooMediaEditJSON`; embed Photo Studio in the shared window shell; keep global shortcuts active in Photo mode | `[x]` | Slice N3 — `KiooFilmEffectsRenderer.swift`, `KiooMediaEdit.swift`, `PhotoStudio.swift`, `PhotoStudioView.swift`, `ModularShellViews.swift`, `PlayerScreen.swift`, `KeymapManager.swift`, `KiooMediaEditHandoffTests`, `ShellToolbarTests`, `TimelineStackingAndShortcutsTests` |
| **N** | N2 | **Bridge Kioo `MediaEditMeta` & `NuruTakeRecord` into LAN / Session Ingest**: parse rich recipes (`look_id`, strength, `LabEditParams`, `FilmEditEffects`) and take cues/ratings, map into Photo Studio non-destructively, surface in `KiooSheet`, and emit FCPXML/SRT markers | `[x]` | Slice N2 — `kioo_import.rs`, `ffi/media.rs`, `NuruCore` bindings rebuilt, `KiooMediaEdit.swift`, `KiooHandoff.swift`, `KiooSheet.swift`, `DirectorExport.swift`, `KiooMediaEditHandoffTests`, `HANDOFF CONTRACT OK` |

---

## Phase 7 — Kioo Shoot-to-Edit Handoff & Performance Foundation

**Goal:** Eliminate the `PlayerScreen.swift` render bottleneck first, then connect Kioo (`6.11`) and Nuru cleanly through the data-only `kioo_session_v1.json` + Bonjour `_nuru._tcp` contract.

- **7.0 — Performance Foundation**:
  - Target: `macos-app/Sources/NuruApp/PlayerScreen.swift` (`3,208` lines), new stores (`TimelineStore`, `ViewerStore`, `InspectorStore`, `MediaPoolStore`), `macos-app/Sources/NuruPlayer/WorkspaceSupport.swift`.
  - Extract ~55 `@State` fields so 100 ms playhead ticks redraw only the playhead/timecode leaf view.
  - Move `FrameAnalysis.analyze` and `WipeOverlay` `CGImage` generation off `MainActor` onto a single `.utility` `DispatchQueue`, capped at `15 Hz` playing / `0 Hz` paused or hidden.
  - Keep `MTKView` strictly paused while idle (`< 2%` CPU, `0%` GPU).
- **7.1 — Kioo Session Parser (`core-rs`)**:
  - Target: `core-rs/src/kioo_import.rs`, `core-rs/src/lib.rs`, `core-rs/src/ffi.rs`, `core-rs/tests/kioo.rs`.
  - Accept both `kioo_session_v1.json` (snake_case, incl. Photo Cull & Look Recipes) and current `KIOO_takes_*.json` (camelCase). Map takes, `CIRCLE`/`KEEP`/`NG` ratings, `6.8` anamorphic geometry, `.cube` LUTs + opacity + `NAT`/`V-LOG` tags, `bcam_file`, backup audio + Clap-Sync offset/confidence, markers, shot list, rig metadata, and reference stills.
- **7.2 — 1-Click Kioo Ingest, Circle Rough Cut & Proxy Relink**:
  - Target: `macos-app/Sources/Nuru/Kioo/{KiooIngest,KiooMediaBinModel,KiooRoughCut,KiooRelink}.swift`.
  - 1-click folder/JSON import, `CIRCLE` / `CIRCLE + KEEP` rough cut assembly with LUT/desqueeze pre-applied, and frame-accurate proxy (`KIOO_*.{mkv,mp4}`) → S5II original relink with duration/fps guard and zero timeline drift.
- **7.3 — Reference Wipe & Bonjour `_nuru._tcp` Receiver**:
  - Target: `macos-app/Sources/Nuru/Reference/{ReferenceWipe.metal,ReferenceOverlay.swift}`, `macos-app/Sources/Nuru/Handoff/{BonjourReceiver,HandoffServer}.swift`.
  - Split L/R, Split T/B, and Diff wipe against Kioo reference stills. Opt-in LAN-only HTTP server with 6-digit/QR session token, strict extension/size/path guards, plus read-only `GET /kioo/luts` and `GET /kioo/reference`.
- **Gate:** Live paired transfer with S22+ Kioo `6.11`, zero dropped frames, idle CPU `< 2%`.

---

## Phase 8 — Shared Contact-Sheet Theme, Clipchamp Modular Workspace & Keymap Presets

**Goal:** Ship the visual matching pair alongside **Kioo Phase `7.1–7.2`**, combining the Contact-Sheet design tokens with Clipchamp's clean modular layout and industry-standard NLE naming/shortcuts.

- **8.1 — Shared Contact-Sheet Theme Engine**:
  - Load/mirror `docs/design/design-tokens.json` (`Darkroom Film` default, `Warm Paper Light` optional toggle with Film-Black viewer stage). Bundle/configure `Archivo` (`tnum`) + fallback fonts, apply *The Pencil Points Rule*, and standardize labels (`Media Pool`, `Viewer`, `Inspector`, `Timeline`, `Color`, `Audio`, `Export`, `Details`).
- **8.2 — Clipchamp-Inspired Modular Shell**:
  - Dual vertical icon rails framing collapsible, resizable **Sidebar 1** (`Import & Sort Media`, Audio, Templates) and **Sidebar 2** (`LUTs`, `Desqueeze`, `Color`, `Effects`, `Crop`, `Export`).
  - Persist widths/collapsed states; add floating viewer **Framing / Resolution / Open-Gate** icon, compact `|< -5s ▶ +5s >|` transport bar, and slim bottom `Details` bar.
- **8.3 — Modular Use-Case Workspaces, 3 Experience Modes & Export Dropdown**:
  - 1-click workspace switcher: `YouTube 16:9`, `Social 9:16 / 4:5`, `Open Gate 3:2 Reframe`, `Photo Studio` (auto-sets canvas framing + active sidebar tabs).
  - 3 Experience Modes matching Kioo (`Essential` / `Creator` / `Cinema Pro`) and clean Clipchamp-style **Export Dropdown** (`480p`, `720p`, `1080p`, `4K UHD`, `GIF`, plus `10-bit Master`).
- **8.4 — 5 Selectable Keyboard Shortcut Presets**:
  - Data-driven `KeymapManager` with **DaVinci Resolve (default)**, **Final Cut Pro**, **Premiere Pro**, **CapCut**, and **Custom** overrides (see [`DESIGN_SYSTEM.md` §3](./docs/design/DESIGN_SYSTEM.md)), plus searchable `?` cheat sheet.
- **Gate:** Side-by-side macOS Nuru + S22+ Kioo screenshots in both `Darkroom Film` and `Warm Paper Light`, verified keyboard preset switching.

### Editroom Repository Analysis & Refinements (`robbietilton/Editroom`, MIT License)

Analyzed [`robbietilton/Editroom`](https://github.com/robbietilton/Editroom) (`166` files, native macOS 14+ Apple Silicon Swift, **MIT license**). Clean-room architectural patterns and timeline ergonomics are adopted inside Nuru's `GPL-3.0-or-later` Rust `core-rs` + SwiftUI/Metal stack (zero code touches `lumix_monitor`):

- **8.5 — Universal macOS Command Shortcuts & Multi-Clip Selection**:
  - Wire standard macOS menu commands (`⌘C`/`⌘X`/`⌘V`/`⌘Z`/`⇧⌘Z`/`⌘A`/`⌘D`/`⌘I`/`⌘O`/`⌘S`/`⌘E`/`⌘=`/`⌘-`/`⌘0`, `⌥⌘C`/`⌥⌘V` Copy/Paste Grade, `⇧⌘L` Detach Audio, `⇧⌫` Ripple Delete) into `NuruCommands` with first-responder routing so text inputs (`NSTextView`/`NSTextField`, Rename, Titles, Search, Local AI) always keep native text editing.
  - Multi-clip selection (`⌘`-click, `⇧`-click, `⌘A`) backed by undoable Rust `core-rs` batch copy/cut/paste/duplicate/delete operations.
- **8.6 — Editroom-Inspired Multi-Track Video & Audio Stacking Timeline**:
  - Expand `core-rs` to `MAX_OVERLAYS = 5` (`V1..V6`) and `MAX_AUDIO_TRACKS = 8` (`A1..A8`) with per-track `hidden`, `muted`, `solo`, `locked`, and `gain_db` plus visible track counts (`V2`/`V1` and `A1`/`A2` by default, `+ Video`/`+ Audio` to grow).
  - Track headers matching Editroom's layout: Eye + Lock for video tracks; `M` / `S` / Lock / draggable `0.0` dB gain pill for audio tracks.
  - Filmstrip video clip cards with selection outline, `Graded` badge, diagonal transition hatches, corner fade-in/out handles, 2D drag-between-tracks with amber snap line, and dense waveform audio cards with inline dB + draggable fade-in/out dot handles.
  - Bottom horizontal zoom-scroll range bar with circular left/right resize grips anchored on the playhead.
  - Stacked `V2`-over-`V1` `AVMutableVideoComposition` playback & export with opaque occlusion culling (fast single-track path preserved when only `V1` without fades is active).

---

## Phase 9 — Editroom Speed Pack, Power-User Media Grouping, Timeline Groups, Voice Recorder & Multi-Display

**Goal:** Bring Editroom's scrubbing/playback speed architecture, make sorting hundreds of S5II photos/clips effortless, bring compound grouping and gap cleanup to the timeline, add direct voiceover recording, and unlock dual-monitor grading.

- **9.0 — Editroom Speed & Scrubbing Engine Pack**:
  - **`PlaybackGate` + bounded `BlockingWork` queue:** background thumbnails, waveforms, scene analysis, and AI yield hardware decoders/disk I/O while actively playing back.
  - **Opaque occlusion culling & `keepAllTracks` live track toggles:** skip decoding hidden lower layers during stacked playback/export and toggle track hide/mute without rebuilding `AVMutableComposition`.
  - **Paged JPEG `ScrubCache` & hover `ScrubStrips`:** fast timeline skimming with audio scrubbing (`⇧S`), layer-backed playhead/skim line, `120,000`-tick NTSC grid alignment (23.976/29.97/59.94/119.88), and `StallGuard` for external SD/SSD drives.
- **9.1 — Power-User Media Pool Grouping**:
  - Auto-group by **Time Session**, **Media Type** (`Photo`/`Video`/`Audio`/`Proxy`), **Kioo Rating** (`Circle`/`Keep`/`NG`/`Outtake`), **Lens / Aspect**, **8 shared Color Tags**, and **Custom Smart Bins**.
  - Batch rename with pattern tokens and **zero-copy APFS clone (`clonefile`)** folder export for sharing Dual Views (`By_Time` + `By_Group`) without duplicating disk space.
  - Optional future additions inspired by Editroom: on-device Vision **Scene Tags** (`beach`, `car`, `night`, `laughing`), searchable **Transcripts**, **FCPXML** export, and **`--mcp` AI agent bridge** with timeline cursor.
  - Tested on `/Users/baraka/Pictures/Lumix S5II/2026-12-19`.
- **9.2 — Timeline Compound Groups & Multi-Item Editing**:
  - Add `ClipGroup` metadata in `core-rs` (undoable group/ungroup) rendered as Clipchamp-style `Group 1 [▶1 · 🖼1 · ↻1]` cards with 8-color clip borders and subtle track tinting.
  - Multi-item selection for bulk move/grade/delete, smooth drag-and-drop snapping, **Sticky Edges**, **Freeze Frame**, **Reverse Clip**, **Speed Ramps**, and inline hover **Gap Removal** trash icon.
  - Audio polish inspired by Editroom: **Live Track VU Meters**, **Auto-Ducking** (duck music under voice/narration), **3-Band Clip EQ + Voice Isolation**, and **`-14 LUFS` Loudness Target Export**.
- **9.3 — Basic Audio & Voiceover Recorder**:
  - Reuse `AudioEngineMixer` / `AVAudioEngine` to record 48 kHz mono/stereo WAV straight onto the existing **`Narration`** track at the playhead (or save as a Media Pool Voice Note).
  - Live Peak/RMS VU meter, clip warning, `3-2-1` countdown, and headphone feedback guard (auto-mute monitor unless headphones connected).
- **9.4 — Multi-Display Support**:
  - Full-screen 10-bit Metal **Clean Feed Output** window on Display 2 (external monitor, TV, or iPad Sidecar) with optional LUT/guides toggle, reusing `MetalFrameRenderer`.
  - Detachable **Scopes** and **Media Pool** utility windows; graceful fallback on display disconnect.
- **Gate:** Real S5II `2026-12-19` video + photo sorting pass, compound group undo/redo, live VO recording, Display 2 clean-feed check.
- **Experience-mode fast path (follow-up to 8.3 / 9.0):** Essential is now a real lightweight mode, not only a tab filter. It locks preview to 1/4, hides filmstrip/waveforms/hover skim/audio scrub, scopes/wipe, effects, Clean Feed and extra track tools; enforces 2 picture + 2 separate audio clips in `core-rs` (no truncation on mode switch), blocks desqueeze in UI and export, compacts engine `@Published` updates to 10 Hz and limits Quick Export to 1080p/720p/480p. Creator keeps multi-track, titles, effects, group and export at 1/2 preview. Cinema Pro keeps every tool at Full preview. Mode buttons, tooltips and the Details bar show performance warnings. Manual chapter 6 adds screenshots and step-by-step tutorials.

---

## Phase 10 — Lightweight Photo Studio (Field-to-Delivery) & Full Kioo Parity

**Goal:** Deliver the lightest, fastest photographer field-to-delivery workflow inside Nuru by reusing the existing GPU/LUT stack, and close remaining Kioo ↔ Nuru parity gaps.

- **10.1 — Lightweight Photo Studio (Reusing `MetalFrameRenderer`)**:
  - **Import & Cull:** `LazyVGrid` + `CGImageSourceCreateThumbnailAtIndex` + `core-rs/src/stills.rs` instant `.RW2` preview. Keyboard culling: `P` (Pick/Circle), `K` (Keep), `X` (Reject/Outtake), side-by-side Compare.
  - **Edit:** Zero new GPU pipeline — drives `MetalFrameRenderer` with `LutLibrary`, `grade.rs` sliders, Crop/Rotate/Straighten, Split L/R Wipe, and **Copy/Paste Batch Grade** across selected photos.
  - **Delivery Export:** Batch JPEG/HEIF/PNG, Social **Carousels** (`4:5`, `1:1`, `9:16`, `3:2`), **EXIF Border Frames**, and APFS-cloned album folders. Syncs Cull & Look Recipes bidirectionally with Kioo via `kioo_session_v1.json`.
  - Tested on all `249` S5II JPGs in `/Users/baraka/Pictures/Lumix S5II/2026-12-19/Photos`.
- **10.2 — Kioo Pro Monitoring & Photo Parity Pack**:
  - Scopes: Histogram, **EL Zone (`-6..+6`)**, **Dual Zebras**, **Clipping Map**, **Pre/Post-LUT** toggle, Vectorscope **Skin-Tone I-Line**.
  - Photo/Color tools: **EXIF Health Audit** (stuck WB, slow shutter, high ISO + stopped-down aperture, non-3:2) + **1-tap Gray-World Auto-WB**, `#LUMIXPHOTOSTYLE NAT` `.cube` export, **Linear-Light Double Exposure**, and **S5II Camera/Rig Metadata Card**.
- **Gate:** End-to-end 249-photo cull → batch grade → carousel export + scope accuracy check on real S5II media.

---

## Phase 11 — Kioo-Matched Living User Manual (`v2.0`), Screenshot Automation & Final Stress Gate

- **11.1 — Living User Manual `v2.0`**:
  - Restructure `docs/manual/chapters/` to mirror Kioo's 8-chapter format:
    `01_quickstart.md`, `02_essential.md`, `03_creator.md`, `04_cinema_pro.md`, `05_feature_reference.md`, `06_scenario_recipes.md`, `07_shortcuts_cheat_sheets.md`, `08_troubleshooting_glossary.md`.
  - Add `docs/manual/scripts/capture_screenshots.py` automating macOS window captures using real S5II media in both `Darkroom Film` and `Warm Paper Light`.
  - Upgrade `build_manual.py` to embed screenshots as data URIs with matching Contact-Sheet A4 PDF styling and version/commit stamp; sync **Help → Nuru Quick Guide**.
- **11.2 — Final Mixed Photo+Video Stress & Efficiency Soak**:
  - 15-minute mixed Photo + 4K Open-Gate Video workflow soak on `/Users/baraka/Pictures/Lumix S5II/2026-12-19`.
  - Verify gates: **idle CPU `< 2%`**, **playback CPU `< 10%`**, **RAM `< 300 MB`**, **0 dropped frames**, **4K export `> 1.5×` realtime**, clean rebuilt A4 PDF, `cargo test` + `swift test` green.
- **Gate:** Final Phase 11 Release Sign-Off.

### Kioo `7.5` Parity — Shoot Catalog, Time-of-Day Grouping & Google Drive CloudSync
- **Done (2026-12-27):** `core-rs/src/kioo_import.rs` preserves optional `shoot_catalog` from `kioo_session_v1.json`; `ShootCatalogParity.swift` mirrors Kioo's 10 pro event presets, 7 Time-of-Day buckets (`Dawn`–`Night`), 9 Photo/Video Genres + aspect/time suggestions, universal `MediaSortOrder` (`arrow.up.arrow.down`), and `NuruCloudSyncExporter` (auto-detects Google Drive for Desktop `My Drive/Kioo-Nuru-Share`, APFS clone originals + ImageIO 2048 px client Web JPEGs, skips duplicates); `MediaPoolOrganizer` adds `.calendarDate`, `.partOfDay`, `.hourOfDay`, `.shootChapter`, `.genre` and excludes `CloudSync/`; `OrganizerViews` adds Sort cycle button, Shoot Preset menu, per-item Genre tag menu, and CloudSync strip. Verified: `cargo test` green, `swift test` green (incl. `ShootCatalogAndCloudSyncTests` 5/5).

---

## Phase 12 — KineMaster-Inspired Multi-Layer, Keyframe, Audio & On-Device AI Suite

**Goal:** Keep Nuru's native macOS Contact-Sheet design system (`Darkroom Film` / `Warm Paper Light`, dual rails, native inspectors, keyboard-first desktop ergonomics, ultra-light `Essential` mode untouched) and implement KineMaster's full tablet/PC/unlocked **feature set** inside `Creator` and `Cinema Pro` — preserving zero-copy VideoToolbox/Metal speed and `< 2%` idle / `< 10%` V1 playback CPU.

**Locked Architecture Amendments (2026-12-27):**
1. **Timebase & Coordinate Contract (`12.1`):**
   - Integer **`TICKS_PER_SECOND = 120_000`** (`TimeTicks = i64`) for keyframes, bookmarks, inline transition progress, and `split_at`/`trim_start`/`slip_clip` keyframe arithmetic (exact for 23.976/29.97/59.94/119.88/24/30/60 fps). Legacy `Clip.start/inpoint/duration` (`f64`) remains backward compatible.
   - Single **center-origin normalized coordinate convention**: `(0, 0)` = canvas center, `pos = [dx, dy]` canvas width/height fractions, `scale = (1, 1)` fit-to-canvas, `ShapeMask { cx, cy, w, h }` centered at canvas center.
   - Explicit timebase split: visual keyframes, shape masks, audio envelopes, and `PanZoom` (`0..1`) live in **clip-local time**; AI masks and 2-pass stabilization transforms are indexed by **source media time/frame** so `split_at` and `slip_clip` never invalidate caches.
   - Continuous UI drags (viewer drag, sliders, Bezier handles) coalesce into **one undo transaction** via `History::begin_transaction` / `end_transaction` / `cancel_transaction`.
   - Bump `.pfilm` `schema_minor` (`1`) with `#[serde(default)]` read compatibility for v1.0 files.
   - **No artificial software caps** on video overlay count or export resolution/FPS (`V1..V6` / `A1..A8` default fast lanes, expandable dynamically in `core-rs`, backed by optional `V2+` auto-proxy fallback).
   - Full `core-rs` support for Capture/Freeze Frame, Extract Audio (`detach_audio`), Reverse Clip flag, Duplicate/Replace Media, Timeline Bookmarks/Beat Pins, Slip trim, Pan & Zoom, and Multi-Aspect presets (`16:9`, `9:16`, `1:1`, `4:3`, `21:9`, `4:5`, `2.35:1` anamorphic).
2. **Occlusion Culling & FX Layer Semantics (`12.1` / `12.2`):**
   - In `render_plan.rs`, cull layers below an upper layer **only** when it is `BlendMode::Normal`, `opacity == 1.0`, full-frame coverage (`pos == 0`, `rotation == 0`, `scale >= 1.0`, `fill != Some(false)`, zero crop), with no `ShapeMask`, `ChromaKey`, `AiMask`, or active inline transition overlap.
   - `LayerEffectKind` (Blur/Mosaic/Glow/etc.) operates on the **flattened composite beneath it**, excluding post-grade text/captions/stickers/handwriting above it.
   - Transitions use Nuru's existing **inline overlap** model on `TrackRef::Video` (`prev.end - cur.start`, clamped `<= min(prev.dur, cur.dur) / 2`).
3. **Hybrid Metal Compositor Order & Parity (`12.2`):**
   - Pass order: Decode (explicit 10-bit/8-bit YCbCr) & Desqueeze → Cached 2-Pass Stab Warp (auto-zoom border clamp) → YCbCr Chroma Key (+ spill suppress) & Shape/AI Masks → Premultiply Alpha → Per-Layer 3D LUT & Grade → Keyframed Transform & 24 Blend Modes (gamma-encoded Rec.709/sRGB working space, pooled `rgba16Float`) → Region FX → Post-Grade Text/Captions/Stickers/Handwriting → Output Color Tags.
   - Share **one Metal shader library** between the V1 fast path and `NuruMetalVideoCompositor`; add V1 fast-path vs compositor pixel-parity tests; handle `cancelAllPendingVideoCompositionRequests()` cleanly with zero texture leaks.
   - Capture Frame reads directly from the rendered Metal frame/`CVPixelBuffer`; reversed clips use chunk-cached reverse playback for smooth long-GOP S5II scrubbing.
4. **Native Nuru UI Split (`12.3a` / `12.3b`):**
   - **12.3a (Core Interaction & Desktop Ergonomics):** `ViewerLayerStageOverlay`, inline timeline diamond keyframes, `KeyframeEditorView` (playhead diamond toggle + Bezier popover), Slip `[Y]`, Bookmarks/Beat Pins, Extract Audio, Capture/Freeze Frame, Reverse Clip, Multi-Aspect presets, Replace/Duplicate Media, numeric slider readouts, Finder drag-and-drop, ms/frame timecode toggle, expandable timeline height. `Essential` stays minimal and untouched.
   - **12.3b (Offline Local Asset Library & Creative Overlays):** offline royalty-free LUTs, transitions, fonts, stickers, SFX, motion presets + user drop-in pack folders; Handwriting draw-in/erase-out texture cache; Stickers; word-highlighted Kinetic Captions (`faster-whisper` already emits word timestamps via `word_timestamps=True`; `whisper-cli` currently emits segment-level lines only and will be upgraded to emit word-level timestamps with proportional fallback).
5. **Audio, Vision AI & Stability Budgets (`12.4`–`12.7`):**
   - **12.4 *(NEXT PRIORITY — ahead of `12.3b`/`12.5`/`12.6`; paired with Kioo `11.3`)*:**
     - Existing Studio Audio deliverables: per-buffer gain ramps for Audio Envelopes (no zipper noise), separated `TimePitch` voice-changer offset vs speed-ramp pitch lock, Reverb, safe stereo→mono downmix for `AVAudioEnvironmentNode` 3D Spatial Sound, `AUSoundIsolation` latency/PDC check, and Hybrid CoreML Vocal Separator.
     - **Offline Podcast & Voiceover Studio ("Adobe Podcast Enhance Speech" alternative — 100% local on Apple Silicon):**
       - **Stage 1 — Offline Speech Cleanup:** Integrate local **DeepFilterNet** (Rust/ONNX) to strip background noise and room echo automatically; cache cleaned WAV files under App Support keyed by source hash/size/mtime/version (never mutating originals).
       - **Stage 2 — Live `AVAudioEngine` Voice Studio DSP Rack:** 80 Hz HPF, 110–180 Hz warmth/proximity boost (`+2` to `+4 dB` for deeper/richer voice), optional subtle `-0.5` to `-1.0` semitone / formant polish, 3–4 kHz presence lift, 6–8 kHz de-esser, broadcast compressor, `-14 / -16 LUFS` loudness normalizer, and `AUSoundIsolation` live preview toggle.
       - **1-Tap Presets & Kioo Auto-Apply:** *Clean Voiceover*, *Deep Podcast*, *Warm Documentary*, *Radio Punch*, *Indoor Echo Fix*, plus creative FX (*Telephone*, *Megaphone*, *Cinematic Reverb*). Auto-applies `voice_studio_preset` tagged by Kioo `11.3` inside `kioo_session_v1.json`.
   - **12.5:** Vision stab analysis at `~640×360`, auto-zoom border clamp, cached under App Support keyed by source hash/size/mtime/version (never polluting media folders); MetalFX clearly labeled **Fast Spatial 2×**.
   - **12.6:** minimum target is **`macOS 14.0`** (`Package.swift`). Store Magic Remover/Mask caches as full-range luma MP4 (bind plane 0 directly as `.r8Unorm` via `CVMetalTextureCache`), apply 2–3 frame temporal smoothing, map `VNTrackObjectRequest` box → `VNGenerateForegroundInstanceMaskRequest` (`#available(macOS 14.0, *)`), and leave unverified CoreML model URLs empty behind a local `.mlpackage` import slot.
   - **12.7 / Phase 12 Gate (`[x]` Done 2026-12-29):** Real 4K 10-bit S5II `4:2:0` HEVC (`105241_video_05.MP4`, `3840×2560`, `224.1 fps` / `4.46 ms/f` `x420`) vs `4:2:2` 10-bit H.264 (`S5II_4K_10bit_422.MOV`, `263.0 fps` `x420` / `413.4 fps` native `x422`) documented on Apple M3; `V2AutoProxyManager` (`ProxyCache`) + `Phase12StabilityTests` (`4/4`) + `nuru-bench --livecheck-phase12` ALL PASS (`0.00392` parity, `pool=2->0` 100-frame cancellation soak, `2.11×` 4K export, `0.0%` idle / `6.00%` Essential playback CPU, `174.3 MB` max RSS, `0` dropped frames); Living Manual `v2.2` rebuilt.

## Future plan — Adobe interchange through Kioo

- Start with a Lightroom Classic round trip. Use Adobe's documented plug-in SDK for catalog reads and writes. Keep the existing Kioo session JSON as the contract between Kioo and Nuru. The Adobe adapter owns field mapping and file matching.
- Match records by relative path, then ask for relinking on missing or ambiguous matches. Map supported ratings and flags explicitly. Compare any proposed change against the catalog and Kioo values before applying it. Leave source photos intact.
- Carry Kioo recipes in the session JSON. Exchange Adobe develop settings only where a documented mapping preserves the result. List unsupported settings in the import report and support rendered JPEG or TIFF delivery for finished looks.
- Prototype export and re-import with duplicate names, moved files, conflicting edits, and unsupported settings. Require an unchanged second import to apply zero edits. Scope Premiere timeline interchange separately after the photo round trip is verified.

## Follow-up slice (2026-12-28)
- [x] Crash reporting (Nuru)
- [x] First-run onboarding view
- [x] Accessibility label on main window
- [x] Perf smoke in CI
- [x] Cross-repo verify-handoff.sh
- [x] Full accessibility audit (Slice N4: labels on main shell, transport, Photo Studio, onboarding steps, Diagnostics; written audit in `docs/design/DESIGN_SYSTEM.md`; live VoiceOver walkthrough still needs a person)
- [x] Crash reporter UI (export/clear button) (Slice N4: Diagnostics sheet **Crash log** row with **Export crash log…** / **Clear crash log**, status text, disabled states)
- [x] S5 II LUT & recipe collection v1 (2026-12-28): shared 100-entry catalog
  (`scripts/build_lut_collection.py` → `data/lut_collection_v1.json`,
  `docs/lut-collection.md`); `fetch-luts.sh` extended to 199 LUTs (VARICAM 35,
  Panasonic Creator's 9, PhotosByZack 20, Bransford 33-point, V-Log Alchemy
  adapter); `docs/luts.md` and manual chapter 5.2 updated.
- [x] LUT creator expansion v2 (2026-12-28): 165-entry catalog with creator
  YouTube/Instagram/website links and `docs/luts-creators.md` grouped by creator
  (28 creators/sources, 15 with YouTube); new Skin Tone & Melanin category (24);
  CameraRig 15, Gabrielle Blackwood GB 8, Ross & His JPEGs 14, IWLTBAP 9,
  Kobbyshots, Sirmee, Slammy, Prince Meyson, Waqas Qazi, Caleb Hoover, Dunna Did
  It, Jamie Fenn, Cullen Kelly, Gerald Undone, Leeming LUT Pro; `fetch-luts.sh`
  now installs 227 LUTs (5 GB 33-point, 9 IWLTBAP V-Log, 14 Ross).
- [x] LUT doc pass (2026-12-28): `lut-collection.md` detailed cards grouped by
  category plus a "Creator recommendations at a glance" table; 41 entries carry
  a source-specific profile/exposure/settings recommendation (`recommendation`
  in JSON/Dart, shown in Kioo's LUT notice). All 165 entries kept.
- [ ] Live S5 II check of the 20 recipes, 4 Hybrid My Photo Style flows and
  the 65-point → 33-point conversion guidance. *(Needs an S5 II body; cannot be
done in this workspace.)*

- [x] LUT wave v3 (2026-12-28): **191-entry** catalog (Log & Colour Conversions 7,
  ARRI & Alexa Looks 9 incl. 2 CameraRig moves, Lightroom Presets & Grades 11;
  Cinematic 35; total 159 LUT + 17 Recipe + 4 Hybrid + 6 Preset + 5 Grade).
  New `scripts/build_log_converters.py` generates original 33-point
  `VLOGSLOG.cube` (V-Log → S-Log3/S-Gamut3.Cine) and `VLOGLOGC.cube` (V-Log →
  ARRI LogC3/AWG3 EI 800); `fetch-luts.sh` also installs the V-Log Alchemy ARRI
  Classic 709 look and 35 Nick Driftwood free V-Log Real Time LUTs (265 LUTs,
  14 categories). Official ARRI packages/Look Library, OFFWHITECOLOR, Phantom
  LUTs, Filmkit, GHAlex, Lightroom presets and Resolve grades are documented as
  paid/checkout or not bundled; `docs/luts.md`, README, manual chapters 01/02/05
  updated and manual rebuilt. 53 entries carry creator recommendations (46
  creators/sources, 22 with YouTube).
- [ ] Live S5 II check of the new original V-Log → S-Log3 / V-Log → LogC3
  converters and the ARRI LogC3 pipeline (not tested on a camera body). *(Needs an
S5 II body; cannot be done in this workspace.)*

---

## Phase 13 — Creator OS Pipeline: Director Mode Auto-Assembly, Kioo Gallery/Proxy Ingest, S5II Localization & Toolbar Polish

> **Cross-Repo Companion Roadmap:** [`../lumix_monitor/PLAN.md`](../lumix_monitor/PLAN.md) (Kioo Phase `11.1–11.6`).
> **Execution Order:** Runs right after **`12.4`** (Studio Audio + Offline Podcast/Voiceover Studio) and **ahead of** queued `12.3b`, `12.5`, `12.6`, and `12.7` so the full Kioo → Nuru Creator OS pipeline ships end-to-end together.
> **Clean-Room Boundary:** Nuru (`GPL-3.0-or-later`) and Kioo interoperate strictly via data formats (`kioo_session_v1.json`, `scene_plan_v1.json`, `.cube` LUTs, `.kioo_photo.json`, `design-tokens.json`).

### Already Shipped vs. Delta Audit (Do Not Rebuild)

| Area | Already Shipped in Nuru | Remaining Delta in `12.4` + Phase 13 |
| --- | --- | --- |
| **Kioo session import & LAN** | `7.1–7.3` (`kioo_import.rs`, `KiooHandoff`, `KiooLanServer`, proxy relink, Metal reference wipe), `7.5` Shoot Catalog parity | **`13.1`:** Additive `scene_plan_v1` + `voiceover_cue` parsing, multi-scene `.pfilm` auto-assembly, Narration VO markers, `.fcpxml`/CapCut exporters. **`13.2`:** Full gallery/proxy/date/TZ/GPS bulk ingest polish |
| **Voiceover recording** | `9.3` `VoiceRecorder` (`48 kHz` WAV straight onto `Narration` track, VU, `3-2-1`, headphone guard) | **`12.4`:** DeepFilterNet offline cleanup + live `AVAudioEngine` Voice Studio DSP rack & presets (auto-applies Kioo `voice_studio_preset`). **`13.1`:** Jump directly between VO-placeholder markers to record + 1-click enhance |
| **Photo Studio & EXIF borders** | `10.1–10.2` Photo Studio, cull/batch grade, carousels, EXIF Border Frames, EXIF Health Audit | **`13.2`:** Verify zero forced watermark across all exports (opt-in custom watermark only) |
| **LUT Library** | 191-entry catalog v3 (`265` installed cubes, `14` categories, `docs/luts-creators.md`) | **`13.2`:** Pin/highlight favorite film looks (*Warm 200*, *Gold 200*, *Chrome*, *Fold*) |
| **Modular UI & Themes** | `8.1–8.4` Contact-Sheet themes (`Darkroom Film` / `Warm Paper Light`), Clipchamp shell, 5 keymaps | **`13.4`:** Move Photo/Video mode switch + Theme quick toggle to top-right toolbar; gallery zoom/density & A/B compare polish |
| **Localization (`l10n`)** | English UI copy | **`13.3`:** String Catalogs (`.xcstrings`) covering `en`, `sw`, and full Lumix S5II UI language set (incl. RTL) |

- **13.1 — Director Mode (`scene_plan_v1`) Auto-Assembly, VO-Marker Narration & Universal NLE Export** *(Priority 2 — right after `12.4`; paired with Kioo `11.2`)*:
  - Extend `core-rs/src/kioo_import.rs` to parse additive `scene_plan_v1` fields (`scene_id`/`set`, `shot_type`, `target_duration_sec`, `description`, `framing_hint`/`graphic_cue`, `voiceover_cue` / `VO_LATER`) from `kioo_session_v1.json`.
  - Auto-assemble multi-scene `.pfilm` timelines from Kioo takes (`Scene 1 - T1/T2/T3`, selecting `CIRCLE` takes) and place **Voiceover Placeholder Markers** on the `Narration` track where Kioo flagged `VO_LATER`.
  - Wire existing `VoiceRecorder` (`9.3`) to jump directly between VO markers, record narration with live monitoring, and apply `12.4` Voice Studio enhancement in 1 click.
  - Add **`.fcpxml`** timeline export (with scene & VO markers) for Final Cut Pro / DaVinci Resolve and **ordered scene-folder + `.srt` cue sheet** export for CapCut.

- **13.2 — Full Kioo Gallery & Proxy Bulk Ingest, Zero-Watermark Guard & Pinned Film Looks** *(paired with Kioo `11.4`–`11.5`)*:
  - Extend `KiooHandoff` / `KiooLanServer` (`7.2`–`7.3`) to ingest full Kioo gallery catalogs, proxies, date/time/TZ, and optional GPS location directly into Media Pool & Photo Studio with 1-click proxy → S5II original relink.
  - Audit all video/photo export paths to confirm **zero forced watermark** (opt-in custom watermark only).
  - Pin favorite film looks (*Warm 200*, *Gold 200*, *Chrome*, *Fold*) in the 191-entry LUT Library.

- **13.3 — All Lumix S5II Languages Localization (`l10n`)** *(paired with Kioo `11.5`)*:
  - Migrate SwiftUI UI strings to Apple String Catalogs (`.xcstrings`) supporting `en`, `sw`, and the full Lumix S5II UI language set (`de`, `fr`, `es`, `it`, `pt`, `nl`, `sv`, `da`, `fi`, `no`, `pl`, `cs`, `hu`, `ro`, `tr`, `el`, `ru`, `uk`, `ja`, `zh-Hans`, `zh-Hant`, `ko`, `th`, `ar` incl. RTL layout verification), keeping terminology aligned with Kioo.

- **13.4 — Top-Right Toolbar & Gallery UX Polish** *(Priority 6 — Last; paired with Kioo `11.6`)*:
  - Move the **Photo/Video mode switch + Theme quick toggle** (`Darkroom Film` / `Warm Paper Light`) into the **top-right toolbar** per notebook sketch (paired with Kioo's right-bar move in `11.6`).
  - Add pinch-to-zoom / density slider parity and A/B quick compare polish in Photo Studio & Media Pool.

- **Phase 13 Gate**: End-to-end Kioo `11` → Nuru `12.4` / `13` live shoot-to-delivery run (Director Mode multi-scene import → VO-marker narration + DeepFilterNet/Voice Studio enhancement → `.fcpxml`/CapCut/4K export, gallery/proxy relink, zero-watermark export check, S5II `l10n` spot-check incl. RTL, top-right toolbar screenshots in both themes, `< 2%` idle / `< 10%` playback CPU, `cargo test` + `swift test` green, Living Manual `v2.2` rebuilt).
