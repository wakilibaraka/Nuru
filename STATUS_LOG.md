# Nuru — Status Log

Living log, same pattern as Kioo. One entry per completed slice: what was verified,
measured numbers, and known gaps. Update this file in the same commit as the slice.

Status keys: **Verified** = command was run and this is its output. **Human needed** =
cannot be checked without the user's screen or hardware. **Gaps** = known limits.

---

## 2027-01-02 — Slice D1/D2 Visual QA: Running App, Six Surfaces & Photo Studio

- **Files:** `macos-app/Sources/NuruApp/{PlayerTimelineView,OrganizerViews,ModularShellViews}.swift`, `docs/manual/chapters/{03_creator,06_scenario_recipes,07_shortcuts_cheat_sheets}.md`, rebuilt `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `STATUS_LOG.md`, `graphify-out/GRAPH_REPORT.md`.
- **Fixed from screenshots:**
  - Timeline bar now uses `.fixedSize(horizontal: false, vertical: true)` so the ruler and footer hug the V1/A1 tracks instead of leaving dead vertical gaps.
  - Organizer action is labelled **Scan Folder…** (tooltip **Scan Shoot Folder…**) so it no longer truncates at drawer width; the **Group by** picker and sort button are fixed to their ideal width so **Time Session** / **Newest** stay readable.
  - Media Pool clip metadata is single-line with slight scale-down and fixed horizontal size so duration / resolution no longer wrap onto a second line.
  - Manual references updated from **Scan Shoot Folder…** to **Scan Folder…**.
- **Visually checked on the packaged release app:** removed the old `/Applications/Nuru.app`; loaded `nuru-p1-4k.mov`, `P1011321.MOV` and the anamorphic test clip plus 42 real S5II JPGs from `/Users/baraka/Desktop/New Year Videos/S5ii talk 31-12`. Checked the unified top toolbar, timeline spacing, collapsed empty V2/A2 (only V1/A1 shown), filmstrip thumbnails, 22 px status strip and its details popover (theme, render/drop-frame stats, Diagnostics…), left/right drawer collapse and reopen rails, and Photo Studio with real DC-S5M2 EXIF, scrubbers and Hide/Show Inspector. All 6 surfaces (Anodized Graphite, Warm Carbon, Brushed Slate, Warm Paper / Linen, Daylight Alabaster, Studio Stone) were switched in both Rounded and Boxy corners; screenshots were reviewed for contrast and clipping.
- **Checks:** `swift build --package-path macos-app` OK; `swift test --package-path macos-app` **184 passed, 1 pre-existing skipped, 0 failures**; `./scripts/verify-handoff.sh` OK; `graphify update .`; manual rebuilt (5882 KB HTML / 5402 KB PDF); release app rebuilt and relaunched with the recovered 3-clip session; no Nuru app copies remain in `/Applications` or `~/Applications`.
- **Note:** Row screenshots for all 12 surface/corner combinations were inspected from saved images; the final narrow-width picker change compiled and the new build launched, but the drawer at 1200 px width was not re-screenshotted after that last tweak.

---

## 2027-01-02 — Slice N5: Dual-Aspect Export & Adjustable Frame Guides

- **Files:** `macos-app/Sources/NuruPlayer/DualAspectExport.swift` (new), `VideoExporter.swift`, `macos-app/Sources/NuruApp/{PlayerScreen,PlayerSheets,ModularShellViews,PlayerGradeBar}.swift`, `macos-app/Tests/NuruPlayerTests/DualAspectExportTests.swift` (new), `docs/manual/chapters/05_feature_reference.md`, rebuilt manual, `PLAN.md`, `STATUS_LOG.md`, `graphify-out/GRAPH_REPORT.md`.
- **Implemented:**
  - **Dual-aspect export:** new `ExportAspectMode` (`Same as picture`, `16:9 landscape`, `9:16 vertical`, `16:9 + 9:16 (both)`) and `ExportPlanner.plannedRequests`. The sheet writes `film-16x9.<ext>` and `film-9x16.<ext>` in one run from the same graded timeline; the 9:16 version uses the horizontal reframe centre set by dragging the dual guide. Multi-size batches fan out per aspect (`film-16x9-1080p`, `film-9x16-1080p`); quick-export presets are re-planned per aspect so a 16:9 size never leaks into the vertical file. A forced crop aspect overrides saved clip-look crops so the output always has the requested shape. Export sheet shows the target size for each aspect, and **Export ▾** has a direct **Export 16:9 + 9:16 (both)…** entry.
  - **Frame guides:** `GuideMode` adds **16:9 + 9:16** (cycle Off → Thirds → Social safe → dual). The overlay draws an amber 16:9 frame and a cyan 9:16 frame with thirds lines; the 9:16 frame can be dragged left/right in the viewer to reframe the vertical export. New **Guide strength** slider (10–100 %) scales line opacity and the outside-frame veil, in the Framing popover and Crop inspector.
- **Checks:** `swift build --package-path macos-app` OK; `DualAspectExportTests` 3/3 passed (aspect targets, planner names/centres/forced aspect, real dual export verifying the 16:9 and 9:16 video tracks, batch + quick preset sizes); full `swift test --package-path macos-app` passed with 0 failures (1 pre-existing skip); manual rebuilt.
- **Note:** The dual guide overlay and drag interaction compile and are wired to the planner, but I did not look at them in the running app; live check of the drag and the export sheet is still needed.

---

## 2026-12-31 — Slice N4: Redesign Close-Out (Crash Log UI, Accessibility Audit, Manual)

- **Files:** `macos-app/Sources/NuruApp/{WorkspaceViews,ModularShellViews,PhotoStudioView,NuruOnboardingView}.swift`, `docs/design/DESIGN_SYSTEM.md`, `docs/manual/chapters/{05_feature_reference,07_shortcuts_cheat_sheets}.md`, rebuilt `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`, `graphify-out/GRAPH_REPORT.md`.
- **Implemented:**
  - **Crash log UI:** `DiagnosticsSheet` now has a **Crash log** row with **Export crash log…** (`NSSavePanel`, writes `~/Library/Logs/Nuru/crash.log`) and **Clear crash log** buttons, a status line, and disabled states when the log is empty.
  - **Accessibility audit:** added `accessibilityLabel` (and selected state) to the main shell Photo/Video switch, theme toggle and sidebar collapse buttons; labels on all icon-only transport controls, A/B bypass, mute/unmute and timeline zoom buttons; labels on Photo Studio grid density, batch selection, hold-to-peek Original; onboarding steps combine into one spoken sentence per step; Diagnostics log labelled. Written audit added to `DESIGN_SYSTEM.md`.
  - **Living manual:** updated Photo Studio chapter (runs in the shared window shell, Film Effects section, double-exposure blend modes, Kioo recipe round trip), Kioo workflow (Slices N2/N3 parity), Diagnostics/crash log, Photo-mode global shortcuts, and rebuilt HTML + PDF.
- **Checks:** `swift build --package-path macos-app` OK; `swift test --package-path macos-app` passed (see test summary); manual rebuilt (`5876 KB` HTML / `5360 KB` PDF, 11 embedded images); `graphify update .` refreshed.
- **Note:** Live VoiceOver walkthrough and keyboard-only manual pass were not run; they need a person at the built app.

---

## 2026-12-31 — Slices N3 / Embed / Shortcuts: Photo Studio FilmEditEffects Parity, Embedded Shell & Photo-Mode Shortcuts

- **Commits:** `649aa68` (FilmEditEffects parity + MediaEditMeta round trip), `d913d52` (Photo Studio embedded in shared window shell, pane resizing), `01fabf0` (global shortcuts in Photo mode).
- **Implemented:**
  - **Rendering parity (`KiooFilmEffectsRenderer.swift`, `KiooMediaEdit.swift`, `PhotoStudio.swift`, `PhotoStudioView.swift`):** grain, fade, halation, glow, relight, blur kind/amount (Off, Zoom, Motion) and mask scope (Both, Subject, Background) with Mask X/Y, plus double-exposure blend modes (Balance, Additive, Screen, Lighten); Photo Studio writes the same fields back to `kiooMediaEditJSON` for the Kioo round trip.
  - **Embedded Photo Studio (`ModularShellViews.swift`, `PhotoStudioView.swift`, `PlayerScreen.swift`, `WorkspaceConfig.swift`):** Photo Studio now runs inside the shared shell (top bar, left rail, sidebars, transport); side panes adapt to window width.
  - **Photo-mode shortcuts (`KeymapManager.swift`, `PlayerScreen.swift`):** the shell key monitor dispatches only menu/global actions in Photo mode (Export exports current photo picks, Show Shortcuts opens the sheet); the photo canvas handles its own letter keys and ignores Cmd/Option/Ctrl combos.
- **Tests:** `KiooMediaEditHandoffTests`, `ShellToolbarTests`, `TimelineStackingAndShortcutsTests` (including `testPhotoModeKeyMonitorOnlyDispatchesGlobalActions`) passed in their slices; full `swift test --package-path macos-app` passed again in N4.
- **Note:** No live screenshot recapture for the embedded Photo Studio layout; SwiftUI tests cover structure and key routing only.

---

## 2026-12-31 — Slice N2: Kioo MediaEditMeta Recipe & NuruTakeRecord Cue Bridge

- **Files:** `core-rs/src/kioo_import.rs`, `core-rs/src/ffi/media.rs`, `core-rs/src/ffi/tests.rs`, `core-rs/tests/kioo.rs`, `core-rs/tests/data/kioo_media_edit_session.json`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{KiooMediaEdit,KiooHandoff,KiooLanServer,PhotoStudio,MediaPoolOrganizer,DirectorExport,NuruTheme}.swift`, `macos-app/Sources/NuruApp/KiooSheet.swift`, `macos-app/Tests/NuruPlayerTests/KiooMediaEditHandoffTests.swift`, `PLAN.md`, `STATUS_LOG.md`.
- **Implemented:**
  - **Wire parser (`kioo_import.rs`, `ffi/media.rs`):** Added `KiooMediaEditMeta` (`trim_in_sec`, `trim_out_sec`, `look_id`, `look_strength`, `adjust_params` = `LabEditParams`, `film_effects` = Slice 11.10 `FilmEditEffects`, `cover_frame_uri`, `updated_at_ms`, verbatim `raw_json`), parsed from `gallery_items[].look_recipe` JSON strings/objects plus `shoot_catalog.media_edits` and top-level `media_edits`. Added `take_markers`, `setting_markers`, `slate_markers_ms`, `ended_at` and full `NuruTakeRecord` cues to `KiooTakeInfo` / `KiooGalleryItemInfo` / `KiooSessionInfo`; `parse_kioo_photo_sync` now also returns `media_edits`. Legacy plain `look_recipe` strings (`"GOLD200"`), `photo_culls`, `look_recipes` and old `KIOO_takes_*.json` stay compatible.
  - **Photo Studio mapping (`KiooMediaEdit.swift`, `KiooHandoff.swift`, `PhotoStudio.swift`, `MediaPoolOrganizer.swift`):** Maps `LabEditParams` contrast/brightness/exposure (`±100` → `±3` stops), temperature, tint, saturation, hue, look strength → `lutStrength`, trims, and double-exposure file/opacity into `PhotoRecipe`; resolves look/LUT ids against `look_recipes` and local `.cube` entries. Kioo-only fields remain verbatim in `PhotoRecipe.kiooMediaEditJSON`, `PhotoItem.mediaEditMetaJSON`, `KiooItemMetadata.mediaEditMetaJSON` and stored gallery metadata.
  - **KiooSheet & LAN:** `POST /kioo/session` reply now reports `media_edits` and `recipes` counts. `KiooSheet` shows recipe summaries (`look %`, trims, adjust, FX, RECIPE badge), take cue counts/notes, and received-session rating/cue/recipe totals.
  - **Director export (`DirectorExport.swift`):** Projects `NuruTakeRecord` rating, notes, `take_markers` (`recStart`/`recStop`/`slate`), `slate_markers_ms` and `setting_markers` into FCPXML 1.10 `<marker>`s and `.srt` cue lines; existing scene/`[VO_LATER]`/rating bins unchanged.
  - **Theme compile fix:** Removed duplicate/obsolete `NuruThemeID` surface cases and duplicate corner/well definitions left by N1 so the Swift package builds cleanly and the existing legacy contrast test stays scoped to `darkroom_film` / `warm_paper_light`.
- **Checks:** `cargo test` new parser + FFI tests passed; `./scripts/build-rust-macos.sh` rebuilt bindings/XCFramework; `swift build --package-path macos-app` OK; `KiooMediaEditHandoffTests` 3/3 (live LAN POST fixture, Photo Studio mapping/raw-JSON preservation, FCPXML/SRT cue projection); targeted `DirectorModeTests`, `KiooLanAndWipeTests`, `KiooGalleryIngestTests`, `KiooHandoffTests`, `Phase8WorkspaceTests` passed; `./scripts/verify-handoff.sh` → `HANDOFF CONTRACT OK`; `graphify update .` refreshed the graph.
- **Note:** Kioo `FilmEditEffects` grain/fade, halation, glow, relight, blur kind/amount, radial mask scope and double-exposure blend modes are parsed and preserved, but Photo Studio rendering parity for those fields (plus Kioo fade/grain shader parity and exact brightness curve) is deferred to Slice N3. `KiooSheet` is covered by data/unit tests, not by a live visual screenshot.

---

## 2026-12-31 — Slice N1: Nuru Studio v2.5.0 Theme Surfaces & Machined Chrome

- **Files:** `macos-app/Sources/NuruPlayer/NuruTheme.swift`, `WorkspaceConfig.swift`, `macos-app/Sources/NuruApp/{ThemeComponents,ModularShellViews,NuruApp,PlayerScreen}.swift`, `macos-app/Tests/NuruPlayerTests/Phase8WorkspaceTests.swift`, `docs/design/design-tokens.json`, `docs/design/DESIGN_SYSTEM.md`, `docs/COMMANDS.md`, `docs/manual/chapters/{01_quickstart,05_feature_reference}.md`, rebuilt `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `AGENTS.md`.
- **Implemented:** Synced `layout.corner_styles` and `layout.corner_style_defaults` into Nuru's `design-tokens.json`. Added `NuruSurfaceID` (6 Studio v2 surfaces: Anodized Graphite, Warm Carbon, Brushed Slate, Warm Paper / Linen, Daylight Alabaster, Studio Stone) with `loadSurfaces` token parity, `NuruCornerStyle` Rounded/Boxy tokens with mode defaults, matte `#0A0B0D` media stage (Graphite + all 3 light surfaces; Carbon/Slate use their token near-black stages), recessed `surfaceWell` thumbnail well, and token-driven corner radii on keycap chips, stat bands, and the top-right theme toggle. Surfaces and corner style are selectable from **View → Theme** / **View → Corner Style**, persisted in `ShellLayoutPreferences`, and via `theme.set` / `corner.set` command bus. Legacy `darkroom_film` / `warm_paper_light` themes and parity/contrast tests are unchanged.
- **Checks:** `swift build --package-path macos-app` OK; `./scripts/verify-handoff.sh` → `HANDOFF CONTRACT OK` (Kioo contract tests, Nuru Rust and Swift suites); manual rebuilt (`5873 KB` HTML / `5320 KB` PDF, 11 embedded images). No screenshots recaptured (visual check of new surfaces pending).
- **Note:** Studio v2 canonical surface tokens use muted text values below the 4.5:1 WCAG AA threshold (e.g. `text_muted` ~2.8–4.3:1 on panels); Nuru keeps the existing WCAG test scoped to its native themes and exposes the Studio tokens verbatim for parity.

---

## 2026-12-31 — Kioo Studio v2 Design Token & Graphify Handoff

- **Files:** `docs/design/design-tokens.json`, `docs/design/DESIGN_SYSTEM.md`, `PLAN.md`, `STATUS_LOG.md` (Kioo source: `docs/design/design-tokens.json` v2.5.0).
- **Implemented:** Synced the Kioo Studio v2 token handoff into Nuru: added `surface_textures` (6 Kioo v2 surfaces), `availability_states`, `essential_naming_map`, Studio v2 reference themes (`studio_dark`, `daylight_paper`), `handedness_default: right`, and the 10-scenario `director_plan` (Wedding default). Nuru's `darkroom_film` / `warm_paper_light` / `refined_classic` theme keys and `clip_color_tags` stay unchanged for Swift parity tests. Documented the handoff in `DESIGN_SYSTEM.md`.
- **Graphify:** built/updated the Nuru knowledge graph (`graphify-out/GRAPH_REPORT.md`).
- **Verified:** `./scripts/verify-handoff.sh` → `HANDOFF CONTRACT OK` (Kioo contract tests, Nuru Rust and Swift suites). Repointed the script's Kioo test list to current files after 3 legacy test paths (`slice611`, `slice115`, `slice116`) were removed.

---

## 2026-12-29 — KiooSheet Port Formatting Polish (`String(lanPort)`)

- **Files:** `macos-app/Sources/NuruApp/KiooSheet.swift`, `STATUS_LOG.md`.
- **Implemented:** Formatted `lanPort` with `String(lanPort)` instead of locale-grouped interpolation (`49,200` → `49200`) across Bonjour/listening status and LAN endpoint labels.
- **Verified:** `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`**.

---

## 2026-12-29 — Slice 12.7 & Phase 12 Gate: Stability Stress Suite, Living Manual v2.2 & Gate Sign-Off

- **Files:** `macos-app/Sources/NuruPlayer/{V2AutoProxy,MetalFrameRenderer,VideoPlaybackEngine}.swift`, `macos-app/Sources/NuruApp/{PlayerScreen,QuickGuideView}.swift`, `macos-app/Sources/NuruBench/{Phase12Livecheck,main}.swift`, `macos-app/Tests/NuruPlayerTests/Phase12StabilityTests.swift`, `docs/manual/{README,scripts/build_manual}.py` / `docs/manual/chapters/{01_quickstart,05_feature_reference,07_shortcuts_cheat_sheets,08_troubleshooting_glossary}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- **Implemented:**
  - **`V2+` Auto-Proxy Fallback (`V2AutoProxy.swift`, `VideoPlaybackEngine.swift`, `PlayerScreen.swift`):** Added `V2AutoProxyPolicy` & `V2AutoProxyManager` (`~/Library/Application Support/Nuru/ProxyCache/<fnv64>_<size>_<mtime>_<edge>p_v1.mov` via atomic `.part` VideoToolbox H.264 encode) triggered when simultaneous video layers `>= 2` and `V2+` width `>= 1920 px`. `V1` stays native 10-bit, **Export always uses full-res originals**, and **`Essential` mode stays strictly excluded** (`experienceMode == .essential` forces `isUsingMetalCompositor == false` and `activeV2ProxyClipIDs = []`).
  - **Pool Diagnostics & Extended Phase 12 Livecheck (`MetalFrameRenderer.swift`, `Phase12Livecheck.swift`, `main.swift`):** Added read-only `MetalFrameRenderer.compositorPoolStats` (`activeTextures`, `width`, `height`), `--clip422 <path>` flag, `4:2:2` vs `4:2:0` sequential decode benchmarks (`x420` and `x422`), `V2+` auto-proxy 3-layer playback check, V1 fast-path vs `NuruMetalVideoCompositor` pixel-parity check (zero grade + extended grade/LUT), `pool=2->0` cancellation soak verification, `Essential` V1 playback invariant check, and 4K export speed check (`> 1.5×`).
  - **Automated Stability Suite (`Phase12StabilityTests.swift`):** Added 4 deterministic tests covering `4:2:2` vs `4:2:0` 10-bit decode + `V2+` auto-proxy fallback, V1 vs compositor pixel parity (`BGRA` & `x420`, zero grade & LUT+grade), 100-frame `cancelAllPendingVideoCompositionRequests()` + `CompositorTexturePool` leak soak (`<= 4` active pooled textures, `0` after `purgeCompositorPool()`), and `Essential` mode exclusion.
  - **Living Manual `v2.2` & Quick Guide Sync:** Updated `build_manual.py`, `README.md`, chapters `01`/`05`/`07`/`08` (incl. Slice 12.7 Apple M3 `4:2:2` vs `4:2:0` & `V2+` auto-proxy documentation), and `QuickGuideView.swift` to `v2.2`.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **130 passed, 0 failed** (`91` unit + `39` integration).
  - `swift test --package-path macos-app` → `NuruPlayerTests` **163 tests** (`162` passed, `1` pre-existing skip, `0` failed, incl. `Phase12StabilityTests` **4/4**), `NuruCoreTests` **3/3** passed (**165 passed, 1 skipped, 0 failed**).
  - `swift run --package-path macos-app -c release nuru-bench "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4" --livecheck-phase12 --clip422 test-media/synthetic/S5II_4K_10bit_422.MOV --lut "$HOME/Library/Application Support/Nuru/luts/LUMIX V-Log/Dramatic BlockBuster.cube"` → **`Phase 12 livecheck result: ALL PASS`**:
    - `A0-V1-FastPath`: `comp=false`, `x420` 10-bit, `70/70` frames, `0` dropped, **`5.6%` CPU**, `67.0 MB` RSS.
    - `A1-Comp-2Layer-Trans` / `A2-Comp-3Layer-4K`: `comp=true`, `64RGBAHalf`, `71/71` & `72/72` frames, `0` dropped, `14.7%` & `15.3%` CPU, `144.8 MB` & `154.5 MB` RSS.
    - `B3-Export-4K-Speed`: `3840×2160`, `300` frames, **`2.11×` realtime** (`> 1.5×` PASS), `54.6 MB`. (`B1-Export-HEVC10`: `1.45×`; `B2-Export-9x16`: `3.19×`).
    - `C1-ReverseCache` / `C2-Reverse-Live`: `25/25` cache hits; live `45/45` frames, `0` dropped, `19.2%` CPU.
    - `E-Soak-100x4K`: `3840×2560`, avg/max `9.50/37.48 ms`, `CompositorTexturePool` **`2 -> 0`**, RSS `156.0 -> 138.0 MB` (`-18.0 MB` delta, `190.7 MB` peak).
    - `F1..F4` Apple M3 `4:2:2` vs `4:2:0` Decode: `4K 4:2:0 HEVC (req=x420)` **`224.1 fps`** (`4.46 ms/f`, `16.4%` CPU); `4K 4:2:2 H.264 (req=x420)` **`263.0 fps`** (`3.80 ms/f`, `14.2%` CPU); `4K 4:2:2 H.264 (req=x422)` **`413.4 fps`** (`2.42 ms/f`, `19.0%` CPU); `1080p 4:2:2 H.264 (req=x422)` **`1286.9 fps`** (`0.78 ms/f`).
    - `G1-V2Plus-AutoProxy-3Layer`: `2` `V2+` proxies active, `56/56` frames, `0` dropped, **`13.2%` CPU** (vs `15.3%` native 3-layer).
    - `G2-Essential-V1-Invariant`: `comp=false`, `x420`, `88/88` frames, `0` dropped, **`6.7%` CPU**, `72.1 MB` RSS.
    - `H-V1-vs-Compositor-Parity`: `zeroGradeMaxDiff = 0.00392`, `gradeLutMaxDiff = 0.00392` (`< 0.01`).
  - `./scripts/package-app.sh` + `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → `Nuru 0.5.1 (6)` codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports.
  - Isolated packaged `Nuru.app` command-bus check on `105241_video_05.MP4`:
    - **Idle CPU:** **`0.0%`** across 5 samples (`< 2%` PASS), RSS **`171.2–171.7 MB`** (`< 300 MB` PASS).
    - **Essential 4K Playback CPU:** **`4.0%–7.3%`**, median **`6.00%`**, mean **`5.98%`** (`< 10%` PASS), max RSS **`174.3 MB`** (`< 300 MB` PASS), **`0` dropped frames**.
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (`5872 KB`, 11 embedded images) and `Nuru-User-Manual-v2.pdf` (`5313 KB`).
- **Gaps:**
  - `docs/manual/images/*.jpg` were already captured today at `13:22` (commit `487dee2`) and were not re-shot since Slice `12.7` made no visual layout changes.

---

## 2026-12-29 — Slice 12.6: On-Device Vision Magic Mask & Magic Remover

- **Files:** `core-rs/src/{fx.rs,ffi/types.rs}`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{VisionMaskEngine,RenderParameters,MetalCompositorShaders,MetalFrameRenderer,NuruMetalVideoCompositor,VideoPlaybackEngine,VideoExporter}.swift`, `macos-app/Sources/NuruApp/{Phase12UI,ModularShellViews,PlayerScreen}.swift`, `macos-app/Tests/NuruPlayerTests/VisionMaskTests.swift`, `docs/manual/chapters/{03_creator,05_feature_reference}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- **Implemented:**
  - **Vision Magic Mask & Remover Engine (`VisionMaskEngine.swift`):** `@available(macOS 14.0, *)` Vision pipeline running `VNTrackObjectRequest` across frames for user-selected ROI boxes → `VNGenerateForegroundInstanceMaskRequest` selecting overlapping foreground instances (with graceful fallback when no foreground subject is found or on older runtimes), **2–3 frame temporal alpha smoothing** (`temporalSmoothMasks`) to suppress edge flicker, and atomic **full-range luma `.mp4` mask cache** under `~/Library/Application Support/Nuru/MagicMaskCache/<fnv64>_<size>_<mtime>_v1.mp4` (never writing sidecars into media folders). `MagicMaskCacheStore` decodes frames as `kCVPixelFormatType_420YpCbCr8BiPlanarFullRange` indexed by **source media time** (so `splitClip` & `slipClip` reuse the cache) using a bounded sequential + seek-backed `AVAssetReader` ring buffer. Added optional local `.mlpackage` / `.mlmodelc` slot under `~/Library/Application Support/Nuru/engines/magicmask/` (zero remote downloads).
  - **Zero-Copy Metal Compositor & Shaders (`MetalFrameRenderer.swift`, `MetalCompositorShaders.swift`, `NuruMetalVideoCompositor.swift`, `RenderParameters.swift`, `VideoPlaybackEngine.swift`, `VideoExporter.swift`):** Added `AiMaskModeKind` (`off`, `magicMask`, `magicRemover`) and `AiMaskSettings` (`mode`, `feather`, `invert`, `roiNorm`, `cacheKey`). Added `MetalFrameRenderer.bindLumaMaskTexture(from:)` binding plane 0 directly as `.r8Unorm` via `CVMetalTextureCache`. In `MetalCompositorShaders.swift`, added 9-tap spatial feathering + invert (`sample_ai_mask`), `magicMask` subject cutout, and `magicRemover` 12-direction × 10-ring neighborhood inpaint fill before premultiplication and LUT/grade passes. Exposed `ai_mask` on `ClipInfo` and `magic_mask` / `magic_remover` on `AiMaskMode` in `core-rs`.
  - **Creator / Cinema Pro UI & Essential Mode Invariant (`Phase12UI.swift`, `ModularShellViews.swift`, `PlayerScreen.swift`):** Added `Magic Mask & Remover` controls in Creator / Cinema Pro `Effects` inspector (Mode segmented picker, ROI Center/Full/XYWH controls, `Analyze Mask` with progress & cancel, `Feather` slider, `Invert Mask` toggle, `Clear` / `Clear All`, cache status, and local `.mlpackage` import slot). `Essential` mode stays completely untouched with zero AI mask UI or runtime overhead.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **130 passed, 0 failed** (`91` unit + `39` integration).
  - `./scripts/build-rust-macos.sh` → regenerated Swift bindings & `NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app` → `NuruPlayerTests` **159 tests** (`158` passed, `1` pre-existing skip, `0` failed, incl. `VisionMaskTests` **4/4**), `NuruCoreTests` **3/3** passed (**161 passed, 1 skipped, 0 failed**).
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` (`Nuru 0.5.1 (6)`).
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports; settled idle CPU **`0.0%`** across 5 samples (`< 2%`), peak RSS **`195.1 MB`** (`199808 KB`, settling at `127.2 MB`, `< 300 MB`).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (`5870 KB`) and `Nuru-User-Manual-v2.pdf` (`5253 KB`).
- **Gaps:**
  - Live GUI pointer clicks on the `Effects` inspector buttons (`Analyze Mask`, `Import .mlpackage…`) and inference with an external third-party `.mlpackage` segmentation bundle were verified via compilation, `VisionMaskTests`, and missing-model fallback checks rather than automated UI clicks or an external `.mlpackage` download.

---

## 2026-12-29 — Slice 12.5: 2-Pass Vision Stabilization & Hybrid Super Resolution

- **Files:** `core-rs/src/ffi/types.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{VisionStabilizer2Pass,SuperResolutionUpscaler,VideoStabilizer,RenderParameters,MetalFrameRenderer,MetalCompositorShaders,NuruMetalVideoCompositor,VideoPlaybackEngine,PlayerRenderView,VideoExporter}.swift`, `macos-app/Sources/NuruApp/{Phase12UI,ModularShellViews,PlayerScreen}.swift`, `macos-app/Tests/NuruPlayerTests/VisionStabAndUpscaleTests.swift`, `docs/manual/chapters/{03_creator,05_feature_reference}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- **Implemented:**
  - **2-Pass Vision Stabilization (`VisionStabilizer2Pass.swift`, `VideoStabilizer.swift`):** Pass 1 decodes source video scaled to `~640×360` along `source_time` and runs Vision `VNTranslationalImageRegistrationRequest` (with `VideoStabilizer.estimateShift` gradient fallback); Pass 2 applies zero-phase Gaussian trajectory smoothing (re-smoothable without re-decoding) and computes exact `maxDx`, `maxDy`, and `requiredZoom >= 1.0` auto-zoom border clamp so stabilized frames never expose black borders. Results cache under `~/Library/Application Support/Nuru/StabilizationCache/<fnv64>_<size>_<mtime>_v1.json` (never writing sidecars into user media directories) and index by source media time so split/slip edits reuse the existing cache across `NuruMetalVideoCompositor`, `VideoPlaybackEngine`, and `VideoExporter`.
  - **Hybrid Super Resolution (`SuperResolutionUpscaler.swift`, `RenderParameters.swift`, `MetalFrameRenderer.swift`, `MetalCompositorShaders.swift`):** Added `UpscaleMode` (`off`, `metalFx2x` **"Fast Spatial 2×"** via `MTLFXSpatialScaler` with pooled `.private` textures and Catmull-Rom bicubic shader fallback, and `coreMl2x` local `.mlpackage`/`.mlmodelc` slot under `~/Library/Application Support/Nuru/engines/upscale/` with zero network downloads and graceful fallback when absent). Integrated into compositor layer shading, `renderUpscaled`, and export.
  - **Creator / Cinema Pro UI & Essential Mode Invariant (`Phase12UI.swift`, `ModularShellViews.swift`, `PlayerScreen.swift`):** Added `2-Pass Vision Stab` analyze/re-analyze, smoothing slider, zoom/crop readout, progress/cancel, clear cache, and `Super Resolution` picker + `.mlpackage` import in Creator/Cinema Pro `Effects` inspector. Exposed `stabilization_cache_key` & `upscale_mode` on `ClipInfo` and preserved `Essential` mode untouched (`ModeEffectsKeeper.resolveAll` + `.essential` guard).
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **130 passed, 0 failed** (`91` unit + `39` integration).
  - `./scripts/build-rust-macos.sh` → regenerated Swift bindings & `NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app` → `NuruPlayerTests` **155 tests** (`154` passed, `1` pre-existing skip, `0` failed, incl. `VisionStabAndUpscaleTests` **3/3**), `NuruCoreTests` **3/3** passed (**157 passed, 1 skipped, 0 failed**).
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` (`Nuru 0.5.1 (6)`).
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports; settled idle CPU **`0.2%–1.7%`** (`< 2%`), RSS **`194.7 MB`** (`199408 KB`, `< 300 MB`).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (`5868 KB`) and `Nuru-User-Manual-v2.pdf` (`5225 KB`).
- **Gaps:**
  - Live GUI pointer interactions with the `Effects` inspector buttons (`Analyze 2-Pass`, `Import .mlpackage…`) inside a running window and inference with a real external `.mlpackage` Real-ESRGAN bundle were verified via compilation, `VisionStabAndUpscaleTests`, and missing-model fallback checks rather than automated UI clicks or an external third-party `.mlpackage` download.

---

## 2026-12-29 — Slice 12.3b: Offline Local Asset Library & Creative Overlays

- **Files:** `core-rs/src/ffi/types.rs`, `core-rs/tests/keyframes_and_layers.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{LocalAssetLibrary,OverlayCompositor,TitleRenderer,LocalAI}.swift`, `macos-app/Sources/NuruApp/{Phase12UI,LocalAIViews,ModularShellViews,PlayerScreen,PlayerTimelineView}.swift`, `macos-app/Tests/NuruPlayerTests/CreativeOverlaysTests.swift`, `docs/manual/chapters/{03_creator,05_feature_reference}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- **Implemented:**
  - **Offline Local Asset Library (`LocalAssetLibrary.swift`):** 100% offline catalog & scanner covering `LUTs` (linked to `LutLibrary`), `Transitions` (11 built-in GPU transitions + `.json` drop-ins), `Fonts` (curated CoreText fonts + `.ttf`/`.otf`/`.ttc` drop-ins), `Stickers` (12 procedural offline badge/SF-Symbol stickers rendered locally to transparent `CGImage`/`MTLTexture` + image drop-ins), `SFX` (8 deterministic 48 kHz mono 16-bit WAV effects generated locally under `AssetPacks/SFX/.builtin/` + audio drop-ins), and `MotionPresets` (7 keyframed curves + `.json` drop-ins) under `~/Library/Application Support/Nuru/AssetPacks/{LUTs,Transitions,Fonts,Stickers,SFX,MotionPresets}`.
  - **Creative Overlays (`OverlayCompositor.swift`, `core-rs/src/ffi/types.rs`):** Exposed `StickerInfo` & `HandwritingInfo` on `ClipInfo`; added progressive handwriting stroke rendering (`drawInSeconds` / `eraseOutSeconds`) with quantized 60-fps step LRU Metal texture cache, procedural/drop-in sticker compositing with center-origin transforms & `MotionPresetSpec` keyframe animation, and word-highlighted kinetic captions (`Highlight Pill`, `Underline Bar`, `Color Pop`, optional `Scale Pop`) cached per active word. `Essential` mode stays lightweight and completely untouched.
  - **Word-Level Timings (`LocalAI.swift`):** Hardened `SpeechCaptioner.whisperCppJSON` (`whisper-cli -ojf -ml 1 -sow`) for BPE/SentencePiece (`▁`) and punctuation token merging, silence-gap tightening, monotonic overlap repair, and deterministic proportional word-timing fallback when tokens lack valid timestamps.
  - **Creator / Cinema Pro UI (`Phase12UI.swift`, `LocalAIViews.swift`, `ModularShellViews.swift`, `PlayerScreen.swift`, `PlayerTimelineView.swift`):** Added `LocalAssetBrowserView` (search, category tabs, apply/add, Drop-In folder reveal), `HandwritingCanvasSheet` (`Canvas` + `DragGesture` stroke recorder, color/width/undo/erase/draw-in/erase-out), `StickerPickerSheet`, and `KineticCaptionStyleControls` in `LocalAISheet` & `Templates` sidebar.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **130 passed, 0 failed** (`91` unit + `39` integration, incl. `sticker_and_handwriting_clip_info_round_trips`).
  - `swift test --package-path macos-app` → `NuruPlayerTests` **152 tests** (`151` passed, `1` pre-existing skip, `0` failed, incl. `CreativeOverlaysTests` **4/4**), `NuruCoreTests` **3/3** passed (**154 passed, 1 skipped, 0 failed**).
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` (`Nuru 0.5.1 (6)`).
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports; settled idle CPU **`0.0–0.1%`** (`< 2%`), RSS **`155.0 MB`** (`158736 KB`, `< 300 MB`).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (`5866 KB`) and `Nuru-User-Manual-v2.pdf` (`5201 KB`).
- **Gaps:**
  - Live GUI clicks on `HandwritingCanvasSheet`, `StickerPickerSheet`, and `LocalAssetBrowserView` inside a running window were compile-verified and backed by `CreativeOverlaysTests` + Rust round-trip tests rather than automated UI pointer tests.
  - `whisper-cli -ojf` parsing and kinetic word highlighting were verified against synthetic BPE/collapsed-timestamp JSON fixtures rather than a live `whisper-cli` binary invocation on external speech audio.

---

## 2026-12-29 — Phase 13 Gate: Creator OS End-to-End Sign-Off & Manual Rebuild

- **Scope & Files:** Closed Phase 13 (`12.4`, `13.1`–`13.4`) and verified cross-repo Kioo `11.2`–`11.4` → Nuru data-only contracts (`kioo_session_v1.json`, `scene_plan_v1.json`, `.cube`, `.kioo_photo.json`, `design-tokens.json`). Updated `PLAN.md`, `STATUS_LOG.md`, recaptured `docs/manual/images/*.jpg`, and rebuilt `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`.
- **Verified (Automated Suites & Contract):**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **129 passed, 0 failed** (`91` unit + `38` integration).
  - `swift test --package-path macos-app` → `NuruPlayerTests` **148 tests** (`147` passed, `1` pre-existing skip, `0` failed) + `NuruCoreTests` **3/3 passed** (**150 passed, 1 skipped, 0 failed**).
  - `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`** (Kioo `18/18` + Nuru Rust `129/129` + Nuru Swift `150 passed, 1 skipped`).
- **Verified (Packaged App & Real S5II Media Livecheck):**
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` (`Nuru 0.5.1 (6)`, `23.71 s`).
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports.
  - Isolated `Nuru.app` command-bus livecheck (`-nuru.commandBusEnabled YES` on `105241_video_05.MP4` `3840×2560` 25 fps `yuv420p10le` 10-bit HEVC + `2026-12-19/Photos`):
    - **Idle CPU:** **`0.0%`** across 5 samples (`< 2%` PASS); RSS **`169.5–171.1 MB`** (`< 300 MB` PASS).
    - **Essential 4K Playback CPU (10 s):** **`5.9%–9.6%`**, median **`6.5%`**, mean **`7.15%`** (`< 10%` PASS), peak RSS **`157.0 MB`**, **`0` dropped frames**.
    - **Creator 4K Playback CPU (8 s):** `52.4%–90.1%`, median **`54.65%`**, mean **`58.77%`**, peak RSS **`173.4 MB`**, **`0` dropped frames**.
    - **Top-Right Cluster & Photo Studio:** `theme.set` (`warm_paper_light` ↔ `darkroom_film`), `workspace.set` (`social_vertical` → `photo_studio` preserving `active_video_workspace: "social_vertical"`, `photo_studio_open: true` → `youtube_16_9`), `photo.open` scanned **`235`** unique photos in `2026-12-19/Photos`, `photo.compare` enabled.
    - **Kioo LAN Ingest (`kioo.lan.start`, port `49200`, `bonjour: true`):** `POST /kioo/session` carrying Kioo `11.2` (`scene_plan_v1`, `VO_LATER`), `11.3` (`voice_studio_preset: "deep_podcast"`), and `11.4` (`gallery_items` with `captured_tz_offset`, `color_label`, `custom_label`) returned `200 OK` (`takes: 1, gallery_items: 1`), `received_count: 1`, `latest_session_exists: true`.
    - **Arabic (`ar`) RTL Startup (`-nuru.languageCode ar`):** `effective_language: "ar"`, `is_rtl: true`, `has_media: true`, `dropped_frames: 0`, idle CPU **`0.0%`**, RSS **`180.2 MB`** (`< 300 MB` PASS).
    - **Crash Reports:** **0** new `Nuru-*.ips` files in `~/Library/Logs/DiagnosticReports/`.
  - **4K Export Benchmark (`nuru-bench` release on `105241_video_05.MP4`, `--export h264 --grade --crop 1.7777777777777777 --audio-mix`):** `3840×2160`, `59.52 s`, `1,488` frames, AAC stereo 48 kHz, zero watermark → **`26.93 s` (`2.21× realtime`, `> 1.5×` PASS)**, `266.2 MB`, `ffprobe` verified `h264,High,3840,2160,yuv420p,1488`.
- **Verified (Manual & Screenshots):**
  - `python3 docs/manual/scripts/capture_screenshots.py` recaptured all **7** real-media screenshots (`01-quickstart-darkroom.jpg`..`07-photo-studio-warm-paper.jpg`, `236–452 KB`, verified visually in `Darkroom Film` & `Warm Paper Light` showing Slice 13.4's top-right Video/Photo + Film/Paper cluster).
  - `python3 docs/manual/scripts/build_manual.py` rebuilt `docs/manual/build/Nuru-User-Manual-v2.html` (`5861 KB`, 11 embedded images) and `docs/manual/build/Nuru-User-Manual-v2.pdf` (`5098 KB`, **53 pages** A4).
- **Gaps:**
  - Live S22+ + S5II + SCORP-C2 wireless/USB hardware session was not active during this macOS-only gate pass; Kioo `11.2`–`11.4` LAN handoff was exercised via authenticated `POST /kioo/session`, while physical S5II/SCORP-C2 rig closeout stays tracked in `lumix_monitor` Phase 11.
  - The `< 10%` 4K playback CPU gate is met in `Essential` compact playback (`6.5%` median); `Creator` mode (`1/2` preview + filmstrips + waveforms + 15 Hz scope worker) runs at `54.65%` median of one core with `0` dropped frames.
  - Opening `.fcpxml`/CapCut outputs in external NLEs and interactive pointer clicks on Photo Studio pinch/density controls rely on `DirectorModeTests` / `KiooGalleryIngestTests` / `ShellToolbarTests` rather than manual GUI automation.

---

## 2026-12-29 — Slice 13.4: Top-Right Photo/Video + Theme Cluster & Gallery UX Polish

- Files: `macos-app/Sources/NuruPlayer/{WorkspaceConfig,PhotoStudio}.swift`, `macos-app/Sources/NuruPlayer/Resources/Localizable.xcstrings`, `macos-app/Sources/NuruApp/{ModularShellViews,PlayerScreen,NuruApp,PhotoStudioView,OrganizerViews}.swift`, `macos-app/Tests/NuruPlayerTests/ShellToolbarTests.swift`, `docs/manual/chapters/{01_quickstart,03_creator}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - **Top-Right Photo/Video + Theme Cluster (`WorkspaceConfig`, `ModularShellViews`, `PlayerScreen`, `NuruApp`)**: Added a compact **Video / Photo** mode pill right beside the **Film / Paper** theme quick-toggle in the top-right toolbar cluster (with `"Video"` localized across all 26 Lumix S5II locales in `Localizable.xcstrings`). Kept the center workspace switcher strictly on the 3 video aspect presets (`NuruWorkspacePreset.videoPresets`: `YouTube 16:9`, `Social 9:16·4:5`, `Open Gate 3:2`), eliminating duplicate Photo buttons. `ShellLayoutPreferences` tracks `lastVideoWorkspace` (with backward-compatible `init(from:)`) so toggling `Photo` opens Photo Studio (`showPhotoStudio = true`) and toggling `Video` or closing Photo Studio restores the active video workspace cleanly. `Essential` mode remains light and untouched.
  - **Gallery Pinch-to-Zoom & Density Controls (`PhotoStudio.swift`, `PhotoStudioView.swift`, `OrganizerViews.swift`)**: Added shared `GalleryGridDensity` (`2..6` column clamping, `MagnificationGesture` pinch math, and `[40, 160]` tile sizing). Photo Studio grid and Media Pool Organizer (new List / Gallery toggle) both expose a `2..6` column density slider + `−`/`+` steppers and smooth pinch-to-zoom (`MagnificationGesture`), with flexible aspect-square thumbnail tiles (`PhotoThumbnailCache` for photos and bounded `ThumbnailCache` for videos).
  - **Photo Studio A/B Quick Compare Polish (`PhotoStudio.swift`, `PhotoStudioView.swift`)**: Added non-destructive `PhotoABCompareState` (`1`-tap `A/B` toggle or `\` key, plus press-and-hold eye peek for Original vs Graded without mutating stored `PhotoRecipe` values) and extended side-by-side `Compare` to compare `A · ORIGINAL` vs `B · GRADED` when only one photo is visible.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **129 passed, 0 failed** (`91` unit + `38` integration).
  - `swift test --package-path macos-app` → `NuruPlayerTests` **148 tests** (`147` passed, `1` pre-existing skip, `0` failed, incl. `ShellToolbarTests` **3/3**), `NuruCoreTests` **3/3** passed (**150 passed, 1 skipped, 0 failed**). Note: an earlier run under parallel system load hit transient wall-clock misses in `EditStressTests`/`FxOverlayTests`; the clean rerun passed all tests (`0` failures).
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` cleanly.
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → `Nuru 0.5.1 (6)` codesign verified, stayed alive 6 s, diagnostics log written, zero crash reports.
  - Isolated live command-bus check on `105241_video_05.MP4` + `2026-12-19/Photos` (`235` stills): verified `theme.set` (`warm_paper_light` ↔ `darkroom_film`), `workspace.set` (`social_vertical` → `photo_studio` preserving `active_video_workspace: "social_vertical"` → `youtube_16_9`), `photo.open` (`sheet_open: true`), `photo.compare`, `dropped_frames: 0`, settled idle CPU **`0.0%`** (`< 2%`), RSS **`220.9 MB`** (`226208 KB`, `< 300 MB`).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.{html,pdf}`.
- Gaps: Physical trackpad pinch gestures and interactive mouse clicks on the `PhotoStudioSheet` / `OrganizerBrowser` controls were compile-verified and backed by `ShellToolbarTests` + command-bus checks rather than automated UI clicks.

---

## 2026-12-29 — Slice 13.3: All 26 Lumix S5II Languages Localization (`.xcstrings`) & RTL Support

- Files: `macos-app/Package.swift`, `macos-app/Sources/NuruPlayer/Resources/Localizable.xcstrings`, `macos-app/Sources/NuruPlayer/{NuruLocalization,NuruTheme,WorkspaceConfig}.swift`, `macos-app/Sources/NuruApp/{NuruApp,PlayerScreen,ModularShellViews,PlayerTimelineView,KiooSheet,VoiceStudioView,PhotoStudioView,KeymapSheet,NuruOnboardingView,QuickGuideView,UtilityWindows}.swift`, `macos-app/Tests/NuruPlayerTests/LocalizationTests.swift`, `scripts/package-app.sh`, `docs/manual/chapters/05_feature_reference.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - **SwiftPM String Catalog (`Bundle.module`)**: Added `defaultLocalization: "en"` and `resources: [.process("Resources")]` in `macos-app/Package.swift`, plus `Localizable.xcstrings` (`96` core NLE & Creator OS keys × all **26 Lumix S5II UI languages**: `en`, `sw`, `de`, `fr`, `es`, `it`, `pt`, `nl`, `sv`, `da`, `fi`, `no`, `pl`, `cs`, `hu`, `ro`, `tr`, `el`, `ru`, `uk`, `ja`, `zh-Hans`, `zh-Hant`, `ko`, `th`, `ar`).
  - **Localization & RTL Engine (`NuruLocalization.swift`)**: `NuruL10n` resolves `Bundle.module` `.lproj` strings across all 26 codes (mapping `no` → compiled `nb.lproj`, `zh-Hans`/`zh-Hant` script tags, etc.) and provides `.rightToLeft` layout direction for Arabic (`ar`) and `.leftToRight` for all LTR locales. `NuruLanguageSettings` persists `"nuru.languageCode"` (`"system"` or any of the 26 codes) in `UserDefaults`.
  - **In-App Language Switcher & UI Wiring**: Wired `NuruApp` (`NuruCommands` `Language` submenu + `Window` locale/RTL environments), `PlayerScreen` (`languageSettings` + `ui.state` / `language.set` bus command + sheet environments), `ModularShellViews` (`Preferences & Tools → Language` submenu, header, rails, sidebars, inspectors, export popover, details bar), `PlayerTimelineView`, `KiooSheet`, `VoiceStudioView`, `PhotoStudioView`, `KeymapSheet`, `NuruOnboardingView`, `QuickGuideView`, and `UtilityWindows` (`Essential` mode stays lightweight with zero extra timers/allocations).
  - **Release App Packaging (`scripts/package-app.sh`)**: Copies compiled SwiftPM resource bundle (`Nuru_NuruPlayer.bundle`, dereferencing symlinks with `cp -RL`) into `Nuru.app/Contents/Resources/` with all 26 `.lproj` bundles intact and ad-hoc deep codesign clean.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **129 passed, 0 failed** (`91` unit + `38` integration).
  - `swift test --package-path macos-app` → `NuruPlayerTests` **145 tests** (`144` passed, `1` pre-existing skip, `0` failed, incl. `LocalizationTests` **4/4**), `NuruCoreTests` **3/3** passed (**147 passed, 1 skipped, 0 failed**).
  - `./scripts/package-app.sh` → built `macos-app/build/Nuru.app` containing `Contents/Resources/Nuru_NuruPlayer.bundle/Contents/Resources/{ar,cs,da,de,el,en,es,fi,fr,hu,it,ja,ko,nb,nl,pl,pt,ro,ru,sv,sw,th,tr,uk,zh-Hans,zh-Hant}.lproj`.
  - `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → `Nuru 0.5.1 (6)` codesign verified, launched with real 4K S5II clip, stayed alive 6 s, diagnostics log written, zero crash reports.
  - Isolated live `ar` (RTL) launch (`-nuru.languageCode ar -nuru.commandBusEnabled YES` on `105241_video_05.MP4`): `ui.state` confirmed `"effective_language":"ar"`, `"is_rtl":true`, `"has_media":true`, `"dropped_frames":0`; settled idle CPU **`0.0%`** (`< 2%`), RSS **`166.3 MB`** (`170336 KB`, `< 300 MB`).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (5206 KB) + `Nuru-User-Manual-v2.pdf` (4772 KB).
  - `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`** (Kioo 18/18 + Nuru Rust 129 + Swift 148).
- Gaps: Automated UI screenshot/pixel inspection of mirrored RTL widgets inside the live `ar` window was not run manually; automated tests verify `Localizable.xcstrings`, `Bundle.module` resolution across all 26 codes, `.rightToLeft` layout direction, and live `Nuru.app` `ar` RTL startup.

---

## 2026-12-29 — Slice 13.2: Full Kioo Gallery & Proxy Bulk Ingest, Zero-Watermark Guard & Pinned Film Looks

- Files: `core-rs/src/kioo_import.rs`, `core-rs/src/ffi/media.rs`, `core-rs/tests/kioo.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{KiooHandoff,KiooLanServer,MediaPoolOrganizer,NuruTheme,PhotoStudio,VideoExporter,LutLibrary}.swift`, `macos-app/Sources/NuruApp/{KiooSheet,PlayerKiooActions,MediaOrganizerModel,OrganizerViews,PhotoStudioView,ModularShellViews,PlayerScreen}.swift`, `macos-app/Tests/NuruPlayerTests/KiooGalleryIngestTests.swift`, `docs/manual/chapters/05_feature_reference.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - **Rust `core-rs`**: `kioo_import.rs` adds `KiooLocation` and additive `KiooGalleryItem` (`file_name`, `relative_path`, `proxy_path`, `media_type`, `captured_at`, `captured_tz_offset`, `location`, `rating`, `color_tag`, `custom_label`, `look_recipe`, `voice_note_file`, `voice_studio_preset`, all `#[serde(default)]` + camelCase aliases, inheriting session TZ/location defaults) and `gallery_items` / `gallery_item_count` on `KiooSession`; `ffi/media.rs` exposes `KiooLocationInfo`, `KiooGalleryItemInfo`, `gallery_items`, `look_recipes`, `captured_tz_offset`, and `location` on `KiooSessionInfo`.
  - **Bulk Gallery/Proxy/TZ/GPS Ingest & 1-Click Relink**: `KiooHandoff.swift` adds `KiooGalleryIngester` (safe path resolution, ISO-8601 + `captured_tz_offset` instant parsing, `location` GPS mapping, `NuruClipColorTag.fromKioo`, `look_recipe` → `PhotoRecipe` `.cube`/grade resolution, `voice_note_file` & `voice_studio_preset` recording into `MediaTagStore` & `PhotoStore`) and `KiooProxyRelinker.relinkGallery(...)` (1-click proxy → S5II original relink across both photo and video proxies while preserving all ingested metadata). Wired into `KiooLanServer` (`"gallery_items"` in `POST /kioo/session` response), `MediaOrganizerModel`, `OrganizerViews`, `PhotoStudioView`, `KiooSheet`, and `PlayerKiooActions`.
  - **Zero-Watermark Guard**: Audited `PhotoStudio.swift`, `VideoExporter.swift`, `OverlayCompositor.swift`, `DirectorExport.swift`, and `PhotoStudioView.swift` — confirmed zero forced/default `"KIOO"` or `"Nuru"` stamps across video, Photo Studio batch, carousel, and optional EXIF border exports (`PhotoStudioExport.hasDefaultWatermark == false`, `ExportRenderSettings.hasDefaultWatermark == false`, `PhotoRecipe.borderFrame == false`).
  - **Pinned Film Looks**: `LutLibrary.swift` adds seed-once pinning (`nuru.pinnedLuts` / `nuru.pinnedLutsSeeded`) matching favorite film looks (*Warm 200*, *Gold 200*, *Chrome*, *Fold* and aliases `warm400`, `gold200`, `Kodak Gold 200`, `Classic Chrome`, `Kilifi Faded`, `Warm`) into a top `Pinned` group in `ModularShellViews` (`lutsInspectorContent`) and `PhotoStudioView` LUT picker with star-button pin/unpin persistence that respects explicit unpin-all.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **129 passed, 0 failed** (`91` unit + `38` integration incl. `kioo` **10/10**).
  - `./scripts/build-rust-macos.sh` → regenerated Swift bindings + `NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app` → `NuruPlayerTests` **141 tests** (`140` passed, `1` pre-existing skip, `0` failed, incl. `KiooGalleryIngestTests` **3/3**), `NuruCoreTests` **3/3** passed (**143 passed, 1 skipped, 0 failed**).
  - `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`** (Kioo 18/18 + Nuru Rust 129 + Swift 144).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (5205 KB) + `Nuru-User-Manual-v2.pdf` (4742 KB).
  - `./scripts/package-app.sh` + `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → `Nuru 0.5.1 (6)` launched with real 4K S5II media, stayed alive 6 s, diagnostics log written, zero crash reports; settled idle CPU **`0.0%`** (`< 2%`), RSS **`178.2 MB`** (`182464 KB`, `< 300 MB`).
- Gaps: Interactive GUI clicks on the `KiooSheet` gallery/relink buttons and LUT star pins inside the running `Nuru.app` window were compile-verified and backed by `KiooGalleryIngestTests` rather than automated UI clicks.

---

## 2026-12-29 — Slice 13.1: Director Mode (`scene_plan_v1`) Auto-Assembly, VO-Marker Narration & Universal NLE Export

- Files: `core-rs/src/kioo_import.rs`, `core-rs/src/ffi/media.rs`, `core-rs/tests/kioo.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{DirectorExport,VoiceRecorder}.swift`, `macos-app/Sources/NuruApp/{KiooSheet,PlayerKiooActions,ModularShellViews,Phase12UI,PlayerScreen}.swift`, `macos-app/Tests/NuruPlayerTests/DirectorModeTests.swift`, `docs/manual/chapters/{03_creator,05_feature_reference}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - **Rust `core-rs`**: `kioo_import.rs` adds polymorphic `deserialize_scene_id` (accepting JSON integer or string), `KiooScenePlan` / `KiooScenePlanItem` (`parse_scene_plan_str` / `parse_scene_plan_file`), additive `scene_plan_v1` on `KiooSession`, `scene_id` / `take_label` / `voiceover_cue` on `KiooTake`, and `build_director_cut` (also used automatically by `build_rough_cut` when `scene_plan_v1` is present) grouping/sorting takes in planned scene order (`CIRCLE`, or best `KEEP` fallback per scene), honoring `Scene N - T1/T2/T3` labels, carrying `voice_studio_preset`, and emitting `[VO_LATER]` timeline `Bookmark`s (`vo_markers_added`). `ffi/media.rs` exports `KiooScenePlanInfo`, `KiooScenePlanItemInfo`, `parse_scene_plan`, extended `KiooTakeInfo`/`KiooSessionInfo`/`KiooRoughCutInfo`, and `ProjectHandle::import_kioo_director_cut`.
  - **Swift `NuruPlayer` + `NuruApp`**:
    - `DirectorExport.swift`: valid FCPXML 1.10 exporter (`<!DOCTYPE fcpxml>`, `<fcpxml version="1.10">`, `<media-rep kind="original-media">`, `<event><project><sequence><spine><asset-clip><marker>` with rational `"<num>/<den>s"` times and zero spaces before `s`, plus optional `OK`/`KEEP`/`BAD` bin events) and CapCut ordered scene-folder exporter (`01_<Slug>_T02_CIRCLE.<ext>` via zero-copy APFS `MediaPoolOrganizer.cloneFile` + sequential `<Project>_cues.srt`, handling missing media cleanly).
    - `VoiceRecorder.swift` + `NuruApp`: `VoiceoverMarker` / `voMarkers(from:)` / `nextVOMarker` / `previousVOMarker` helpers, cyan mic bookmarks on the timeline ruler, `Prev VO` / `Next VO` jump buttons + active cue readout in the Audio sidebar, 1-click `Enhance Voice (12.4)` on recorded/selected `Narration` clips, and `Build Director Cut`, `FCPXML…`, and `CapCut + .srt…` export triggers in `KiooSheet`, Export popover, and Export inspector (Creator/Cinema Pro; Essential untouched).
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **128 passed, 0 failed** (`91` unit + `37` integration incl. `kioo` **9/9**).
  - `./scripts/build-rust-macos.sh` → regenerated Swift bindings + `NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app` → `NuruPlayerTests` **138 tests** (`137` passed, `1` pre-existing skip, `0` failed, incl. `DirectorModeTests` **3/3** and `KiooHandoffTests` **2/2**), `NuruCoreTests` **3/3** passed (**140 passed, 1 skipped, 0 failed**).
  - `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`** (Kioo 18/18 + Nuru Rust 128 + Swift 141).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (5204 KB) + `Nuru-User-Manual-v2.pdf` (4721 KB).
  - `./scripts/package-app.sh` + `./scripts/smoke-installed.sh macos-app/build/Nuru.app "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19/Videos/02_1017-1052/105241_video_05.MP4"` → `Nuru 0.5.1 (6)` launched with real 4K S5II media, stayed alive 6 s, diagnostics log written, zero crash reports; settled idle CPU **`0.0%`** (`< 2%`), RSS **`177.9 MB`** (`182160 KB`, `< 300 MB`).
- Gaps: Interactive GUI clicks on the new `KiooSheet` / Audio sidebar VO buttons and opening the `.fcpxml` / CapCut folder inside Final Cut Pro / DaVinci Resolve / CapCut were not run manually; FCPXML schema/DTD hierarchy and CapCut folder + `.srt` outputs were verified via `XMLDocument` XPath and automated `DirectorModeTests`.

---

## 2026-12-29 — Slice 12.4: Studio Audio + Offline Podcast/Voiceover Studio

- Files: `core-rs/src/{speech_cleanup,lib,fx,kioo_import}.rs`, `core-rs/src/ffi/{types,media}.rs`, `core-rs/tests/audio_fx.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{VoiceStudioProcessor,AudioEngineMixer}.swift`, `macos-app/Sources/NuruApp/{VoiceStudioView,ModularShellViews,PlayerScreen,PlayerKiooActions,PlayerSessionActions}.swift`, `macos-app/Tests/NuruPlayerTests/VoiceStudioTests.swift`, `docs/manual/chapters/{03_creator,05_feature_reference}.md`, `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - **Rust `core-rs`**: new `speech_cleanup.rs` (pure-Rust `rustfft` STFT MMSE/Wiener noise-floor reduction + late-reflection spectral de-reverb + 48 kHz WAV I/O, never mutating originals); `fx.rs` extended `VoicePreset` with all 9 canonical `voice_studio_preset` snake_case keys (`none`, `clean_voiceover`, `deep_podcast`, `warm_documentary`, `radio_punch`, `indoor_echo_fix`, `telephone`, `megaphone`, `cinematic_reverb`) alongside legacy variants; `kioo_import.rs` additive `voice_studio_preset` parsing on `KiooSession`/`KiooTake` + auto-apply in `build_rough_cut`; `ffi/{types,media}.rs` `clean_speech_wav(...)`, `ClipInfo` studio audio fields (`audio_pan`, `reverb_preset`, `voice_preset`, `spatial_3d`), and `KiooSessionInfo`/`KiooTakeInfo.voice_studio_preset`.
  - **Swift `NuruPlayer` + `NuruApp`**:
    - `VoiceStudioProcessor.swift`: Stage 1 checks optional external DeepFilterNet binary (`Application Support/Nuru/engines/deepfilternet/` or `PATH`) first and falls back to `NuruCore.cleanSpeechWav(...)` cached under `Application Support/Nuru/VoiceCleanup/<hash>_<size>_<mtime>_v1.wav`; Stage 2 `AVAudioEngine` DSP Rack (80 Hz HPF, 110–180 Hz warmth, subtle pitch polish, 3–4 kHz presence lift, 6–8 kHz de-esser, Apple `DynamicsProcessor` compressor, `-14/-16 LUFS` targeting, `@available(macOS 13.0, *)` `AUSoundIsolation` live toggle + PDC latency check).
    - `AudioEngineMixer.swift`: per-buffer ramped `volumeEnvelope` & `panEnvelope` (zero zipper noise, live streaming double-buffered `EnvelopeFeeder` + offline `renderMixToFile` parity), separated `AVAudioUnitTimePitch` (speed-ramp pitch lock `pitch = 0` vs voice-changer pitch shift), `AVAudioUnitReverb`, stereo→mono `AVAudioMixerNode` downmix into `AVAudioEnvironmentNode` (`AudioSpatial3D`), hybrid CoreML vocal separator slot (`engines/vocals/`) with mid-side fallback, and Stage 1 `cleanedAudioURL` routing across live playback, scrub preview, and `VideoExporter`.
    - `VoiceStudioView.swift` + `ModularShellViews.swift` + `PlayerScreen.swift` + `PlayerKiooActions.swift`: Voice Studio inspector controls in Creator/Cinema Pro (Essential untouched) + automatic `voice_studio_preset` application & Stage 1 cleanup on Kioo session rough-cut ingest.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **126 passed, 0 failed** (`91` unit incl. `speech_cleanup::tests::clean_speech_improves_snr_and_preserves_wav_roundtrip` + `35` integration incl. `audio_fx` 5/5).
  - `./scripts/build-rust-macos.sh` → regenerated Swift bindings + `NuruCoreFFI.xcframework`.
  - `swift test --package-path macos-app` → `NuruPlayerTests` **135 tests** (`134` passed, `1` pre-existing skip, `0` failed, incl. `VoiceStudioTests` **5/5**), `NuruCoreTests` **3/3** passed (**137 passed, 1 skipped, 0 failed**).
  - `./scripts/verify-handoff.sh` → **`HANDOFF CONTRACT OK`** (Kioo 18/18 + Nuru Rust 126 + Swift 138).
  - `python3 docs/manual/scripts/build_manual.py` → rebuilt `Nuru-User-Manual-v2.html` (5202 KB) + `Nuru-User-Manual-v2.pdf` (4688 KB).
  - `./scripts/package-app.sh` + `./scripts/smoke-installed.sh macos-app/build/Nuru.app test-media/synthetic/S5II_1080p_10bit_422.MOV` → `Nuru 0.5.1 (6)` launched, diagnostics log written, stayed alive 6 s, zero crash reports; settled idle CPU **`0.0%–1.8%`** (`< 2%`), RSS **`188–203 MB`** (`< 300 MB`).
- Gaps: External DeepFilterNet binary and external `.mlpackage` vocal separation model paths were not exercised against third-party binaries/models (built-in pure-Rust STFT and mid-side spectral fallback ran and passed); interactive GUI button clicks in the Voice Studio sidebar were compile-verified and backed by unit/integration tests rather than automated UI clicks.

---

## 2026-12-27 — Slice 12.2: Hybrid Zero-Copy Metal Multi-Layer Compositor, 24 Blend Modes, Chroma Key, Capture Frame & Reverse Cache

- Files: `core-rs/src/ffi/media.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `macos-app/Sources/NuruPlayer/{RenderParameters,MetalFrameRenderer,MetalCompositorShaders,ReversePlaybackCache,NuruMetalVideoCompositor,VideoPlaybackEngine,PlayerRenderView,VideoExporter}.swift`, `macos-app/Tests/NuruPlayerTests/{MetalCompositorTests,SpeedPackTests}.swift`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented:
  - Additive Rust parity oracles (`ExtendedGradeSettings`, `grade_reference_extended`, `chroma_key_reference`) in `core-rs/src/ffi/media.rs`, XCFramework rebuilt.
  - Extended `GradeSettings` (`vibrance`, `hue`, `lift`, `gamma`, `gain`, `style`, `styleAmount`, backward-compatible `init(from:)`), `ChromaKeySettings`, `ShapeMaskKind`/`ShapeMaskSettings` (9 SDFs), `BlendModeKind` (24 modes), `RegionEffectKind` (7 effects), `TransitionEffectKind` (11 transitions), `CompositorLayerFrame`, `CompositorRegionEffect`, `CompositorTransitionFrame`, and rotated `OverlayLayer`.
  - ONE shared `MTLLibrary` combining V1 fast-path shaders and `MetalCompositorShaders.swift`; extended `GradeUniforms`/`grade_color()`, `64RGBAHalf` binding, pooled `.rgba16Float` ping-pong targets (`CompositorTexturePool` + `purgeCompositorPool()`), strict pass order (Decode & Desqueeze → Stab → Tunable YCbCr Chroma Key + spill + Shape/AI Masks → Premultiply → Per-Layer 3D LUT/Grade → 24 Blend Modes → Region FX → Post-Grade Overlays → BT.709 color tags), and direct Metal `captureFramePNG(...)` (strips `referenceWipe`).
  - `ReversePlaybackCache`: GOP-chunk LRU decoder (`AVAssetReader`, Metal-compatible IOSurface buffers, `alwaysCopiesSampleData = false`) with background async prefetch of `chunkIndex - 1`.
  - `NuruMetalVideoCompositor` (`AVVideoCompositing`, Swift 6 SDK `Sendable` attributes, serial queue + atomic `cancelGeneration` cancellation, `autoreleasepool`) wired into `VideoPlaybackEngine` (with A/B overlapping track allocation for inline transitions, strict occlusion culling, `isUsingMetalCompositor` no-double-grade guard in `PlayerRenderView`) and `VideoExporter` (`AVAssetReaderVideoCompositionOutput` at `codec.targetPixelFormat`).
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **122 passed, 0 failed**; `./scripts/build-rust-macos.sh` succeeded cleanly.
  - `swift test --package-path macos-app` → full run **122/126 `NuruPlayerTests` + 3/3 `NuruCoreTests`** (only failure was `SpeedPackTests.layerCounts` inspecting `AVVideoCompositionInstruction` instead of `NuruVideoCompositionInstruction`, fixed); targeted rerun `--filter "SpeedPackTests|MetalCompositorTests"` → **14 passed, 0 failed** (all 10 `MetalCompositorTests` + all 4 `SpeedPackTests`). Total: **129 Swift tests passing** (`126` `NuruPlayerTests` + `3` `NuruCoreTests`).
  - Measured parity & perf inside `swift test`: V1 fast-path vs compositor parity `< 0.005` (BGRA & `x420`), `Grade parity: max error 0.0031`, `Stacked export: 10.72x realtime`, `LUT+desqueeze+title+PiP playback: 6.92ms avg, dropped=0`, `Desqueeze: 3.40ms avg, dropped=0`.
- Gaps: Live GUI / real 4K S5II multi-layer CPU & RSS soak deferred to Slice `12.7`; `NuruApp` UI controls for new Slice 12.2 capabilities come in Slices `12.3a`/`12.3b`.

---

## 2026-12-27 — Slice 12.1: Pure Rust Layer Graph, 120,000-tick Keyframes, RenderPlan, Dynamic Lanes & Undo Coalescing

- Files: `core-rs/src/{keyframes,render_plan,lib,fx,grade,project,edit,history}.rs`, `core-rs/src/ffi/{types,mod}.rs`, `core-rs/tests/keyframes_and_layers.rs`, regenerated `macos-app/Sources/NuruCore/Generated` & `macos-app/Frameworks/NuruCoreFFI.xcframework`, `PLAN.md`, `STATUS_LOG.md`.
- Implemented all locked Slice 12.1 amendments (zero OS deps, zero pixels/audio across UniFFI, 100% `.pfilm` v1.0 read compatibility):
  - `keyframes.rs`: exact `TICKS_PER_SECOND = 120_000` (`TimeTicks = i64`, exact 5005/4004/2002/5000/4000/2000 ticks/frame), 8 `Easing` presets incl. cubic-bezier solver (Newton-Raphson + bisection fallback), 12 `KeyframeChannel`s, `KeyframeTrack::{evaluate, upsert, remove_near, slice, shift}`.
  - `fx.rs`: locked center-origin normalized coordinate contract; 24 `BlendMode`s, 9 `ShapeMaskKind`s + `ShapeMask`, `PanZoom`, 7 `LayerEffectKind`s, `SpatialAudio3D`, `ReverbPreset`, `VoicePreset`, `UpscaleMode`, source-time `AiMaskSpec`, expanded 11 `TransitionKind`s, `#[serde(default)]` `ClipFx` extensions.
  - `grade.rs`: extended `GradeParams` (`vibrance`, `hue`, `lift`, `gamma`, `gain`, all `#[serde(default)]` and neutral-exact).
  - `project.rs`: `SCHEMA_MINOR_VERSION = 1`, `Bookmark`s on tick grid, `ClipKind::{Sticker, Handwriting, EffectLayer}`, `Cinema 2.35:1 Anamorphic` shape, dynamic `track_refs()` / `add_overlay_lane()` / `add_audio_lane()` (no artificial 5/8 cap).
  - `render_plan.rs`: `evaluate_frame(&Project, TimeTicks)` separating `BaseOrOverlayMedia` / `RegionEffect` (flattened composite beneath it) / `PostGradeOverlay` (`Title`/`Sticker`/`Handwriting`), strict occlusion culling (all 8 predicates + inline overlap guard), `needs_metal_compositor` fast-path gate, evaluated audio envelopes/pan/3D/presets.
  - `edit.rs` & `history.rs`: dynamic-track scoping across all edits, keyframe/PanZoom slicing in `piece()` & shifting in `trim_start()` (preserving source-time `ai_mask` & `stabilization_cache_key`), `slip_clip`, `set_keyframe`/`remove_keyframe`/`clear_keyframe_channel`, `set_layer_transform`, `set_blend_mode`, `set_chroma_key`, `set_shape_mask`, `set_pan_zoom`, `set_clip_reversed`, `set_clip_ai_mask`, `set_clip_stabilization_cache`, `set_clip_upscale_mode`, `insert_freeze_frame`, bookmark ops, and `History::{begin_transaction, end_transaction, cancel_transaction}` undo coalescing.
  - `ffi/{types,mod}.rs`: additive UniFFI control-plane records & `ProjectHandle` methods (`evaluate_frame`, undo groups, keyframes, masks, chroma key, blend, PanZoom, slip, reverse, AI mask/stab/upscale keys, studio audio, sticker/handwriting/effect layer, freeze frame, bookmarks, aspect presets); switched all `TrackSlot` lookups to `to_ref_in(p)` so out-of-range lanes return `NuruError` cleanly.
- **Verified:**
  - `cargo test --manifest-path core-rs/Cargo.toml` → **122 passed, 0 failed** (`89` unit + `3` `audio_fx` + `5` `audit_regressions` + `1` `clip_audio_state` + `1` `golden_edit` + `3` `groups` + `8` `keyframes_and_layers` + `7` `kioo` + `2` `local_ai` + `3` `multitrack_and_shortcuts`).
  - `evaluate_frame(6 keyframed layers)`: **`1.35 µs` avg (release)** / **`10.25 µs` avg (debug)** — well under `50 µs` budget.
  - `./scripts/build-rust-macos.sh` → succeeded cleanly (Swift bindings + `NuruCoreFFI.xcframework` regenerated).
  - `swift test --package-path macos-app` → **119 passed, 0 failed** (`116` `NuruPlayerTests` + `3` `NuruCoreTests`; two tight timing tests brushed limits on cold compile — `17.28 ms` vs `16.0 ms` scrub and `10.003 ms` vs `10.0 ms` GPU — and both passed cleanly on warm rerun: `scrubAvg=11.75 ms`, `renderAvg=6.21 ms`, `dropped=0`).
- Gaps: Metal multi-layer compositor (`12.2`), UI controls (`12.3a`/`12.3b`), studio audio DSP (`12.4`), Vision stab/upscale (`12.5`), and Vision cutout/mask (`12.6`) are queued next; no packaged `Nuru.app` rebuild or GUI livecheck run for Slice 12.1 (pure Rust + UniFFI control plane only).

---

## 2026-12-27 — Phase 12.0: Roadmap Sync & Pre-Phase-12 Baseline Freeze

- Pre-Phase-12 verified baseline (from Phase 11 gate + stabilization persistence `18ca192`):
  - Idle CPU: **0.0%** (`< 2%`), V1 4K 10-bit S5II playback CPU: **4.95–6.90%** (median **5.94%**, mean **5.55%**, `< 10%`), peak RSS: **214.6 MB** (`< 300 MB`), **0 dropped frames** (21,799 rendered), 4K export: **2.23× realtime** (3,912 frames in 70.28 s).
  - Pre-12.1 test counts: `cargo test` **138 passed**, `swift test` **119 passed** (`116` `NuruPlayerTests` + `3` `NuruCoreTests`, incl. stabilization persistence tests added after the Phase 11 gate's `105` Swift count).
- Verified facts locked before Slice 12.1:
  - (a) `core-rs/src/project.rs` uses `f64` seconds snapped to `Canvas { fps_num, fps_den }`; Slice 12.1 adds exact integer `TICKS_PER_SECOND = 120_000` (`TimeTicks = i64`) for keyframes, bookmarks, inline transition progress, and cut/trim/slip arithmetic while preserving `.pfilm` backward compatibility.
  - (b) `LocalAI.swift`: `faster-whisper` already emits word-level timestamps (`word_timestamps=True`); `whisper.cpp` (`whisper-cli`) parses segment-level lines only and will be upgraded in Slice 12.3b before kinetic captions.
  - (c) Minimum macOS target: **`macOS 14.0`** (`macos-app/Package.swift`, Swift 6.0).
- Synced Phase 12 (`12.1`–`12.7`) and all 5 locked architecture amendments into `PLAN.md`.

---

## 2026-12-27 — Stabilization persistence, timeline Stab menu and live re-check (`18ca192`)

- Code (`18ca192`): `ViewerSnapshot.stabilization` (optional `StabilizationStrength`) saved in `recovery/viewer.json`; `recoverySnapshot()` / `restoreSession()` / `restoreSnapshot(_:)` restore it and `newProject()` resets it to Off; legacy `viewer.json` without the key stays Off. Timeline **Stab** menu added to the toolbar (Creator/Cinema Pro) with Off/Light/Standard/Strong and a checkmark on the active strength; menu and Effects picker both call `setStabilizationStrength` and autosave. `ModeEffectsKeeper` hides stabilization in Essential and restores it in Creator/Cinema Pro.
- Tests: `swift test --package-path macos-app` → **116 NuruPlayerTests + 3 NuruCoreTests = 119 passed, 0 failed**. New `StabilizationTests.testViewerSnapshotRoundTripKeepsStabilizationStrength` (Strong round trip + legacy JSON nil) and `ModePerformanceTests.testEssentialHidesAndRestoresStabilization`.
- Live check (rebuilt `macos-app/build/Nuru.app` on `S5II_1080p_10bit_422.MOV`): Effects picker showed Off/Light/Standard/Strong; timeline Stab menu listed all four with the checkmark moving to Strong; choosing Strong set `Crop 12% each side`, status `Stabilization: Strong · crop 12% each side`, and zoomed preview middle bars to 134 px from 102 px uncropped (1.316×). Essential hid Effects/Stab and returned the preview to 1.0×; Creator and Cinema Pro restored Strong. Autosave wrote `"stabilization":"strong"` to viewer.json; after quit and relaunch Nuru showed Strong and the 1.316× crop again. Strong H.264 export: 1920×1080, 71 frames, 2.96 s, 3.27 MB, bar edges 120/542/962/1384/1805 vs expected 118/539/960/1382/1802 (frame inspected).
- Manual: rebuilt from this docs commit.
- Gaps: returning from Essential falls back to the Color inspector tab (existing tab-visibility rule); `.pfilm` files still do not carry viewer settings (only recovery/autosave viewer.json does).

---

## 2026-12-27 — Video stabilization for preview and export (`cf1c304`)

- Code (`cf1c304`): new `VideoStabilizer` estimates global frame translation from a 64×36 luma grid (Lucas–Kanade, BGRA and 8/10-bit YUV), smooths the camera path with a time-based low-pass and returns a zoom/offset crop transform for the Metal vertex shader. `Off / Light / Standard / Strong` crop 0 / 4 / 7.5 / 12 % per side and keep slow pans. Controls are in the Effects inspector and timeline row; the same transform is baked in native export and the ffmpeg fallback.
- Tests: `swift test --package-path macos-app` → **110 NuruPlayerTests + 3 NuruCoreTests = 113 passed, 0 failed**. New `StabilizationTests` cover settings/Codable, synthetic shift recovery, jitter reduction, crop bounds, timestamp-gap reset, BGRA luma sampling and the Metal crop/offset without black borders; `ExportTests.testExportBakesStabilizationCrop` confirms the crop is baked into exported frames. Rust tests unchanged (138).
- Build: `./scripts/package-app.sh` built `macos-app/build/Nuru.app` (Swift 6.4, release, 41 s).
- Manual: rebuilt from this docs commit (see `docs/manual/build/`).
- Gaps: stabilization UI/slider behaviour and visual quality were not inspected in the live app; the filter is causal (no lookahead), preview resets its path on seek/pause redraw, and crop/desqueeze crops apply the stabilizer offset in displayed-picture space.

---

## 2026-12-27 — Phase 11 docs sync, manual rebuild and live check

- Docs: refreshed README test badge/summary and PLAN Phase 11 gate to the current verified counts — Rust **138**, Swift **105** (135 + 104 at the gate, re-verified after handoff fixes). Chapters 05 and 08 now carry the full soak set: idle CPU **0.0 %**, playback CPU **4.95–6.90 %** (median **5.94 %**), **0 dropped frames** across **21,799** rendered frames, **214.6 MB** peak RSS, 4K export **2.23× realtime**. Chapter 02 already had the verified numbers. `docs/manual/README.md` now says built at Phases 1–11.
- Tests: `cargo test --manifest-path core-rs/Cargo.toml` → **138 passed, 0 failed**; `swift test --package-path macos-app` → **105 XCTest cases passed, 0 failed**.
- Manual: `python3 docs/manual/scripts/build_manual.py` rebuilt `docs/manual/build/Nuru-User-Manual-v2.html` and the **50-page** A4 PDF from this docs commit.
- Live check: `./scripts/smoke-installed.sh macos-app/build/Nuru.app <4K S5II clip 105241_video_05.MP4>` → Nuru **0.5.1 (6)** launched with the real 4K media, diagnostics log written, stayed alive 6 s, no crash report.

---

## 2026-12-27 — Phase 11 gate passed: Essential 4K playback CPU, 4K export and manual rebuild (`a08879d`)

- Code fixes (`a08879d`): transport timecode and timeline playhead now use 0.5 s leaf timers when paused or in compact Essential playback; audio meter taps are disabled in Essential and coalesced in other modes; 1× time pitch is bypassed (`AVAudioUnitTimePitch` is optional); engine `currentTime`/`stats` publishes stop during compact playback and resume on pause/stop; `PlayerRenderView` skips only a buffer already shown by that view (object identity), so Clean Feed's second view still receives new frames; `SO_NOSIGPIPE` guards command-bus sockets.
- Tests: `swift test --package-path macos-app` passed **104** (101 NuruPlayerTests + 3 NuruCoreTests, 0 failures); `cargo test --manifest-path core-rs/Cargo.toml` passed **135** (0 failures). Release app rebuilt with `./scripts/package-app.sh`.
- 4K export: `nuru-bench --export h264 --audio-mix --grade --crop 1.7777777777777777 --size 4k` wrote 3,912 frames at 3840×2160 in 70.28 s for a 156.48 s source = **2.23× realtime**. `ffprobe` confirmed H.264 3840×2160 25 fps plus AAC stereo 48 kHz.
- Soak (run 3): release app ran **901.23 s** in Essential on two 30 s 3840×2560 25 fps S5II HEVC clips and AAC, with three photo scans of 249 files and 15 cycles of select/cull/grade/compare/seek/play. Idle CPU **0.0%** (`<2%`); playback CPU **4.95–6.90%**, median **5.94%**, mean **5.55%** (`<10%`); peak RSS **214.6 MB** (`<300 MB`); **0 dropped frames** across **21,799** rendered frames. The window was set to `{100,100}` 1440×900 on the primary display; the harness read `frontmost false` at setup because another app had focus. Run 1 used the identical harness with the window frontmost: 14 of 15 playback samples were **4.94–6.93%** (median 5.93%, mean 6.00%), and one sample was **10.85%** when macOS `ANECompilerService` started compiling (system load); peak RSS 223.5 MB, 21,644 frames, 0 dropped.
- Paused end-of-cycle samples (10.9–14.8% at playhead 0.00) are autosave/rewind work after playback ends, not active playback. Screenshots of the live window showed the timecode and playhead move during compact playback (`00:00:06:22` → `00:00:08:22`).
- Docs: living manual chapters 02, 05 and 08 updated with the measured numbers; `docs/manual/scripts/build_manual.py` rebuilt HTML (5.1 MB, 11 images) and A4 PDF (**50 pages**) stamped `a08879d`; PLAN 11.2 and Phase 11 gate marked done; README test/status badges updated.
- Gaps: Clean Feed's second render view was not opened live after the buffer-identity change. Isolated playback spikes can still come from macOS background compiles or external load.

---

## 2026-12-27 — Finder drop verified on zoomed V2 lane

- Root cause of the earlier miss: the previous check ran a copied app from `/tmp` (its log showed `sandbox_extension_issue_file_to_process failed`) and its main window was on the secondary display while the pointer drags ran on the primary display; window-scoped synthetic drags cannot carry a Finder file to another app. With the built `Nuru.app` on the active display and a real desktop drag, Nuru's lane drop handler receives the Finder file.
- Live check: Creator mode, timeline zoomed 2.25× and scrolled to 0:10–0:28. Dragged the real 3840×2560 25 fps S5II clip `151331_video_01.MP4` from Finder onto the empty V2 lane. Nuru added it on Overlay 1 at 00:00:13:23 (13.9723 s, frame 335), duration 4.32 s. The preview showed the dropped clip and the window title changed to Edited.
- Before/after command-bus snapshots: every existing clip kept its track and start frame. id 12 `113100_video_08.MP4`: Overlay 1, 4.000 s (frame 96); id 1 `094928_video_02.MP4`: Video, 0.000 s (frame 0); id 2 `110640_video_03.MP4`: Video, 19.978 s (frame 479); id 11 `mix600.m4a`: Audio 1, 0.000 s (frame 0). No existing clip moved or changed track. No source change was needed.

---

## 2026-12-27 — Zoomed playhead drag and exact lane placement

- The playhead cap has its own hit target. The drag uses a fixed ruler coordinate space and includes the scroll offset. Pausing cancels the last playback-follow update, and the transport observes paused seeks.
- Timeline drops place media at the requested frame on the target lane. Rust rejects locked lanes and overlaps before editing the project. Menu imports still use their existing placement rules.
- Live on real 3840×2560 S5II clips in Creator and Warm Paper Light, the cap moved from about 5 s to 17.14 s at 1.5× zoom with the timeline scrolled. The preview changed and the command bus confirmed the new playhead time. The rebuilt transport showed 00:00:05:00 after a paused seek.
- Two Finder drags from the isolated S5II clip did not reach the Nuru timeline. The before/after command bus snapshots were identical. The end-to-end Finder placement remains unverified.
- Eight focused Swift checks passed. The Rust regression verified placement at 4.12 s on V2, preserved the existing V1 clip, and rejected overlaps and locked lanes. Rebuilt the manual from the timeline source commit.

---

## 2026-12-26 — Phase 11 mixed-media soak and release checks

- The release build ran for 904.32 s on Apple M3 in Essential quarter preview. The project used two 30 s sections of 3840×2560 25 fps S5II HEVC and a separate AAC track. The local command bus scanned 249 photos three times and drove 15 cycles of photo selection, culling, grading, comparison, and video playback.
- Idle CPU was 0.2%. Early-playback CPU samples were 4.6–10.1% (median 7.3%). Active playback near the end of the second clip reached 27.3%. Peak sampled resident memory was 161 MB. Nuru reported zero dropped frames across 20,160 rendered frames. The playback CPU gate remains open.
- The release export harness encoded 156.48 s of the first S5II source with grade, 16:9 crop, and AAC stereo mix. It wrote 3,912 H.264 frames at 3840×2160 in 89.27 s (1.75× realtime). ffprobe verified the finished file.
- Rust passed 134 checks. Swift ran 99 checks with three playback-related failures while the soak was active. All three passed when rerun with the soak app stopped. Timeline math and theme contrast checks passed.
- Reviewed PDF pages 5, 18, 32, and 47. Updated print pagination and verified the rebuilt 49-page A4 review PDF moves “Build and test today” to the page with its content. Opened the Quick Guide before the copy edit and viewed the rebuilt Warm Paper Light timeline.
- Gaps: pointer input did not move the playhead during the live check, and the visual tool timed out before the button sweep and file-drop verification. The UI edits and generated manual changes carried over in the working tree are pending. The release gate stays open.

---

## 2026-12-26 — Follow-up fixes: neutral look badge, trimmed Reverse Clip, Essential effects keeper

- Files: `macos-app/Sources/NuruPlayer/{WorkspaceSupport,RenderParameters,ClipTools}.swift`, `macos-app/Sources/NuruApp/{PlayerTimelineView,PlayerScreen,Phase9Actions}.swift`, `core-rs/src/ffi.rs`, tests in `macos-app/Tests/NuruPlayerTests/{WorkspaceSupportTests,ModePerformanceTests,Phase9CompletionTests}.swift` and `core-rs/tests/audio_fx.rs`, manual chapters `02_essential`, `03_creator`, `05_feature_reference`, `06_scenario_recipes`, `07_shortcuts_cheat_sheets`, `08_troubleshooting_glossary`.
- `ClipLook.isGraded` is true only for a non-neutral grade or a LUT; crop and desqueeze are framing and do not set the badge. Live on the rebuilt app with the real 10-clip project: 9 clips show `Graded`, the neutral saved look with 16:9 crop shows no badge.
- Reverse Clip on a trimmed clip now reverses only its source range in place and keeps the source length and in-point. `replace_clip_media` keeps and clamps the in-point. Trimmed video-only reverse test passes; audio reverse graph is covered by the existing full-clip path, not a new live audio check.
- Essential hides FX and reference wipe but keeps them in `ModeEffectsKeeper`, restores FX on returning to Creator or Cinema Pro and restores the wipe in Cinema Pro. Mode test passes; status names the hidden-effects state.
- Tests: focused Swift suites `WorkspaceSupportTests|ModePerformanceTests|Phase9CompletionTests` → 18/18 passed after the final badge edit; Rust `audio_fx` → 3/3 passed (run before the final Swift-only badge edit). App rebuilt with `./scripts/package-app.sh`.
- Real-media export check (Creator, Quick Export popover → 1080p Full HD H.264 MP4, real S5II 10-clip 10-minute timeline with speech + music track): `creator10-1080p.mp4` = 714,606,865 B, 599.765 s, 1920×1080 25 fps H.264 High + AAC stereo 48 kHz, 9.53 Mb/s overall (9.34 Mb/s video, 0.19 Mb/s audio), EBU R128 −14.1 LUFS integrated, LRA 10.4 LU, true peak −0.1 dBFS. Nine of ten 8 kHz beep markers read 0.52 s; a full ten-marker A/V sync measurement and the Essential graded export check were stopped when the computer disconnected and are not claimed.
- Gaps: manual HTML/PDF rebuild for these chapter edits is queued for the Phase 11 final manual rebuild; Essential export live check and frame-level A/V sync check remain open.

---

## 2026-12-26 — Phase 11.1: Living User Manual v2.0, screenshot automation and synced Quick Guide

- Files: `docs/manual/chapters/{01_quickstart,02_essential,03_creator,04_cinema_pro,05_feature_reference,06_scenario_recipes,07_shortcuts_cheat_sheets,08_troubleshooting_glossary}.md` (replaces the 7 v1 chapters), `docs/manual/scripts/{build_manual,capture_screenshots}.py`, `docs/manual/README.md`, `docs/manual/images/{01-quickstart-darkroom,02-essential-mode,03-creator-mode,04-cinema-pro-mode,05-photo-studio,06-warm-paper-light,07-photo-studio-warm-paper}.jpg` (old PNGs removed), `docs/manual/build/Nuru-User-Manual-v2.{html,pdf}` (v1 removed), `macos-app/Sources/NuruApp/QuickGuideView.swift`, `README.md`, `PLAN.md`, `PORTING_PLAN.md`, `docs/COMMANDS.md`.
- Manual: restructured to Kioo's 8-chapter format — `01_quickstart`, `02_essential`, `03_creator`, `04_cinema_pro`, `05_feature_reference` (player, grade/LUT, desqueeze, timeline, crop, audio, titles, autosave, export, Local AI, Kioo workflow, themes, full Photo Studio guide, editing core/bridge, workspace tools, multi-display, limits), `06_scenario_recipes` (8 lessons), `07_shortcuts_cheat_sheets` (5 presets, universal keys, mouse/menu actions, S5II body sheet, command bus), `08_troubleshooting_glossary` (fixes, glossary, known limits, manual/screenshot build, licence). `build_manual.py` is now **v2.0**: cover with version/commit/date stamp, tier table, generated TOC, Contact-Sheet A4 CSS (Warm Paper page, Film-Black h1 bar with amber edge, Grease-Pencil Red callouts, B/W-friendly print), data-URI screenshots in `<figure>` tags, `.md` links rewritten to chapter anchors, build fails on a missing chapter, missing image, non-embedded image or leftover `.md` link.
- Screenshot automation: new `docs/manual/scripts/capture_screenshots.py` exports and restores the `baraka.nuru.id` preferences, launches `macos-app/build/Nuru.app` in a short isolated `/tmp/nuru-manual-home/...` home with `-nuru.commandBusEnabled YES`, loads real S5II media read-only, drives the local bus (`mode.set`, `workspace.set`, `theme.set`, `organizer.scan`, `photo.*`), captures the Nuru window with `screencapture -x -o -l <windowID>`, converts to a 1600 px JPEG with `sips` (q78) and stops the app. Supports `--only`, `--media`, `--video`, `--photos`, `--photo`, `--out`, `--app`. The photo sheet is a separate Nuru window, so the script picks the sheet window for 05/07 and the titled main window for the rest.
- **Verified:** `python3 docs/manual/scripts/capture_screenshots.py` → exit 0, **7 shots** in `docs/manual/images/` (222–370 KB each): 01 Darkroom Film main window (Creator, YouTube 16:9, Media Pool organizer 551 items / 23 sessions, clip `094902_video_01.MP4`), 02 Essential (limited right rail, 2 + 2 footer), 03 Creator on the Social 9:16 workspace (9:16 crop, Social-safe guides, Crop inspector), 04 Cinema Pro on Open Gate 3:2 (desqueeze inspector, Clean Feed, Tools), 05 Photo Studio on the real 249-photo folder (`094405_church_exterior.JPG`, 4:5 crop, Dual Zebras with legend, 50% RAW/GRADE wipe, EXIF card), 06 Warm Paper Light main window, 07 Photo Studio in Warm Paper Light. All seven captured JPEGs were opened and checked (layout, real media, correct theme, no placeholders). `python3 docs/manual/scripts/build_manual.py` → `Nuru-User-Manual-v2.html` (5189 KB, 11 chapter screenshots + logo embedded as data URIs, 8 chapter anchors `ch-01_quickstart`…`ch-08_troubleshooting_glossary`, 0 `.md` links left) and `Nuru-User-Manual-v2.pdf` (4551 KB, **49 pages**, A4, stamped v2.0, commit `3b3e6c8`, 2026-12-26). The PDF cover was rendered with `qlmanage` and checked (logo, Film-Black title bar with amber edge, tier box, version/commit stamp).
- Quick Guide sync: `QuickGuideView.swift` now matches manual v2.0 (start steps, three tiers, themes/workspaces/shell, Photo Studio cull/grade/scopes/delivery, Kioo/Local AI/command bus, keys, 8-chapter map); `AboutView` shows `Version 0.5.1 · Manual v2.0`.
- Tests/build: `./scripts/package-app.sh` built `macos-app/build/Nuru.app` with the updated Quick Guide; Python scripts ran end-to-end on macOS (no unit tests added for the two stdlib-only build tools; the capture run and manual build are the self-checks). Rust/Swift logic was not changed; test counts remain 133 Rust + 94 Swift.
- Gaps: screenshots run in an isolated `/tmp/nuru-manual-home` home, so the Photo Studio Deliver path visible in shots 05/07 starts with `/tmp/nuru-manual-home/photo/...`; the manual stamp shows the parent commit `3b3e6c8` because the book is built before the slice commit; the capture script needs macOS Screen Recording permission and a frontmost Nuru window; `qlmanage` only rendered the PDF cover (inner pages not visually reviewed page by page); Quick Guide window was compiled but not opened for a visual check; unused fonts fall back to system fonts on this Mac.
- Human needed: open `Nuru-User-Manual-v2.pdf` and the **Help → Nuru Quick Guide** window on your display to check pagination, table breaks and typography; review the seven captured screenshots for the framing you want in the manual (recapture any shot with `--only <name>`).

---

## 2026-12-26 — Phase 10: Lightweight Photo Studio, Kioo Pro monitoring pack and 249-photo gate

- Files: `core-rs/src/{kioo_import,ffi}.rs`; `macos-app/Sources/NuruPlayer/{PhotoStudio,MetalFrameRenderer,WorkspaceSupport}.swift`; `macos-app/Sources/NuruApp/{PhotoStudioView,PlayerScreen,WorkspaceViews,NuruApp}.swift`; tests `macos-app/Tests/NuruPlayerTests/PhotoStudioTests.swift`; manual `docs/manual/chapters/{04_shortcuts_help,07_photo_studio}.md`, `docs/manual/README.md`, `docs/manual/scripts/build_manual.py`, rebuilt `docs/manual/build/Nuru-User-Manual-v1.{html,pdf}`; `docs/COMMANDS.md`, `README.md`, `PLAN.md`.
- Rust core: `KiooPhotoCull`/`KiooLookRecipe` records now parse into `KiooSession`; added `write_photo_sync_file` (atomic merge that keeps existing takes/LUTs), FFI `raw_picture_path`, `parse_kioo_photo_sync`, `write_kioo_photo_sync` and `export_photo_cube` (grade + optional LUT baked at 33³ with `#LUMIXPHOTOSTYLE NAT` header). Kioo rating accepts `outtake`; existing takes are preserved.
- Photo Studio sheet (`Photo Studio` workspace or **Workspace → Photo Studio…**): folder scan with APFS dual-view dedupe by name+size (prefers `By_Time`), `_Outtakes` auto-rated, lazy thumbnail grid, filters, P/K/X/U culling, side-by-side Compare, grade/LUT sliders, crop/rotate/straighten, paper border, before/after wipe, Copy/Paste look, Apply to Picks, Gray-World Auto-WB, linear-light double exposure, EXIF card + audit, `photo.*` command bus, single shared `MetalFrameRenderer` for photos and video, LUT texture cache.
- Monitoring/delivery: `ScopeData` adds 256-bin histogram, 13 EL zones (−6…+6 stops around 18 % grey), 64×32 clipping cells and shadow/highlight coverage; `ScopesPanel` adds Histogram, EL Zone 3.0, Dual Zebras (legend below canvas), Clipping Map, Pre/Post-LUT toggle in Photo Studio, and a vectorscope skin-tone I-line with reference box. Exports: batch JPEG/HEIF/PNG, carousels `4:5/1:1/9:16/3:2` (1440 px cap in sheet), paper border + EXIF caption, APFS clone album, `.cube` bake, Kioo `kioo_session_v1.json` sync.
- **Gate (built `Nuru.app`, isolated `CFFIXED_USER_HOME=/tmp/nuru-photo/home`, real 2026-12-19 Photos folder):** `photo.open` scanned **484 files → 235 APFS clones skipped → 249 unique photos** (235 unrated + 14 outtakes) in **0.974 s**; initial preview 800×1200 with 256 histogram bins and 13 EL zones. Culled 3 Circle + 1 Keep + 1 NG; filters returned all 249, picks 4, unrated 230, rejected 1, outtake 14. Auto-WB on `094429_church_banner.JPG` returned T+60 / tint−13. Graded `094405_church_exterior.JPG`: T+18, tint−4, exposure+0.35, shadows+8, highlights−12, contrast+10, saturation+8, 4:5 crop, straighten +1.5°, pre-LUT EL Zone scope (665×831 preview, 0.39 s settle). EXIF audit took **0.142 s** on 249 files and flagged **9 files**, all `slow_shutter` (no stuck-WB, high-ISO-stopped-down or non-3:2 frames). Copy look → Apply to Picks applied to 4 photos. Double exposure rendered with overlay `094429_church_banner.JPG` at 0.4 and cleared cleanly. Delivery batch: 4:5 JPEG `3325×4156` 3.34 MB / 0.57 s, HEIF 2.61 MB / 0.55 s, PNG 23.49 MB / 1.02 s; framed JPEG `3557×4687` 3.45 MB / 0.55 s; 4 picks × 4 carousel aspects = **16 JPEGs** in `Carousel_4x5/1x1/9x16/3x2` in **1.06 s**, 0 errors (samples `798×997`, `997×997`, `561×997`, `1440×960`). `.cube` exported with 35,942 lines and `#LUMIXPHOTOSTYLE NAT` header; copied into the isolated LUT folder, rescanned (`has_luts: 1`), applied at 0.8 with no LUT skip diagnostics. Kioo export wrote 19 culls (3 circle, 1 keep, 1 NG, 14 outtake) + 5 look recipes and kept an existing `takes` row; import restored an NG rating (19 culls, 5 presets). APFS clone album cloned 4 originals into `Album_Circle/` + `Album_Keep/` with matching sizes. Screenshot of the live sheet (with wipe, paper border, LUT, Dual Zebras and audit status) inspected after the zebra legend fix.
- Tests: `cargo test --manifest-path core-rs/Cargo.toml` → **118 unit + 15 integration = 133 pass**; `swift test --package-path macos-app` → **91 NuruPlayerTests + 3 NuruCoreTests = 94 pass** (new `PhotoStudioTests` 11: dedupe scan, store persistence, EXIF audit rules, Gray-World gains, linear double exposure, border frame, new scope fields, geometry, Metal grade/crop/wipe, cube/Kioo/batch/carousel/HEIF/clone). `./scripts/package-app.sh` built `macos-app/build/Nuru.app`.
- Gaps: EXIF audit only flagged slow shutter on this corpus (remaining rules covered by synthetic tests); double-exposure CPU blend caps at 3000 px; paper border changes the outer aspect slightly (mat adds pixels); compare shows raw previews only; preview straighten slightly reduces the 1200 px working edge; Kioo color tags are not written yet.
- Human needed: eyeball the Photo Studio sheet typography/spacing on your display, judge the paper-border look and carousel crops on Instagram-facing devices, and confirm subjective auto-WB/double-exposure taste on your photos.

---

## 2026-12-26 — Creator 10-minute YouTube workflow live check: multiclip, music, grades, export fixes

- Files: `core-rs/src/ffi.rs`, `macos-app/Sources/NuruApp/{PlayerScreen,ModularShellViews}.swift`, `docs/manual/chapters/{04_shortcuts_help,05_player}.md`, rebuilt `docs/manual/build/Nuru-User-Manual-v1.{html,pdf}`.
- Live workflow (isolated `CFFIXED_USER_HOME=/tmp/nuru-yt/home`, built `Nuru.app`, Creator + YouTube 16:9): imported five 2-minute 1920×1080 25 fps H.264/AAC clips through the Open panel and `music.m4a` onto Audio 1; timeline showed 5 video clips + music at 599.97 s (`00:09:59:23`); saved `/tmp/nuru-yt/yt-creator-10min.pfilm`. Selected a clip in Color, set Exposure +0.60 EV and Saturation 20.00, copied/pasted the look to all clips (`Graded` badge on 5 cards), then set clip02 back to neutral and saved its look (`Saved look to clip02.mp4`). Tested Group/Ungroup, playback across the 120 s boundary, and export.
- Fixed export planner estimate (`core-rs/src/ffi.rs` `plan_native_export`): bitrate was computed in bit/s then cast and clamped as kbit/s, so every native plan hit the 160/300 Mbit/s ceiling. A 10-minute 1080p H.264 plan estimated ~13.9 GB and `ExportPreflight` blocked export on a disk with 12.36 GB free. Divided by 1000 and rounded before clamp; new `export_planner_and_part_path` assertions check 9,331 kbit/s and a 650–760 MB 10-minute estimate. Export sheet now shows **681.1 MB** for Web H.264 1080p (HEVC 10-bit showed 442.9 MB).
- Fixed `PlayerScreen.dispatchKeyAction` for `.groupClips` / `.ungroupClips`: it only wrote the stale “arrives in Phase 9.2” status; now calls `groupClipsSelection()` / `ungroupClipsForSelection()`. Live: `⌥⌘G` → `Grouped 6 clips as Group 1` with `Group 1 [▶5 · 🖼0 · ↻1]` chip; `⌥⌘U` → `Ungrouped 1 group(s)`.
- Added **Save Look** / **Restore Look** buttons to the Color inspector when a video clip is selected (previously only in the LUTs inspector), so per-clip grading does not require finding the Tools menu. Live: Save Look saved clip02's look and `Graded` stayed on all five video cards.
- Fixed stale export status: the Details bar kept saying `Exporting <file>…` after the export finished. `PlayerScreen` now observes `exporter.isExporting` and sets `Exported <file>` on success or `Export failed: …` on error. Live after rebuild: status changed to `Exported yt-creator-10min-1080p-verify.mp4`; the second run finished in **71.37 s (8.41× realtime)**, 15,000 frames.
- Verified automated: `cargo test --manifest-path core-rs/Cargo.toml` → **117 unit + 15 integration = 132 passed, 0 failed** (planner test now covers 10-minute 1080p H.264); `./scripts/build-rust-macos.sh`; `./scripts/package-app.sh` built `Nuru.app`; `swift test --package-path macos-app --filter ExportTests` → **7 passed, 0 failed**; manual rebuilt HTML (2810 KB) + PDF (2653 KB).
- Verified live playback: Creator half preview, 0 dropped frames; clip05→clip01 playback 5.9→124.9 s at ~57–64% CPU / 146–155 MB RSS, clip01→clip02 crossing 240 s applied clip02's neutral look (inspector Exposure 0.00, Saturation 0.00) with 0 dropped frames.
- Verified live export (Export sheet, preset **Web — H.264 MP4**, 1920×1080; two runs on the pre-status and post-status builds): finished in **71.38 s and 71.37 s (8.41× realtime)**, **15,000 frames written**, atomic `.part` published to `yt-creator-10min-1080p.mp4`; `ffprobe`: 599.973 s, 1920×1080, 25 fps, H.264 + AAC stereo 48 kHz, 15.95 MB. Frame checks: source YAVG 92.9; exported graded clips 108.3–109.9, neutral clip02 95.5. Audio check: exported mean −38.8 dB / max −33.4 dB (camera −39.5 dB + music −47.1 dB), so camera and music are mixed and non-silent.
- Gaps: test clips and music are synthetic colour bars/sine tones, so bitrate is low (video ~49 kbit/s) and audio content is not a speech/music mix; the Quick Export popover path was blocked before the fix and only the Advanced Export sheet was rerun after the fix (the shared planner/preflight code is identical); clip02's neutral look is stored as a `Graded` badge even though neutral; `Save Look` is still an explicit per-clip action (no auto-save on selection change), and viewer-wide defaults remain the fallback for clips without a saved look. Total duration is 9:59:23 because source audio/clip tails are 599.97 s, not 600.00 s.

---

## 2026-12-26 — Phase 9 completion: Media Pool organizer UI, editing/audio tools, utility windows & gate pass

- Files: `core-rs/src/{fx,ffi}.rs`, `core-rs/tests/audio_fx.rs`; `macos-app/Sources/NuruPlayer/{AudioEngineMixer,ClipTools,VideoExporter}.swift`; `macos-app/Sources/NuruApp/{MediaOrganizerModel,OrganizerViews,UtilityWindows,Phase9Actions,ModularShellViews,PlayerTimelineView,PlayerScreen,PlayerSheets}.swift`; `macos-app/Tests/NuruPlayerTests/Phase9CompletionTests.swift`; `PLAN.md`; `STATUS_LOG.md`; manual chapters `04_shortcuts_help.md`, `05_player.md`, `06_experience_modes_and_tutorials.md`; manual images `04-phase9-editing-tools.png`, `05-phase9-media-pool.png`.
- Media Pool organizer UI (9.1): sidebar + detachable window share `MediaOrganizerModel`; scan folder, switch 6 grouping dimensions (Time Session, Media Type, Kioo Rating, Lens/Aspect, Color Tag, Smart Bins), expand groups, color-tag items, add video/audio to timeline, save/delete Smart Bins, batch rename with confirmation, APFS clone export and Dual Views. Sidebar and window hide in Essential.
- Clip editing & audio polish (9.2): `StickyEdgeSnap` holds a snap until 0.45 s past the edge; hover gap trash closes gaps on the track; Freeze Frame extracts an AVFoundation PNG and adds a 2 s V2 overlay; Reverse Clip uses local ffmpeg and replaces the clip source (`replace_clip_media`); Speed Ramp splits into 3 parts and applies 0.5×/1×/2×; clip `eq_low/eq_mid/eq_high/voice_isolation` persist in `.pfilm` with undo; `AudioEngineMixer` adds optional AVAudioUnitEQ (neutral clips avoid the node) and track VU taps; `AudioDucking` lowers Audio 1–4 by 8 dB under narration; `AudioLoudness` K-weighting normalization targets −14 LUFS in export; export sheet/inspector/Tools toggles cover both.
- Utility windows & clean feed (9.4): `UtilityWindowController` hosts resizable `Nuru Scopes` (immediate frame analysis on open) and `Nuru Media Pool` windows; Clean Feed stays shared with Display 2; command bus adds `cleanfeed.toggle`, `vo.start/stop/state`, `utility.scopes/media`, `organizer.scan/state`, `duck.set`, `loudness.set`, `freeze`, `ramp`, `reverse`, `eq.set`.
- Verified automated: `cargo test --manifest-path core-rs/Cargo.toml` → **132 passed, 0 failed** (117 unit + 15 integration, including `audio_fx` 2/2); `swift test --package-path macos-app` → **NuruPlayerTests 80/80 + NuruCoreTests 3/3 = 83 passed, 0 failed** (new `Phase9CompletionTests` 5/5: sticky edges, auto-duck, −14 LUFS, EQ contour offline mix, freeze frame + reverse frame ordering); `./scripts/package-app.sh` built `macos-app/build/Nuru.app`; manual rebuilt `Nuru-User-Manual-v1.html` (2809 KB) + `.pdf` (2647 KB).
- Verified live (isolated `CFFIXED_USER_HOME`, built app, synthetic 1080p fixture + real shoot folder): `organizer.scan` on `/Users/baraka/Pictures/Lumix S5II/2026-12-19` → **551 items, 23 groups**; `utility.scopes` → Nuru Scopes window 324×264 with waveform rendered immediately; `utility.media` → Nuru Media Pool window 380×588 with 551 items and scrollable session list; `cleanfeed.toggle` → `Clean Feed on LG HDR 4K`, borderless window bounds 2304×1296 on Display 2; `vo.start` → countdown(3) → recording with real input peak 0.387 / RMS 0.119, `vo.stop` → `finished:…/Narration/VO-20261226-004453.wav:17.795` added to Narration; `freeze` created `freeze-1-500.png` on Overlay 1; `ramp` produced speeds 0.5×/1×/2×; `reverse` replaced V1 source with `…-reversed-FC293EE4.mov`; `eq.set`, `duck.set`, `loudness.set` returned OK. Main, Scopes and Media Pool screenshots checked (fixed clipped top of detached organizer, immediate scopes analysis, compact Tools menu); manual screenshots embedded.
- Gaps: Reverse Clip reverses the whole source file with ffmpeg (the clip keeps its own trim/in-point; it does not reverse only the trimmed range); Freeze Frame places a 2 s still on V2 and does not automatically trim it to the remaining clip length; −14 LUFS uses BS.1770-style K-weighting/gating, not a certified hardware loudness meter; real-folder clone export and Save-as-Smart-Bin were covered by automated temp-folder tests, not clicked live on the real 551-file corpus; display-unplug fallback was covered by `DisplayPolicy` tests, not by physically unplugging Display 2. Reverse Clip needs `ffmpeg` installed.

---

## 2026-12-25 — Slices 8.5 & 8.6: Universal macOS Command Shortcuts & Editroom-Inspired Multi-Track V/A Stacking Timeline

- Files: `PLAN.md`, `core-rs/src/{project,edit,ffi}.rs`, `core-rs/tests/multitrack_and_shortcuts.rs`, `macos-app/Sources/NuruPlayer/{KeymapManager,VideoPlaybackEngine,AudioEngineMixer,VideoExporter,ThumbnailCache,TimelineRangeMath}.swift`, `macos-app/Sources/NuruApp/{NuruApp,PlayerScreen,PlayerTimelineView,TimelineRangeBar}.swift`, `macos-app/Tests/NuruPlayerTests/TimelineStackingAndShortcutsTests.swift`, `docs/manual/chapters/04_shortcuts_help.md`, `STATUS_LOG.md`.
- Editroom analysis (`robbietilton/Editroom`, MIT): added roadmap entries for `8.5`, `8.6`, and `9.0` (speed/scrubbing engine pack: `PlaybackGate`, bounded `BlockingWork`, opaque occlusion culling, paged JPEG `ScrubCache`, hover skimming + audio scrubbing, `keepAllTracks`, `120,000`-tick NTSC grid alignment, `StallGuard`), plus Phase 9 audio/editing enrichments (Sticky Edges, Freeze Frame, Reverse, Speed Ramps, Auto-Ducking, 3-Band EQ, `-14 LUFS`, optional Vision Scene Tags / FCPXML / MCP bridge).
- Rust core (`core-rs`): expanded to `MAX_OVERLAYS = 5` (`V1..V6`) and `MAX_AUDIO_TRACKS = 8` (`A1..A8`) with backward-compatible `#[serde(default)]` track fields (`hidden`, `solo`, `locked`, `gain_db`) and `Project.visible_{video,audio}_tracks` (default `2`, legacy resize in `load()`); added `relocate_clip_to_track`, `copy_clips`, `delete_clips`, `paste_at`, `duplicate_clips`, `detach_audio`, `close_gaps_on_track`, fades/transitions, track state guards, ascending sibling selection in `add_clip`, and fixed `trim_start` 1-frame floor on `Video` clips caught by the random-edit fuzzer.
- Universal `⌘` shortcuts (`8.5`): wired `⌘C`/`⌘X`/`⌘V`/`⌘Z`/`⇧⌘Z`/`⌘Y`/`⌘A`/`⇧⌘A`/`⌘D`/`⌘N`/`⌘O`/`⌘I`/`⌘E`/`⌘S`/`⇧⌘S`/`⌘=`/`⌘+`/`⌘-`/`⌘0`/`⌥⌘C`/`⌥⌘V`/`⇧⌘L`/`⌃⌘G`/`⌫`/`⇧⌫` into `NuruCommands` + `KeymapManager.sharedBase` (all 5 presets, zero chord collisions — resolved FCP `⌥G` conflict by moving `cycleGuides` to `⌥⇧G`); added `NuruTextResponderRouter` so text inputs keep native AppKit editing and `EditCommandReceivers` to keep `PlayerScreen.body` fast to type-check.
- Multi-track stacking timeline (`8.6`): stacked `V2`/`V1` + `A1`/`A2` + `+ Video`/`+ Audio` headers (Eye/Lock for V; `M`/`S`/Lock/draggable `dB` gain for A), filmstrip video cards with `Graded` badge, diagonal transition hatches, corner fade handles, dense waveform audio cards with inline dB + draggable fade dots, 2D drag-between-tracks with amber snap line, Blade/Select toolbar, and bottom `TimelineRangeBar` with circular resize grips (`TimelineRangeMath.gripDrag`).
- Multi-track playback & export: shared `VideoPlaybackEngine.buildVideoComposition` (single-track fast path preserved; stacked `V2`-over-`V1` `AVMutableVideoComposition` with opaque occlusion culling + opacity ramps), `VideoExporter` reuses it with `AVAssetReaderVideoCompositionOutput` (fixing empty-audio-track guard `!$0.segments.isEmpty`), and `AudioMixClip.fadeMultiplier(at:)` applied in `AudioEngineMixer.renderMixToFile`.
- Verified: `cargo test --manifest-path core-rs/Cargo.toml` → **127/127 passed** (`117` unit + `1` `clip_audio_state` + `1` `golden_edit` + `3` `kioo` + `2` `local_ai` + `3` `multitrack_and_shortcuts`); `./scripts/build-rust-macos.sh` succeeded; `swift test --package-path macos-app` → **60/60 passed** (`57` `NuruPlayerTests` + `3` `NuruCoreTests`, `renderAvg=4.14ms`, `scrubAvg=11.3ms`, `dropped=0`, `tenBit=1`, `grade parity 0.0031`, `audio mix export 3.22x realtime`); `./scripts/package-app.sh` + replaced `/Applications/Nuru.app` + `codesign --verify --deep --strict` + `./scripts/smoke-installed.sh` → **PASS** (`Nuru 0.5.1 (6)`, diagnostics log written, stayed alive 6 s, no crash report).
- Gaps: interactive live visual walkthrough of dragging clips between `V1`/`V2` and `A1`/`A2` and dragging fade dots on the running GUI was not manually driven via UI automation in this pass; `docs/manual/build/Nuru-User-Manual-v1.{html,pdf}` was not rebuilt.

---

## 2026-12-25 — Per-clip LUT export, saved mute/solo, letterbox test, live UI fixes (0.5.1)

- Files: `core-rs/src/project.rs` (`Clip.solo` with `serde(default)`), `core-rs/src/ffi.rs` (`ClipInfo.muted/solo`, `set_clip_muted`, `set_clip_solo` through `mutate`), `anamorphic.rs`, `edit.rs`; `macos-app/Sources/NuruPlayer/VideoExporter.swift`, `MetalFrameRenderer.swift`, `VideoPlaybackEngine.swift`; `NuruApp/PlayerScreen.swift`, `WorkspaceViews.swift`; tests `core-rs/tests/clip_audio_state.rs`, `macos-app/Tests/NuruPlayerTests/ExportTests.swift`; `Info.plist` 0.5.1 (6), README, manual chapters, Quick Guide.
- Per-clip LUT export: distinct `ClipLook.lutPath` `.cube` files load once (`NuruCore.loadLut` + `makeLUTTexture`); every frame starts from `baseParameters`, applies the active clip look, and sets `parameters.lut` to that clip's texture (nil clears the global LUT). Missing or invalid LUT files are logged through `DiagnosticsLog` and skipped. `testPerClipLookLUTAppliesDuringExport`: clip 1 rgb 128/128/128, clip 2 rgb 0/217/0.
- Mute/solo persistence: core `Clip.solo`; `set_clip_muted` and `set_clip_solo` (one solo clears all others) are single undo steps. Swift `M` / `S` buttons on the selected clip read and write core. `clip_audio_state` test covers save/reopen, solo replacement, mute/solo undo/redo and invalid ids.
- Letterboxing: `MetalFrameRenderer.render(..., fitToCanvas: true)` aspect-fits the picture viewport inside the project canvas with black bars while overlays stay on the full canvas; export uses it. `testMixedSizeClipsLetterboxSecondClip` printed `first lit=320, second bars 0.0/0.0 center 163.2 width=102`.
- Live check on installed `/Applications/Nuru.app` with isolated `CFFIXED_USER_HOME` and real `P1011097.MP4`: Tools menu shows all items; Scopes panel renders Waveform, RGB Parade and Vectorscope from a paused frame; Before/After Wipe divider drags and shows BEFORE/AFTER; Relink sheet checked in online and missing-media states (auto-opens for one missing file, lists it, Relink Folder… / Save Copy with Media… / Close, NSOpenPanel prompt `Relink`); Export sheet checked Master, Web, Editing, Animation presets, custom AVI, batch buttons and wrapped plan/estimate text; selected clip shows `M` / `S`, mute toggles to "Clip muted", Undo/Redo restores the checkbox and core state. Fixed: Preset stayed stale when Format changed by hand (now follows, with `Custom — …` for ffmpeg formats and batch buttons hidden); planner/estimate/summary text truncated (now wraps); export subtitle now names per-clip LUT looks and captions; undo/redo left stale mute status (now "Undid last edit" / "Redid last edit"); relink missing-file grammar for one file.
- Verified: `cargo test --manifest-path core-rs/Cargo.toml` → 117 + golden 1 + local_ai 2 + clip_audio_state 1 = **121 pass**. `swift test --package-path macos-app` → `NuruPlayerTests` 41 + `NuruCoreTests` 2 = **43 tests, 0 failures**. `./scripts/package-app.sh` → Nuru 0.5.1 (6), codesign valid; `./scripts/smoke-installed.sh` → Bundle Nuru 0.5.1 (6), diagnostics log written, stayed alive 6 s, no crash report. Manual rebuilt HTML (805 KB) and PDF (1075 KB).
- Gaps: the Relink Folder… NSOpenPanel opened and was cancelled, so folder selection and relinking were not run live (covered by core relink helpers/tests); the Export… save panel was not driven live (export output is covered by `ExportTests`). Per-clip looks apply clip LUT files; they do not carry a per-clip LUT mix override.
- Human needed: optional eye-check of the installed 0.5.1 build; automated UI clicks and screenshots were verified on the test Mac.

---

## 2026-12-25 — Phase 6: Local AI (captions, GGUF assistant, command bus)

- Files: `core-rs/src/ffi.rs` (`captionsJson`, `setCaptionsJson`, `applyEdits`, `captionsToSrt`, `captionsFromSrt`), `macos-app/Sources/NuruPlayer/LocalAI.swift`, `macos-app/Sources/NuruApp/LocalAIViews.swift`, `PlayerScreen.swift` (Tools → Local AI sheet, caption overlays, export burn-in, bus handler), `NuruApp.swift` (`--cmd` CLI hook), tests `core-rs/tests/local_ai.rs`, `macos-app/Tests/NuruPlayerTests/LocalAITests.swift`, docs `LOCAL-AI.md`, `COMMANDS.md`, manual chapters, README, PORTING_PLAN, Quick Guide. Version 0.5.0 (5).
- Captions: multipart timeline audio mix → 16 kHz mono 16-bit WAV (`CaptionAudio`, `AVAudioConverter`) → local `whisper.cpp` (`whisper-cli`) or faster-whisper process (`SpeechCaptioner`) → grouped captions (≤74 chars, ≤6 s). Engine search mirrors core `engines.rs`: Nuru engines folder first, upstream `~/.local/share/phosphor` fallback, `whisper-cli` on PATH plus model folders. Captions persist in `.pfilm`, render live and in export through `OverlayCompositor`, import/export SRT through core `captions.rs`, and are undoable per batch. Sheet: engine/language pickers, Write Captions/Stop, Import SRT, Export SRT, Clear.
- Assistant: `LocalAssistant` finds `llama-server` (`NURU_LLAMA_SERVER`, engines/llama.cpp, upstream fallback, PATH), validates GGUF magic, binds loopback random port + random key, wraps child lifetime with a shell watchdog, polls `/health`, talks `/v1/chat/completions` with a JSON schema. Fixed command allowlist (`split`, `delete`, `speed`, `volume`, `rename`, `set_duration`) is filtered in Swift (`AssistantPrompt`) and again in Rust (`applyEdits`) in one undoable transaction; invalid batch rolls back. Sheet: Choose GGUF, Eject, Ask, proposal list, Apply/Discard.
- Command bus: off by default (`nuru.commandBusEnabled`), 0600 Unix socket at `~/Library/Application Support/Nuru/nuru.sock`, local only, background accept + main-actor handler. `Nuru --cmd '<json>'` connects, prints reply, exit 0/1. Commands: ping, list_commands, status, play, pause, seek, split, delete, speed, volume, rename, set_duration, caption.add, caption.clear, undo, redo, save.
- Verified: `cargo test --manifest-path core-rs/Cargo.toml` → 117 + golden edit 1 + local_ai 2 = **120 pass**. `swift test --package-path macos-app` → **Executed 39 tests, 0 failures** (LocalAITests 7: SRT round-trip/wrap, whisper.cpp line parse + grouping, assistant schema/parse filtering, 16 kHz speech WAV conversion, 0600 socket ping, fake whisper-cli process, fake llama-server load/ask/eject). Package build `Nuru 0.5.0 (5)`, codesign verified, installed smoke test passed with real S5II media. Live on installed app: socket `srw-------`, `--cmd '{"cmd":"ping"}'` → pong, `--cmd '{"cmd":"status"}'` returned clips/canvas/playhead, `--cmd '{"cmd":"seek","t":0.5}'` → 0.5, `list_commands` returned catalogue. Test defaults restored to off and socket removed.
- Gaps: no real whisper or GGUF model is installed here, so real transcription/answer quality was not checked (only fake engine processes). whisper.cpp captions keep model segment timestamps (no silence tightening); captions are listed, not word-editable in the sheet (use SRT import); assistant has no frame vision (`mmproj`); command bus exposes the macOS subset, not every upstream command.
- Human needed: visual review of the Local AI sheet, caption burn-in style on real footage, and a run with a real whisper.cpp model and a 7B-class GGUF model.

---

## 2026-12-25 — Follow-up ideas 1–12: workspace tools, safety, export, audio, Vision

- Files: `macos-app/Sources/NuruPlayer/WorkspaceSupport.swift`, `WorkspaceViews.swift`, `PlayerScreen.swift`, `SessionStore.swift`, `VideoExporter.swift`, `AudioEngineMixer.swift`, `MetalFrameRenderer.swift`, `core-rs/src/project.rs`, `core-rs/src/ffi.rs`, tests `WorkspaceSupportTests.swift`, `core-rs/tests/golden_edit.rs`, `scripts/smoke-installed.sh`.
- Content: timeline zoom/scroll and audio waveforms; timestamped recovery snapshots, "Edited" dirty title and golden edit round-trip test; mixed-size export letterboxing and project canvas presets; relink missing media and portable project copy with Media folder; per-clip look JSON (grade, LUT path, desqueeze, crop) saved in `.pfilm` and applied on playback + export; export presets, range export, preflight, cooperative cancel, reveal in Finder, save-panel focus restore; clip volume presets, mute/solo, master soft limiter; background waveform cache; Vision face/saliency auto-reframe centre for vertical/square crops with manual override; waveform/RGB parade/vectorscope scopes and before/after wipe; diagnostics log with Copy diagnostics; installed-app smoke script.
- Verified: `cargo test --manifest-path core-rs/Cargo.toml` 117 + golden 1 pass; `swift test --package-path macos-app` 32 pass; `scripts/package-app.sh` builds Nuru 0.4.0 (4); `/Applications/Nuru.app` codesign valid; `scripts/smoke-installed.sh` launched with real S5II `105241_video_05.MP4`, diagnostics log written, process alive after 6 s, no crash report.
- Gaps: per-clip LUT path is stored and applied live; export uses the current global LUT with per-clip grade/crop/desqueeze. Mute/solo are session-only; clip volume and looks persist. Auto-reframe analyses the playhead frame (no temporal tracking).
- Human needed: visual review of new Tools menu, scope panel, wipe handle and relink sheets on a real screen.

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

## 2026-12-24 — Slices 3.3–3.5: session safety, timeline complete, LUT library, fast UI

- Commit: `feat(timeline): complete edits, add audio playback, recovery and LUT library`
- Files: `core-rs/src/{edit.rs,ffi.rs}` (`edit::relocate_clip`, FFI `move_clip_to`,
  `copy_clip`, `paste_clip`; test `move_copy_paste_clips`), regenerated `NuruCore`
  bindings, `macos-app/Sources/NuruPlayer/{VideoPlaybackEngine.swift,
  PlayerRenderView.swift,Benchmark.swift,LutLibrary.swift,SessionStore.swift}`,
  `macos-app/Sources/NuruApp/{PlayerScreen.swift,NuruApp.swift,QuickGuideView.swift}`,
  `macos-app/Sources/NuruBench/main.swift`,
  `macos-app/Tests/NuruPlayerTests/SessionPolishTests.swift`,
  `scripts/fetch-luts.sh`, `docs/luts.md`, `docs/manual/`, `PORTING_PLAN.md`, `README.md`.
- Verified:
  - `cargo test --manifest-path core-rs/Cargo.toml`: **113 passed, 0 failed**
    (`move_copy_paste_clips`: free move, overlap lands in nearest free gap and
    reorders, 0.25 s snap to neighbour edge, bad input untouched, copy/paste at 0
    pushes originals right by clip length, undo restores, paste without copy fails).
  - `swift test --package-path macos-app`: **14 tests pass** (12 player + 2 core),
    0 failures:
    - `testTimelinePlaysAudioAndRewindsAtEnd`: composition carries 1 audio track,
      mute toggles `AVPlayer.isMuted`, playback pauses at the end and moves the
      playhead back to 0 (frames received > 3).
    - `testViewerSnapshotRoundTrip`: grade (screenshot values), LUT path,
      desqueeze 1.6×, crop 9:16, playhead, preview quality and mute survive JSON.
    - `testLutLibraryScansAndGroups`: scans categories, ignores non-LUT files, sorts.
  - `scripts/fetch-luts.sh`: **133 LUTs** installed in
    `~/Library/Application Support/Nuru/luts` across 12 categories: LUMIX V-Log 15
    (Panasonic official VLog→V709 + 14 LUMIX Color Lab creator V-Log looks), LUMIX
    Photo Styles 8, Cinematic 12, Film stocks 12, Wedding & Portrait 11, Travel &
    Nature 12, Moody 11, Black & White 10, Clean & Commercial 10, Vintage 11,
    Bold & Stylized 8, Log conversions 13. Library sample `dramaticviolet.cube`
    loads and renders: 47 frames, 0 dropped, avg 2.17 ms (quarter preview, LUT+grade).
  - Preview quality (`nuru-bench P1011097.MP4 6 --lut VLog_to_V709 --grade --preview
    full|half|quarter`, release, Apple M3, 120 frames, 0 dropped each):
    full avg **4.45 ms** / max 8.96 ms, 4.6 % CPU, 52.6 MB; half (1920×1280) avg
    **2.00 ms** / max 6.01 ms, 4.2 % CPU, 51.4 MB; quarter (960×640) avg **1.77 ms** /
    max 6.68 ms, 4.7 % CPU, 52.1 MB. Decode stays 4K hardware; preview scales the
    drawable only. Export always renders full quality.
  - Timeline+audio stress (`scripts/timeline-benchmark.sh`, release, Apple M3):
    12 clips pass 1: **119/120 frames, 0 dropped, 4.8 % CPU, 56.0 MB RAM, 12/12
    seeks**; pass 2: 120/120 frames, 0 dropped, 5.0 % CPU, 56.1 MB; 24 clips / 24
    seeks (4.80 s): **120/120 frames, 0 dropped, 5.2 % CPU, 58.7 MB RAM**.
  - Export unchanged after engine changes: HEVC 10-bit MOV 12.7 MB, 2.85 s =
    **1.68× realtime**; H.264 MP4 22.0 MB, 2.78 s = **1.73× realtime** (both Main 10
    yuv420p10le / High yuv420p, AAC stereo 48 kHz).
  - Live app smoke: launched `Nuru.app` with `P1011097.MP4`; process stayed alive,
    autosave wrote `recovery/session.pfilm` (1 clip) and `viewer.json`; reopened with
    no argument stayed alive; removed the test recovery afterwards. Found and fixed
    idle redraw: paused `MTKView` now draws on demand (seek/pause/grade changes stop
    after settling) and plays at source fps; idle CPU with clip loaded fell from
    **40.7 %** (initial) to **3.9–4.2 %**, RSS ≈ 121 MB. Timer drops to 4 Hz while
    paused; dropped-frame polling runs only while playing.
- Notes: audio uses a second composition track fed from each clip's audio source
  (clips without sound skipped); mute is `AVPlayer.isMuted`. Recovery keeps
  `session.pfilm` + `viewer.json` in Application Support and restores on launch;
  File menu New (⌘N), Open Project… (⇧⌘O), Save (⌘S), Save As… (⇧⌘S) writes
  `.pfilm`; recovery is written after edits (0.7 s debounce), on pause, on close and
  on quit. Drag move uses core `relocate_clip` (snap 0.25 s, no overlap, nearest
  free gap). Trim handles commit once on release. Copy/paste uses core `Clipboard`
  and `edit::paste` (pushes later clips right). LUT Library scans
  `~/Library/Application Support/Nuru/luts/<Category>/*.cube`; catalogue and sources
  in `docs/luts.md`. Aspect readout shows e.g. `9:16 · Reels · Shorts · TikTok ·
  1440×2560`; guides G cycle Off → Thirds → Social safe; end of playback pauses
  and rewinds to start (`rewindsAtEnd`, on in the app).
- Human needed: visual/click check on screen of LUT Library, aspect readout, guides,
  trim handles, drag move/reorder, copy/paste, Save/Open sheets and the restored
  session; clean window-close/⌘Q cycle was not automated (autosave files verified).
- Gaps: LUMIX Lab Top 10 is in-app only (no public list/URLs) and LUMIX Color Lab
  photo-style originals need a LUMIX BASE TOKYO login; free verified sources + user
  supplied `.cube` files cover the library. Timeline still video-track only (no
  mixer/track volume, speed ramps, transitions, titles); grade/desqueeze/crop stay
  viewer-wide, not in `.pfilm`; crop has no freehand edges; mixed frame sizes use
  the first clip's size; export skips gaps. Side panels are planned only.

---

## 2026-12-24 — Slice 3.2: Edit polish, range selection, bounded thumbnails, crash-safe autosave

- Commit: \`feat(edit): add trim handles, reorder, range selection, bounded thumbnails, and autosave\` (this slice).
- Built: core FFI range copy/cut/delete/speed, per-clip speed and volume, core autosave session start/write/end and recover; Swift range selection UI (Shift-drag + orange range row), speed badges, bounded background \`ThumbnailCache\` (24 entries, 160 px, LRU + byte budget) with thumbnails on clip bars; core autosave wired into session save/recovery next to \`session.pfilm\` and \`viewer.json\`; speed-aware timeline composition + export scaling; \`PORTING_PLAN.md\` Section 0 refreshed (Rust 1.100.1, 3-tier \`test-media/\`).
- Verified: Rust 114 tests pass; Swift 17 tests pass (incl. \`EditStressTests\`: 25 rapid edits + undo/redo during playback, 0 crashes, 0 dropped frames; 12-clip scrub avg 9.7 ms < 16 ms; force-quit recovery \`.pfilm\` byte-for-byte identical, live lock excludes recovery; thumbnail cache bounded over 12 clips). Release timeline bench: 12 clips 4.80 s, 119/119 frames, 0 dropped, render avg 4.06 ms, scrub avg 9.8 ms, peak RAM 55.7 MB. Live app smoke: core session JSON+lock, \`session.pfilm\`, \`viewer.json\` written; \`kill -9\` leaves recoverable copy; installed to \`/Applications/Nuru.app\`. Manual rebuilt v0.8 (HTML 788 KB, PDF 905 KB).
- Gaps: thumbnails only on video clips; per-clip speed changes keep pitch only once the Slice 4.1 mixer is active (AVPlayer path currently pitch-shifts); core autosave uses one copy per run.

## 2026-12-24 — Slice 4.1: Multi-track AVAudioEngine mixer, pitch-preserved speed and Clap Sync

- Commit: \`feat(audio): add AVAudioEngine multi-track mixing, speed, and Rust clap sync\` (this slice).
- Built: \`AudioEngineMixer\` (per-clip AVAudioPlayerNode → AVAudioUnitTimePitch rate 0.1–8.0, pitch 0 → main mixer; camera + Audio 1–4 + Narration; narration RMS tap meter); \`AudioDecoder\` (AVAssetReader → 8 kHz mono Float32); core FFI \`clap_sync_8k\` / \`clap_sync_sample_rate\` wrapping \`audiosync::find_offset\`; core \`remove_clip_only\`; Swift UI Add Audio menu, audio/narration lanes with volume/speed/remove context menus, narration meter, clip Speed menu, Clap Sync with Audio… context action; engine routes audio through mixer when clips exist (AVPlayer mute + mixer playback/seek sync, fallback to composition audio if engine start fails).
- Verified: Rust 115 tests pass; Swift 19 tests pass (4 new \`AudioSyncTests\`).
  - Clap Sync fixture \`Kioo_backup_clap_offset_350ms.wav\`: decoded clap at 0.350 s; detected **+350.38 ms** (within ±5 ms, confidence 1.00).
  - Real backup \`KIOO_S01A-T08_20261221_041923.wav\` (8 s decoded): shifted copy sync **+2000.0 ms**, confidence 1.00.
  - Pitch lock offline (AVAudioEngine manual render, 440 Hz tone): 50% → **441.0 Hz**, 2.03 s (expected 2.00 s); 200% → **441.0 Hz**, 0.51 s (expected 0.50 s).
  - Live mixer test: camera + Audio 1 (50%) + Audio 2 (200%) + Narration = 4 voices, rates 0.5/1.0/1.0/2.0, narration level 0.57, pause stops all voices.
- Gaps: AVPlayer path (timelines without audio clips) still pitch-shifts at non-1× speed; export audio still comes from the composition track and is not yet routed through the offline mixer; audio lane clips cannot be dragged on the timeline yet; Clap Sync places onto Audio 1 and maps offset by 1/speed.

## 2026-12-24 — Slice 4.2: Titles, PiP overlays, aspect presets and GPU effects

- Commit: \`feat(fx): add titles, PiP overlays, aspect ratio presets, and GPU effects\` (this slice).
- Built: core FFI \`TitleInfo\` on ClipInfo, \`add_title\` (all TitleSpec fields + templates), \`add_overlay_image\`, \`title_templates\`; Metal fragment FX for B&W, grain, vignette, blur (5-tap), chroma key via zero-cost GradeUniforms pads; overlay vertex/fragment shader with alpha blending and rect mapping into view/export viewports; \`TitleRenderer\` (CoreText titles and RGBA image textures), \`OverlayCompositor\` (time-based overlay selection, LRU texture cache, PiP placement on Overlay 1 bottom-right / Overlay 2 top-right, title fade envelopes); engine \`setOverlays\` / per-time refresh; app Effect row (one-click aspect presets 16:9, 9:16 Short, 4:5, 1:1, Scope; FX toggles/sliders; Add Title sheet with core templates; Add PiP menu; overlay lane bars); \`nuru-bench --overlays --pip\`.
- Verified: Rust 116 tests pass; Swift 23 tests pass (4 new \`FxOverlayTests\`).
  - GPU FX synthetic frame: B&W equal channels, chroma-keyed green < 30 while grey survives, vignette corner > 40 darker, grain changes pixels, blur softens a 512 px edge.
  - CoreText title orientation: top-aligned glyph rows 20–37, bottom-aligned rows 144–161 on a 320×180 canvas; overlay solid rect composited at bottom-right only.
  - Live P1011097 with 33³ V-Log LUT + grade + 1.6× desqueeze + title + logo PiP: **120/120 frames, 0 dropped, avg 7.17 ms (test) / 7.29 ms (nuru-bench, max 13.39 ms), 5.2% CPU, 72.2 MB RAM**, 10-bit x420.
- Gaps: export still renders picture/LUT/desqueeze/crop only — titles/PiP/FX in export arrive with the Slice 5.1 shared graph extension; PiP rect is fixed (two corner slots, no drag/resize); title sheet exposes a subset of TitleSpec (bold/box/card/color white); title animation uses fade/offset envelopes.

## 2026-12-24 — Slice 5.1: Hardware VideoToolbox export ("Silver Screen"), planner, ffmpeg fallback, app icon and trademark cleanup

- Commit: `feat(export): add hardware VideoToolbox export pipeline and Nuru app icon` (this slice).
- Built:
  - Core FFI (`ffi.rs`): `export_formats()`, `plan_native_export(format, duration, canvas_w, canvas_h, size)` using `export.rs` `Size::frame`, `GIF_FPS`, `GIF_MAX_WIDTH`, `GIF_MAX_SECONDS`; `export_part_path()` wrapping `export::part_path`; Rust test `export_planner_and_part_path`.
  - Native writer: `AVAssetReader` 10-bit → shared Metal graph (grade, LUT, desqueeze, crop, FX, CoreText titles, PiP via `OverlayCompositor`) → `AVAssetWriter` HEVC 10-bit MOV, H.264 MP4, and **ProRes 422 MOV with LPCM 32-bit float stereo**. Atomic `.part` write through the core path then rename. Export requests carry `fx`, `overlays`, planner `sizeId` and target width/height.
  - Swift planner bridge (`ExportPlanner`): planner plans, canvas tracking, multi-size batch requests (`film-1080p.mp4` etc.). Export sheet lists all 8 formats from the core planner with size/bitrate/estimate/notes, ffmpeg hint, multi-size batch toggles (1080p/720p/480p), and `ExportController` runs batch sequentially.
  - ffmpeg fallback (`FFmpeg.locate` on PATH + Homebrew/MacPorts): AVI (H.264+MP3), MKV (H.264/AAC copy), GIF (12.5 fps, ≤480 px, palettegen/paletteuse, max 20 s), FLAC, Opus; native intermediate rendered by the shared graph first; atomic `.part` output (`-f` muxer forced for dot-part names).
  - Icon: `scripts/make-app-icon.sh` makes `macos-app/Resources/Nuru.icns` (16–1024 px) from `docs/media/logo.png` (966 KB); `Info.plist` has `CFBundleIconFile = Nuru`, version 0.3.0; `package-app.sh` copies it.
  - Trademark cleanup: removed `data/io.github.the_cate_tech.PhosphorFilm.{desktop,metainfo.xml,mime.xml}`, Phosphor `data/icons/hicolor`, `build-aux/`, `scripts/build-on-rocky.sh`; Makefile rewritten for macOS; CI dropped the upstream third-party step.
- Verified: Rust **117** tests pass (`export_planner_and_part_path`); Swift **25** tests pass (ExportTests 4/4: desqueeze/crop/10-bit, grade+audio, ProRes+planner+atomic part+ffmpeg fallback, FX+title export graph).
- Live benchmarks (release `nuru-bench`, Apple M3):
  - P1011097.MP4, 33³ V-Log LUT + grade + 1.6× desqueeze + CoreText title + logo PiP, **planner 4K** → 3840×1600 HEVC 10-bit MOV 8.0 MB, 120 frames / 4.80 s in **1.93 s = 2.49× realtime**; ffprobe: `hevc, yuv420p10le, bt709` tags.
  - P1011097 full 6144×2560 HEVC 10-bit (LUT+grade+desqueeze) → 20.2 MB in 4.41 s = 1.09× realtime (15.7 MP hardware ceiling; noted honestly).
  - P1011097 1080p ProRes 422 + PCM → 1620×1080, 0.62 s = 7.73× realtime; ffprobe: `prores yuv422p10le` + `pcm_f32le 48 kHz stereo`.
  - Anamorphic fixture 1920×1280, 1.6× desqueeze → **3072×1280**: ProRes 422 41.2 MB in 0.45 s = **4.42× realtime** (`prores yuv422p10le`); H.264 MP4 3.3 MB in 0.68 s = **2.96× realtime**; MKV 2.59×; GIF 480×200 3.67×; FLAC 9.12×; Opus 8.87×; 0 `.part` leftovers.
  - Gamma check: source mean luma 134.03 vs bypass H.264 export 131.67 (Δ −2.36 levels, no gamma shift). Export graph test: plain mean 134.1, B&W equal channels (135.7), title box mean 126.5.
- Gaps: exported audio is the source camera track (AAC for HEVC/H.264, PCM for ProRes); the live AVAudioEngine multi-track mix, per-clip volume/speed and narration are not yet mixed into export. ProRes 422 at full 6144×2560 is ~1.1× realtime; use a planner size (4K → 3840×1600 at 2.5×) or 1080p ProRes for speed. ffmpeg formats need ffmpeg installed. UI look of the expanded export sheet and the new Dock icon were built but not visually inspected by the agent.

## 2026-12-24 — Live test fixes: file open/drop, single window, timeline thumbnails

- Commit: `fix(app): open movies from Finder, drop files, single window, clip timeline thumbnails`.
- Problem found on the installed app: opening a movie with Finder/`open -a` left the editor empty; dropping hit a stub `.onDrop` that returned false; `WindowGroup` opened an extra window per file and restored stale windows; timeline thumbnails with `scaledToFill` ignored the 36 pt clip bar height and drew as giant images over the controls.
- Fixed: `Window("Nuru", id: "main")` single window; `.onOpenURL` + `openURLs` loads `.pfilm` projects and adds movies; removed the false `.onDrop`, keeping `.dropDestination`; Info.plist declares `public.movie` and `baraka.nuru.pfilm` document types and `NSQuitAlwaysKeepsWindows = false`; thumbnail image gets an exact `barWidth × 36` frame before `.clipped()`.
- Verified: Rust 117, Swift 25 tests pass. Live app: `open -a /Applications/Nuru.app P1011097.MP4` adds 1 clip, Play advances time, timeline strip shows one bounded thumbnail, one window only. Viewer frame rendering was checked by engine/FX tests (120/120 frames, 0 dropped); the off-screen automation Space did not show the live Metal drawable, so inspect the viewer by eye on the active desktop.

## 2026-12-24 — Export carries the live multi-track audio mix

- Files: `AudioEngineMixer.swift` (`renderMixToFile`), `VideoExporter.swift` (`ExportRenderSettings.audioMix`, offline CAF audio reader, temp cleanup), `PlayerScreen.swift` (export builds camera + Audio 1–4 + narration voices), `NuruBench/main.swift` (`--audio-mix`), `ExportAudioMixTests.swift`, manual.
- Behavior: every `AudioMixClip` runs through the same `AVAudioPlayerNode → AVAudioUnitTimePitch(rate=speed, pitch=0) → mainMixer` chain in AVAudioEngine manual-rendering mode as live playback, with its own start, inpoint, duration, volume (0–2) and pitch-preserved speed (10%–800%). Voices are summed into a 48 kHz stereo float CAF, then encoded by the native writer (AAC for HEVC/H.264, PCM for ProRes) or ffmpeg path. A non-empty `audioMix` is authoritative, so muting all clips exports silence, not raw camera audio. Empty `audioMix` keeps the old source-audio path.
- Test: `testExportMixHasAllTracksVolumeAndPitchLockedSpeed` builds camera + Audio 1–4 + narration (6 voices, mixed speeds 0.5×/1.5×/2× and gains), checks 6/6 voices mixed, non-silent offline mix, H.264 export with audio track and RMS, 330 Hz narration at 50% speed measured 331.0 Hz in the exported file, and volume 0 exports RMS 0.0000. Pass.
- Benchmark: 6 voices / 0.8 s rendered in 0.120 s (6.7× realtime). 1080p H.264 with 6 audio voices: 0.80 s in 0.37 s (2.17× realtime), audio RMS 0.390. `nuru-bench P1011097.MP4 --export h264 --audio-mix`: 4.80 s 3840×2560, 120 frames, AAC stereo 48 kHz, 2.85 s (1.68× realtime).

## 2026-12-24 — Live desktop check: Metal viewer refresh, window layout, drop/open, 10-minute stress

- Commit `26dff30`: `PlayerSurface` now observes `VideoPlaybackEngine`, so `updateNSView` runs after load, play, pause and stats changes. `PlayerRenderView` keeps MTVView paused and calls `draw()` itself: one frame per paused change, and a main-run-loop timer at source fps while playing (MTKView's own display link never fired in the SwiftUI host; viewer stayed black with frames 0). Root window now has a 1240×760 minimum and the time label stays on one line so grade, transport and timeline rows never clip.
- Live check on primary desktop with `/Users/baraka/Pictures/Lumix S5II/2026-12-19/Videos/01_0949-0952/094902_video_01.MP4`: first frame drew (frames 8, 0.6–0.7 ms/frame), Play advanced 00:00:00:00 → 00:00:01:15 with frames 56, Pause stopped; dropped 0. Drag from Finder dropped `101735_video_01.MP4` onto the window → 2 clips, "Added 1 clip", single window. Opening `Nuru-Demo.pfilm` via LaunchServices showed "Nuru-Demo — Nuru" in the same process and window with 2 clips.
- Export workflow: H.264 4K export started from the export sheet while the timeline played. Export finished: 421.4 MB, 2004 frames; playback reached the end with 2016 frames received, 0 dropped. H.264 was chosen in the sheet; note the Save panel leaves an off-screen panel object after save that blocks foreground key automation until dismissed with Escape.
- Stress: 10 minutes of repeated seek (Home/End/arrow), trim head/tail, split, undo/redo, play/pause cycles on `Nuru-Demo`. Process survived, no crash, no dropped frames (final viewer state frames 85, dropped 0, 0.6 ms/frame). 317 samples (01:26:24–01:37:24): avg CPU 15.3%, max CPU 56.3%, max RSS 149 MB, `pmset -g therm` reported no thermal or performance warnings throughout (CPU_Speed_Limit 100 where reported). During the trim/undo automation the test project went from 3 clips / 1:20:03 to 2 clips / 00:56:11; this was not reduced to a minimal reproduction.
- Cleanup: removed the 421 MB stress export from Documents, removed the test recovery, reopened Finder windows. Installed `/Applications/Nuru.app` (0.3.0 build 3) is the fixed build.

## Known gaps (current)

- Real Lumix media exists only as open-gate HEVC `.MP4` + Kioo H.264 proxies; no
  Lumix `.MOV` original is on the phone yet.
- Timeline is Slices 3.1–3.3: video track with audio playback (mute), play, scrub,
  frame step, split, trim in/out, trim handles, drag move/reorder, ripple delete,
  copy/paste, rename, undo/redo, autosave/recovery and `.pfilm` New/Open/Save/Save
  As. No multi-track audio/mixer, volume per clip, gaps in export, speed ramps,
  transitions, titles or captions. Mixed frame sizes use the first clip's size.
- Crop is a centred aspect crop (presets), not freehand crop edges.
- Export skips gaps and covers the video track + the full multi-track audio mix.
  Hardware path is 1.68×–1.73× realtime at 4K open gate; faster quality-preserving
  options (smart render, background export) are planned only.
- Preview quality (Full / 1/2 / 1/4) lowers Metal drawable work and idle heat, not
  the 4K hardware decoder; export stays full quality.
- LUT Library has 133 free LUTs from verified sources. LUMIX Lab Top 10 and the
  Color Lab Natural/CineLike/Standard originals need the app/login; user files drop
  into the LUT folder.
- Desqueeze UI currently exposes Full Frame coverage, Stretch Width, no extra
  vignette crop or delivery-aspect crop; core supports them.
- Grade, desqueeze and crop are viewer state; saved in recovery `viewer.json` but
  not per clip in `.pfilm`.
- Side panels (left media/projects, right inspector) are planned in
  `PORTING_PLAN.md` §9, not built.
- Living User Manual is v0.7 and marks unbuilt features **Planned**.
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
| 2026-12-24 | 3.3 | 12-clip timeline with audio track (2 passes) | 119–120/120 frames, 0 dropped, 4.8–5.0% CPU, 56.0–56.1 MB RAM |
| 2026-12-24 | 3.3 | 24-clip timeline with audio, 24 seeks (stress) | 120/120 frames, 0 dropped, 5.2% CPU, 58.7 MB RAM |
| 2026-12-24 | 3.3 | Live Nuru.app launch, autosave + idle CPU | `session.pfilm` (1 clip) + `viewer.json` written; idle CPU 3.9–4.2% (was 40.7%), RSS ≈ 121 MB |
| 2026-12-24 | 3.4 | LUT Library install + load sample | 133 LUTs in 12 categories; dramaticviolet loads, 47 frames, 0 dropped |
| 2026-12-24 | 3.5 | Preview quality, 4K LUT + grade (120 frames, 0 dropped) | full 4.45 ms avg; 1/2 (1920×1280) 2.00 ms; 1/4 (960×640) 1.77 ms; RAM 51–53 MB |
| 2026-12-24 | 5.1 | 4K export speed (× realtime) | 1.68× HEVC 10-bit (2.85 s) / 1.73× H.264 (2.78 s) |
| — | 7.4 | E2E Kioo → Nuru shoot workflow | pending |

## 2026-12-25 — Master roadmap restructured (`PLAN.md`), shared Kioo design tokens & parity blueprint (docs only)

- Created `PLAN.md` ordering Phases `0–6` (`[x]` archive pointers) through Phases `7–11`: `7` Kioo handoff + `PlayerScreen.swift` perf split, `8` shared Contact-Sheet theme + Clipchamp dual-rail modular workspace + 5 keymap presets (`DaVinci Resolve` default), `9` Power-User Media Pool grouping + Timeline Compound Groups + Voiceover Recorder + Multi-Display, `10` lightweight Photo Studio (`MetalFrameRenderer` reuse) + Kioo monitoring/photo parity, `11` Kioo-matched 8-chapter A4 Living Manual `v2.0` + 15-min real S5II soak (`/Users/baraka/Pictures/Lumix S5II/2026-12-19`).
- Added header pointer to `PORTING_PLAN.md` (Phase 0–6 historical archive).
- Added identical clean-room `docs/design/design-tokens.json` (`v1.0.0`) and `docs/design/DESIGN_SYSTEM.md` matching Kioo. Zero app source code touched; `cargo`/`swift` tests unchanged.

## 2026-12-25 — Slice 7.0 (`Nuru`): idle polling removed, off-`MainActor` analysis worker & `PlayerScreen.swift` split

- Added `FrameAnalysisWorker` in `macos-app/Sources/NuruPlayer/WorkspaceSupport.swift` (single serial `.utility` queue, `NSLock` in-flight guard, `15 Hz` cap while playing, `(revision, timeBucket, wantsScopes, wantsWipe)` deduplication when paused).
- Replaced `PlayerScreen.swift`'s unconditional `250 ms` idle polling loop with `.task(id: engine.isPlaying)` (returns immediately when paused) + event-driven `refreshOverlayAnalysis(isPlaying:)` on `frameRevision`, `showScopes`, `showWipe`, and play/stop transitions.
- Split `PlayerScreen.swift` (`3,208 → 1,949` lines) into `PlayerGradeBar.swift` (`444`), `PlayerTimelineView.swift` (`694`), and `PlayerSheets.swift` (`188`).
- Added unit test `testFrameAnalysisWorkerRunsOffMainAndDeduplicatesPausedFrames` in `WorkspaceSupportTests.swift`.

## 2026-12-25 — Slice 7.1 (`Nuru`): Kioo session parser & undoable rough-cut mapper in Rust core + UniFFI

- Added `core-rs/src/kioo_import.rs` supporting both `kioo_session_v1.json` (snake_case, incl. optional `photo_culls`/`look_recipes`) and legacy `KIOO_takes_*.json` (camelCase), `match_proxy_to_camera` (exact basename then `KIOO_`/`_PXY` stem, never guesses on ambiguity), `parse_delivery_canvas`, and `build_rough_cut` (`Circle` / `Circle+Keep`, excludes `Ng`, chronological, `Desqueeze` clamped `1.0..=3.0`, Swift `ClipLook`-compatible `look_json`, optional `bcam_file` on `Overlay(0)`).
- Wired `pub mod kioo_import` in `core-rs/src/lib.rs` and exported `KiooTakeInfo`, `KiooSessionInfo`, `KiooRoughCutInfo`, `parse_kioo_session`, and single-undo `ProjectHandle::import_kioo_rough_cut` in `core-rs/src/ffi.rs`.
- Added fixtures (`core-rs/tests/data/{KIOO_takes_sample,kioo_session_v1_sample}.json`), `core-rs/tests/kioo.rs` (3 tests), rebuilt UniFFI Swift bindings & `NuruCoreFFI.xcframework` via `./scripts/build-rust-macos.sh`, and added `testKiooSessionImportAndUndo` in `NuruBridgeTests.swift`.

## 2026-12-25 — Slice 7.2 (`Nuru`): 1-click Kioo ingest UI, Circle rough cut & zero-drift proxy relinker

- Added `macos-app/Sources/NuruPlayer/KiooHandoff.swift` (`KiooSessionLoader` for `kioo_session_v1.json` / `KIOO_takes_*.json` or folders up to 1 level deep, and `KiooProxyRelinker` matching exact `camera_file` basename then stripped `KIOO_`/`_PXY` stem across `.pfilm` `video`/`audio`/`narration`/`overlay` tracks with ambiguity rejection and duration guard, preserving timeline timing/look/rename with zero drift).
- Added `macos-app/Sources/NuruApp/KiooSheet.swift` (`Ingest & Relink` + `LAN Handoff` tabs), wired into `PlayerScreen.swift` (drag/drop & `openURLs` detection, single-undo `importKiooRoughCut`, `relinkKiooProxies`) and `PlayerTimelineView.swift` (`Tools → Kioo Session & LAN Handoff…`).
- Added `macos-app/Tests/NuruPlayerTests/KiooHandoffTests.swift` (**2/2 passed**). Updated `docs/manual/chapters/03_kioo_to_nuru.md` and rebuilt manual.

## 2026-12-25 — Slice 7.3 (`Nuru`): Metal GPU reference wipe & Bonjour `_nuru._tcp` LAN receiver

- Added GPU reference wipe modes (`splitLR`, `splitTB`, `diff`) to `RenderParameters.swift`, `MetalFrameRenderer.swift` (`picUV`, `ReferenceUniforms` at `buffer(1)`, `refTex` at `texture(3)`, `makeTexture(cgImage:)`, `renderCurrentPNG`), `PlayerRenderView.swift`, and interactive `ReferenceWipeOverlay` in `WorkspaceViews.swift` (+ `Tools → Reference Wipe` menu and Kioo session still loader).
- Added opt-in `KiooLanServer` (`macos-app/Sources/NuruPlayer/KiooLanServer.swift`): `NWListener` + Bonjour `_nuru._tcp`, OFF by default, port `49200`, 6-digit `X-Nuru-Token`, LAN/loopback-only peer filter, incremental TCP framing (8 MB cap), traversal guard, `POST /kioo/session`, `GET /kioo/luts`, `GET /kioo/luts?name=`, and `GET /kioo/reference`. Wired into `KiooSheet.swift` Tab 2 & `PlayerScreen.swift` with clean stop on terminate/disappear.
- Added `macos-app/Tests/NuruPlayerTests/KiooLanAndWipeTests.swift` (GPU readback tests for `splitLR`/`splitTB`/`diff`/`renderCurrentPNG` + loopback HTTP tests for auth, session POST, LUT list/download/traversal guard, reference PNG GET/404).
- Verified: `cargo test` **124/124 passed**, `swift test` **49/49 passed** (`46` `NuruPlayerTests` + `3` `NuruCoreTests`), `swift build` clean.

## 2026-12-25 — Phase 7 Gate PASSED (`Nuru` `7.3` ↔ live S22+ `Kioo` `6.11`)

- Added local `0600` command-bus hooks `kioo.lan.start`, `kioo.lan.status`, and `kioo.lan.stop` in `macos-app/Sources/NuruApp/PlayerScreen.swift` (`swift build` clean, `KiooLanAndWipeTests` **2/2 passed**).
- **Idle Perf (real S5II 10-bit HEVC Open-Gate clip `105241_video_05.MP4`)**: **`0.0%` CPU** (gate `< 2%`), **`134,976 KB` / `134,208 KB` (`~131 MB`) RSS** (gate `< 300 MB`).
- **Live Bonjour / LAN Round-Trip over S22+ `swlan0` hotspot (`10.226.232.197` ↔ macOS `10.226.232.138:49200`, Firewall disabled, token-paired)**:
  - **Bonjour `_nuru._tcp` discovery**: `dns-sd -B _nuru._tcp` resolved `Emmanuel’s MacBook Air` on `local.` (`if 1`, `if 11`); Kioo **`Scan LAN (_nuru._tcp)`** discovered **`Emmanuel’s MacBook Air · 10.226.232.138:49200`** live and auto-filled host/port.
  - **`POST /kioo/session`**: Kioo **`Send to Nuru`** delivered `kioo_session_v1.json` (`753 B`) → Nuru `kioo.lan.status` reported `received_count: 1` in `KiooInbox/`.
  - **`GET /kioo/luts` + download**: Kioo **`Fetch Nuru LUTs`** populated all **133 `.cube` LUTs**; tapping **`Apply mono-soft`** downloaded `mono-soft.cube` (`~970 KB`) and rendered live soft monochrome on the `DC-S5M2` feed (`21–28 FPS`).
  - **`GET /kioo/reference`**: Kioo **`Pull Reference Still`** downloaded Nuru's clean Metal-rendered PNG of `105241_video_05.MP4` (**`3,876,110 B`**, magic `89504e47`) and activated the `REF` ghost overlay live on the `DC-S5M2` feed.
  - **Stability**: **`ZERO_KIOO_CRASHES`** (only one unrelated Samsung `screencap` linker abort at `13:45:42` while screen was asleep). Cleaned up test inbox, temp files, `REF` overlay, and stopped `nuru`.

## 2026-12-25 — Phase 8 (`Nuru` Slices 8.1–8.4 + Gate PASSED)

- **Slice 8.1 — Shared Contact-Sheet Theme Engine**: Added `macos-app/Sources/NuruPlayer/NuruTheme.swift` (`Darkroom Film` default, `Warm Paper Light` with Film-Black `#11100F` viewer stage, 8 shared `NuruClipColorTag` colors, `NuruDesignTokens.load` JSON validator enforcing `backdrop_blur_over_video == false`, `NuruTypography` with `Archivo`/`JetBrains Mono`/`Permanent Marker` + `tnum` fallbacks, `NuruThemeStore`) and `macos-app/Sources/NuruApp/ThemeComponents.swift` (`KeycapChip`, `DarkroomStatBand`, `NuruHairline`).
- **Slice 8.2 — Clipchamp-Inspired Modular Shell**: Added `macos-app/Sources/NuruApp/ModularShellViews.swift` with dual 52 pt vertical icon rails, collapsible/resizable Sidebar 1 (`Media Pool`, `Audio`, `Titles`) & Sidebar 2 (`LUTs`, `Desqueeze`, `Color`, `Effects`, `Crop`, `Export`) via `SidebarResizeHandle`, floating opaque Viewer Framing/Open-Gate popover pill, compact `|< -5s ▶ +5s >|` transport bar with timeline zoom, and slim bottom `Details` bar. Zero backdrop blur over video.
- **Slice 8.3 — Workspaces, 3 Experience Modes & Export Dropdown**: Added `macos-app/Sources/NuruPlayer/WorkspaceConfig.swift` (`YouTube 16:9`, `Social 9:16·4:5`, `Open Gate 3:2`, `Photo Studio`; `Essential` / `Creator` / `Cinema Pro` matching Kioo; `QuickExportPreset` `480p`/`720p`/`1080p`/`4K UHD`/`GIF`/`10-bit Master`; persisted `ShellLayoutPreferences`). Replaced `Export` menu chrome with a crisp amber `Export ▾` popover passing `sizeId`/`targetWidth`/`targetHeight` into `ExportRequest`.
- **Slice 8.4 — 5 Selectable Keyboard Shortcut Presets**: Added `macos-app/Sources/NuruPlayer/KeymapManager.swift` (`DaVinci Resolve` default, `Final Cut Pro`, `Premiere Pro`, `CapCut`, `Custom` overrides persisted without mutating built-in tables, matching `DESIGN_SYSTEM.md` §3) and `macos-app/Sources/NuruApp/KeymapSheet.swift` searchable `?` cheat sheet & keycap rebinding. Replaced conflicting inline `.keyboardShortcut` modifiers with a single local `NSEvent` keyDown monitor skipping text inputs & sheets (and guarding `⌘M` outside Premiere). Added backward-compatible `TimelineMarker` persistence to `SessionStore.swift` + diamond markers on the timeline.
- **Manual & Quick Guide**: Updated `QuickGuideView.swift`, `docs/manual/chapters/04_shortcuts_help.md`, `docs/manual/chapters/05_player.md`, and `docs/manual/scripts/build_manual.py` (`v1.0`). Rebuilt `docs/manual/build/Nuru-User-Manual-v1.html` (`812 KB`) and `.pdf` (`1212 KB`).
- **Tests**: Added `macos-app/Tests/NuruPlayerTests/Phase8WorkspaceTests.swift` (5 tests) and `testPausedSeekBumpsFrameRevisionWhenSettled` in `macos-app/Tests/NuruPlayerTests/PlaybackPipelineTests.swift`. Verified: `cargo test` **124/124 passed**, `swift test` **55/55 passed** (`52` `NuruPlayerTests` + `3` `NuruCoreTests`, 0 failures).
- **Paused-seek fix**: Slice 7.0 stopped polling `syncClock()` while paused, so `pausedRedrawTicks` was never drained after async `AVPlayer.seek(...)` completed — leaving the viewer black until another SwiftUI update. Added `seekGeneration` and `notifyPausedFrameSettled(for:generation:remainingRetries:)` completion callbacks in `macos-app/Sources/NuruPlayer/VideoPlaybackEngine.swift` (plus populating `stats.pixelFormatName`/`isTenBit`/dimensions on the first paused `copyPixelBuffer(at:)`), and marked `VideoPlaybackEngine` `@unchecked Sendable` to satisfy Swift 6 strict concurrency.
- **Phase 8 Gate (live release `macos-app/build/Nuru.app` on real S5II `3840×2560` 10-bit HEVC Open-Gate footage + paired S22+ `Kioo`)**:
  - Verified live command-bus hooks (`ui.state`, `theme.set`, `workspace.set`, `mode.set`, `keymap.set`) across all 4 workspaces (`social_vertical` `0.5625`, `open_gate_3_2` `nil`, `photo_studio` `1.5`, `youtube_16_9` `1.7778`), 3 modes (`essential`, `creator`, `cinema_pro`), and 5 keymap presets.
  - Visual polish pass after live screenshot inspection fixed `Titles` rail truncation, amber `Export ▾` button contrast (popover), scoped amber slider tint (keeping `Reference Wipe` legible in `Warm Paper Light`), and zoom control padding.
  - Retry livecheck v4 (`nuru_darkroom_film_v4.png`, `nuru_warm_paper_light_v4.png`, PID `91758`):
    - **`Darkroom Film` (paused seek `t=2.0 s`, before any theme switch)**: decoded S5II frame visible immediately (`16:9 · 9 clips · 3840×2560 · x420 (10-bit biplanar video range) (10-bit) · 2.8 ms/frame · frames 3 · dropped 0`), crisp amber `Export ▾`, untruncated `Titles` rail.
    - **Playback + `Warm Paper Light`**: `play` → 1.5 s → `pause` advanced playhead `2.0 → 3.360 s`; `Warm Paper Light` kept the Film-Black viewer stage (`0.8 ms/frame · frames 46 · dropped 0`), crisp Developer Ink text, Film-Black stat band, and legible `Reference Wipe` dropdown.
    - **Idle Perf (paused after playback, 3 s settle)**: **`0.1%` / `0.6%` CPU** (gate `< 2%`), **`151,552` / `164,016 KB` (`~148–160 MB`) RSS** (gate `< 300 MB`).
  - **Paired S22+ `Kioo` livecheck (`R3CT30SFQKM` / `SM-S906B`)**: launched `com.lumix.lumix_monitor/.MainActivity` cleanly (`kioo_s22_live.png`, zero `AndroidRuntime` errors) and verified side-by-side Contact-Sheet parity (Darkroom Film surfaces, Amber `#E6A740` active rail highlights, Film-Black stage, monospace `tnum` readouts, zero blur over video). Camera was offline during capture (`Probing 192.168.54.1…`).
  - Cleaned up temporary `nuru.commandBusEnabled` default, verified `nuru.sock` removed, restored `darkroom_film` / `youtube_16_9` / `creator` / `davinci_resolve`, and stopped `nuru`.

## 2026-12-25 — Slices 8.5–8.6 live verification + follow-up fixes

- Livecheck of the installed `Nuru.app` on real S5II 4K 10-bit footage through the isolated command bus: `⌘Z` / `⇧⌘Z`, `⌘A` (Selected 3 clips), `⌘D`, `⌘C` / `⌘V` / `⌘X`, `⌫` / `⇧⌫`, `Esc`, `⌥⌘C` / `⌥⌘V`, zoom `⌘=` / `⌘-` / `⌘0`, Eye / Mute / Solo / Lock, `+ Video` / `+ Audio` tracks, cross-track drag, Blade tool split, Close Gaps, dB pill (`audio[1].gain_db = 5.04`), autosave and recovery. Screenshots checked in Darkroom Film at 1440×900 and Warm Paper Light / Darkroom Film at 1200×788.
- Fixes from the livecheck: startup paused frame stays visible (`notifyPausedFrameSettled` retries 20×0.12 s); stats band counts V1 + overlay clips and no longer duplicates `10-bit`; timeline modifier clicks read `NSApp.currentEvent?.modifierFlags`; `NuruTextResponderRouter` checks attached sheets and field editors and routes undo/redo through the responder `UndoManager` while never posting timeline commands behind a sheet. Text-field `⌘Z` inside the `?` sheet still does not undo (limitation).
- Stacked V1+V2+audio export fixed: instruction ranges use one rounded 600-tick clock (a 1/600 s gap made `AVAssetReaderVideoCompositionOutput` fail with `AVErrorInvalidVideoComposition -11841`), layers are aspect-fitted into the render canvas, and occlusion culling skips lower layers only when the top layer is full-canvas and opaque. `testStackedOverlayAndAudioMixExport` passes (V1 `209/39/42`, V2 `38/51/209`, side `209/39/42`, audio track present).
- Perf on real 4K 10-bit HEVC (release app): idle **0.0 % CPU**, RSS **215,696 KB**; playing V1-only **52–56 % CPU**, RSS ~220 MB; V1+V2 stacked **58–66 % CPU**, RSS ~239 MB; **0 dropped frames**. Idle and RAM pass; full-app playback CPU (~50–60 %) exceeds the `<10 %` gate target (SwiftUI `PlayerScreen.body` updates dominate the `sample` profile; benchmark harness `~8.4 %`). Tracked as a Phase 11 risk.
- Not verified live: modifier-click multi-select (computer tool limitation), fade / trim handle drags, sheet text undo.

## 2026-12-25 — Phase 9 (Slices 9.0–9.4)

- **9.0 Speed pack:** `PlaybackGate` + bounded `BlockingWork` queue (max 2; thumbnails, waveforms, scrub pages wait while playing and run on pause), `keepAllTracks` live hide/show via `VideoPlaybackEngine.CompositionPlan` (same `AVPlayerItem`, same `AVMutableComposition`; tested), paged JPEG `ScrubCache` + ruler hover skim line / preview, `⇧S` audio scrub snippets (`AudioEngineMixer.scrubPreview`), 120,000-tick `FrameGrid` (23.976 / 29.97 / 59.94 / 119.88 = 5005 / 4004 / 2002 / 1001 ticks per frame, zero drift at 1001 s), `StallGuard`. `SpeedPackTests` **5/5 passed**.
- **9.1 Media Pool grouping engine:** `MediaPoolOrganizer` groups by Time Session, Media Type, Kioo Rating, Lens/Aspect, 8 shared color tags and Smart Bins; batch rename tokens `{name}` `{session}` `{type}` `{rating}` `{date}` `{n}` / `{n:03}`; APFS `clonefile` export and Dual Views. `MediaPoolTests` **5/5 passed**; real corpus `/Users/baraka/Pictures/Lumix S5II/2026-12-19`: **551 items (25 video, 526 photo), 23 time sessions**, aspects include `3:2 Open Gate`, `3:2 Open Gate · HELIOS`, `3:2 Open Gate · SL 35mm F2.0 STM SE`, `4:5`. Sidebar UI for the organizer is not wired yet.
- **9.2 Clip groups:** `core-rs` `ClipGroup` / `groups` in `.pfilm`, FFI `group_clips` / `ungroup_clips` (one undo step, single-group membership, prune on delete); `cargo test` core **117 passed** and `groups` **3/3**; Swift timeline Group / Ungroup buttons, group chips (`Group 1 [▶1 · 🖼1 · ↻1]`), 8-color clip borders; batch grade paste and batch delete loop over the selection. Deferred from the 9.2 list: Sticky Edges, Freeze Frame, Reverse Clip, Speed Ramps, hover gap trash, live track VU meters, Auto-Ducking, 3-band EQ + Voice Isolation, `-14 LUFS` export.
- **9.3 Voiceover recorder:** `VoiceRecorder` (AVAudioEngine tap → AVAudioConverter → 48 kHz mono 16-bit WAV), peak/RMS levels + CLIP warning, 3-2-1 countdown, conservative headphone monitor guard, Audio sidebar Record VO / Stop controls, saves to `Application Support/Nuru/Narration` and adds the finished take to Narration at the playhead; `NSMicrophoneUsageDescription` added. `VoiceAndDisplayTests` **4/4 passed** (WAV format / levels / countdown / display policy). Live microphone capture not exercised in this pass.
- **9.4 Clean Feed:** `CleanFeedController` borderless full-screen 10-bit Metal `PlayerRenderView` on Display 2, follows engine updates, detects unplug via `didChangeScreenParametersNotification` and falls back to the main window with a message; `PlayerRenderView` shares the newest frame between main viewer and Clean Feed; **Clean Feed** timeline toolbar button. Detachable Scopes / Media Pool windows are not implemented. This Mac reports **2 screens**; a live Display 2 window pass was not run.
- **Checks:** `swift build` clean; `--filter "VoiceAndDisplayTests|SpeedPackTests|MediaPoolTests|TimelineStackingAndShortcutsTests"` **19/19 passed**; `ExportTests/testStackedOverlayAndAudioMixExport` passed (earlier run after the composition fix).
- **Gate status:** automated parts pass (real shoot sorting, group undo/redo, VO WAV). Live VO take and the Display 2 Clean Feed window check are pending, so the Phase 9 gate stays open.

## 2026-12-26 — Experience-mode fast path, performance warnings, manual screenshots and tutorials

- **Essential is a fast edit mode:** fixed 1/4 Metal preview, compact engine updates (frame counters publish at 10 Hz), no filmstrip thumbnails, no waveform generation, no ruler hover skimming or audible scrubbing, no scopes/wipe analysis, no dropped-frame polling while playing, Effects reset and hidden, no Clean Feed, no extra track tools, and Clean Feed closes if the mode changes. Quick Export lists 1080p / 720p / 480p; Advanced Export remains available and renders full quality.
- **Essential budget:** `ProjectHandle.set_essential_limits` in `core-rs` allows at most 2 picture-lane clips (video, stills, titles) and 2 separate audio clips (Audio 1–4 + Narration; camera audio inside a video clip is part of that clip). Any add, paste, duplicate or split that would exceed the budget is rejected in the core with one message. Existing larger projects are never truncated: `applyExperienceMode` refuses the switch, stays in Creator / Cinema Pro and shows `This project exceeds the Essential limit. Use Creator or Cinema Pro.` Switching off clears the limit. `canUndo` / `canRedo` do not step into a snapshot over the budget. Basic edits, colour grade, LUTs, crop and volume still work inside the budget.
- **Creator is the middle ground:** 1/2 preview by default, multi-track, titles, templates, effects, Group, all quick Export targets, full preview quality selectable. No desqueeze, scopes, wipe or Clean Feed.
- **Cinema Pro keeps every tool:** desqueeze (Anam.), effects, scopes, wipe, Clean Feed, Kioo, Local AI, voiceover, Full preview by default.
- **Warnings:** each mode button has a tooltip and accessibility hint (`performanceNote`); the Details bar shows the current mode's warning. Strings: Essential `Lightest preview · 2 picture + 2 audio clips · no desqueeze`; Creator `Balanced preview · more tracks and effects can slow playback`; Cinema Pro `All tools · full preview uses more power`.
- **Desqueeze in Essential:** hidden from the right rail and the framing pill; `D` and `setDesqueeze` are ignored; exports strip per-clip `desqueezeFactor` to 1.0.
- **Tests:** `ModePerformanceTests` 3/3 passed (mode budgets/preview defaults, core 2+2 limit with undo/redo and grade/volume edits, compact engine still counts frames). Combined run with `Phase8WorkspaceTests` (5) and `testStackedOverlayAndAudioMixExport` (1): **9/9 passed**. Full `cargo test` stayed green after the new FFI method.
- **Live app checks:** installed the rebuilt `Nuru.app`, launched with the synthetic two-picture + music + narration project in an isolated home, set Essential (`mode=essential`, `preview=quarter`), Creator (`mode=creator`, `preview=half`) and Cinema Pro (`mode=cinema_pro`, `preview=full`); screenshots taken from the real window at 1366×897. Attempting `mode.set essential` on a 3-picture project was refused. The footer showed the Essential budget and the mode warning; no menu or route was truncated.
- **Manual:** new chapter `06_experience_modes_and_tutorials.md` with three real app screenshots, the comparison / warning table, a mode-switch safety section and step-by-step tutorials for Essential, Creator and Cinema Pro; Quick Guide in-app text, README, chapters 01, 04 and 05 updated; `build_manual.py` now embeds PNG/JPG screenshots as data URIs; HTML and A4 PDF rebuilt.
- **Measured (short synthetic check):** rebuilt app on a 960×540 project (2 video + music + narration) while playing: Essential **15.8 % CPU**, Creator **39.8 % CPU**, RSS **135 MB**, 0 dropped frames (sampled with `top`, app total). Not yet measured on real 4K media in Essential. Live GUI slider/button clicks in the rebuilt app and a live Export click from Essential were not tested; mode changes and screenshots were checked live.

## 2026-12-27 — Kioo 7.5 Parity: Shoot Catalog, Time-of-Day Grouping, Universal Sort & CloudSync

- **`core-rs/src/kioo_import.rs`**: Added optional `shoot_catalog: Option<Value>` on `KiooSession` so `kioo_session_v1.json` carries Shoot Days, Multi-Day Parent Events, Chapter Windows, and Genre tags cleanly.
- **`macos-app/Sources/NuruPlayer/ShootCatalogParity.swift`**: Added 10 built-in pro event presets matching Kioo verbatim (`Wedding`, `Church / Sabbath`, `Portrait & Studio`, `Corporate & Conference`, `Documentary & Travel`, `Sports & Action`, `Concert & Stage`, `Commercial & Product`, `Real Estate & Architecture`, `Family & Celebration`), 7 `NuruTimeOfDayBucket` slots (`Dawn`, `Morning`, `Midday`, `Afternoon`, `Golden Hour`, `Evening`, `Night`), 9 `NuruShootGenre` tags with aspect/time suggestions, `MediaSortOrder` (`Newest`/`Oldest`/`Name`/`Size`), `KiooShootCatalog` (`kioo_session_v1.json` auto-loader + timestamp chapter window auto-match), and `NuruCloudSyncExporter` (Google Drive for Desktop auto-detection, APFS clone originals + native ImageIO 2048 px JPEG-86 client web renditions, duplicate skip).
- **`MediaPoolOrganizer.swift` / `MediaOrganizerModel.swift` / `OrganizerViews.swift`**: Added `.calendarDate`, `.partOfDay`, `.hourOfDay`, `.shootChapter`, and `.genre` group dimensions; `CloudSync` scan exclusion; universal `arrow.up.arrow.down` Sort button; `Start Shoot Preset` menu; per-item `Tag Genre` menu; and CloudSync strip (`Pick Folder…`, `Sync`, `Reveal in Finder`).
- **Checks**: `cargo test` **119 + 13 passed** (`0.30s`); `swift test` **0 failures** (incl. `ShootCatalogAndCloudSyncTests` **5/5** in `0.063s`).

## 2026-12-27 — Stabilization live check and export fix for long clips

- **`VideoExporter.swift`:** Native export now skips non-IOSurface pad samples from `AVAssetReader`. When a clip is longer than its source video track (e.g. a 3.0 s container/audio duration against a 2.961 s, 71-frame video track), the reader emits a black pad sample without an IOSurface at the track end; Metal cannot wrap it and export failed with `Could not wrap the pixel buffer (plane 0, code -6660)`. Export drops the pad, keeps the last real frame, logs `Export: skipped N non-Metal pad sample(s) at clip end`, and errors if no writable frame exists.
- **Regression test:** `ExportTests.testExportS5II1080pWithStandardStabilization` (3.0 s `S5II_1080p_10bit_422.MOV`, Standard stabilization, 16:9 crop, camera audio mix) writes 71 frames at 1920×1080 for ~3.0 s with visible picture. `ExportTests` 9/9; full Swift suite **114 + 3 passed, 0 failures**.
- **Live check (built `Nuru.app`, recovered 1-clip project):** Effects inspector showed Off / Light / Standard / Strong; Light, Standard and Strong label `Crop 4% / 8% / 12% each side`. Preview colour-bar boundaries moved from `[451,559,667,775,882]` (Off) to `[433,550,667,784,901]` (1.087×), `[413,540,667,794,920]` (1.176×) and `[383,525,667,809,950]` (1.316×), matching the zoom formula. Standard export to `MP4 · H.264` produced `1920×1080`, 71 frames, `2.96 s`, `3.3 MB`, H.264 + AAC stereo 48 kHz in 0.51 s (5.82× realtime); exported frame bar boundaries `[210,586,962,1338,1714]` match the 1.176× Standard crop (source `[320,640,960,1280,1600]`), and frame 70 still has picture. Diagnostics logged `skipped 1 non-Metal pad sample(s) at clip end`.

## 2026-12-27 — Phase 12 (Slices 12.1 + 12.2) Livecheck & Efficiency Hardening

- **Fixes applied:**
  - **Global `CropParameters` passthrough on compositor paths:** `VideoExporter.swift` now sets `passthrough.crop = request.settings.crop` and downscales `videoComp.renderSize` when `crop.aspect == nil && !desqueeze.isActive && (outputWidth < sourceWidth || outputHeight < sourceHeight)`. `PlayerRenderView.swift` and `VideoPlaybackEngine.captureCurrentFramePNG` now preserve `crop` when `isUsingMetalCompositor` is true. Added `64RGBAHalf` description in `FrameFormat.describe`.
  - **Lazy transition targets (`MetalFrameRenderer.swift`):** Split `CompositorTexturePool` into `pingPong(width:height:)` and lazy `transitionTargets(width:height:)` so `transA`/`transB` allocate only when a transition is active.
  - **Bounded & deduplicated `ReversePlaybackCache.swift`:** Added `maxMemoryBytes = 180 MB`, changed defaults to `chunkDuration = 0.4` / `maxCachedChunks = 2`, added per-plane byte accounting fallback, per-URL `AVURLAsset` caching, and `DispatchGroup` in-flight decode deduplication.
  - **Inline overlapping V1 transition A/B audio fix (`VideoPlaybackEngine.swift`):** Allocated `audioTrackByKey[trackKey]` matching `trackByIndex[trackKey]` in `makeCompositionPlan`. Previously, overlapping clips on `lane == 0` inserted audio into one track, shifting duration from `3.7 s` to `4.5 s` and causing `videoComposition.isValid == FALSE` (`0` frames delivered on `A1-Comp-2Layer-Trans`).
- **Harness & regression tests:** Added `--livecheck-phase12` (`macos-app/Sources/NuruBench/Phase12Livecheck.swift` + hook in `main.swift`) and 4 new tests in `MetalCompositorTests.swift` (`testMultiLayerExportRespectsGlobalCropParameters`, `testReversePlaybackCacheMemoryBudgetAndConcurrentDedup`, `testLiveEngineCompositorPlaybackAndCaptureFrame`, `testInlineOverlappingTransitionCompositionIsValidAndDeliversFrames`).
- **Verified results (real 4K 10-bit S5II `P1011097.MP4` + `101735_video_01.MP4` + `VLog_to_V709_forV35_ver100.cube`):**
  - `cargo test --release -- --nocapture`: **122/122 passed** (`evaluate_frame(6 keyframed layers)` avg **`3.47 µs`**, budget `< 50 µs`).
  - `swift test`: **133/133 passed** (`130` `NuruPlayerTests` incl. `14/14` `MetalCompositorTests` + `3/3` `EditStressTests`, plus `3` `NuruCoreTests`, `0` failures, `34.09 s`).
  - `nuru-bench --livecheck-phase12`: **ALL PASS**
    - `A0-V1-FastPath`: `x420` 10-bit, `72/72` frames, `7.77/13.89 ms`, `dropped=0`, **`cpu=9.1%`**, `rss=68.5 MB`, `peak=70.9 MB`, capture `3840×2560`
    - `A1-Comp-2Layer-Trans`: `64RGBAHalf`, `73/73` frames, **`3.49/13.53 ms`**, `dropped=0`, `cpu=17.2%`, `rss=151.3 MB`, `peak=182.6 MB`, capture `3840×2160`
    - `A2-Comp-3Layer-4K`: `64RGBAHalf`, `75/75` frames, **`4.44/15.83 ms`**, `dropped=0`, **`cpu=19.3%`** (above `< 15.0%` target at full 3×`3840×2560` 10-bit HEVC + 240 Hz bench poll; kept full 16-bit float pipeline and noted for Slice 12.7 preview/V2+ proxy tuning), `rss=163.5 MB`, `peak=211.5 MB`
    - `B1-Export-HEVC10`: `3840×2560`, `66` frames, **`1.21× realtime`**, `6.7 MB`, `ffprobe`: `hevc`, `Main 10`, `yuv420p10le`, `bt709`/`bt709`/`bt709`
    - `B2-Export-9x16`: **`1440×2560`** (`0.5625`), `66` frames, **`3.12× realtime`**, `3.7 MB`, `ffprobe`: `h264`, `High`, `yuv420p`, `bt709`/`bt709`/`bt709`
    - `C1-ReverseCache`: **`25/25` hits**, `lookup avg/max=28.8/166.4 ms`, `maxChunks=1`, `maxBytes=337.6 MB` (single 4K `x420` chunk), `rss=85.9→80.5→80.5 MB`
    - `C2-Reverse-Live`: `64RGBAHalf`, `47/47` frames, `4.24/17.61 ms`, `dropped=0`, `cpu=25.8%`, `rss=39.4 MB`
    - `D1-Capture-V1`: `3840×2560` (`1.5000`); `D2-Capture-Comp-16x9`: `3840×2160` (`1.7778`)
    - `E-Soak-100x4K`: `3840×2560`, `avg/max=9.46/23.07 ms`, **`rss=116.5→114.6→114.6 MB (delta=-1.9 MB)`**, `peak=211.5 MB`
  - V1 regression benchmarks: `timeline-benchmark.sh` **`120/120` frames, `5.47/17.71 ms`, `dropped=0`, `scrub avg=13.9 ms`, `CPU=9.1%`, `peak=55.4 MB`**; `export-benchmark.sh` HEVC 10-bit **`1.67×`**, H.264 **`1.72×`**.
  - Packaged release `Nuru.app` (`0.5.1 (6)`): `smoke-installed.sh` passed with `P1011097.MP4`, idle **`0.0%` CPU**, **`177 MB` RSS** (3 samples after 6 s settle), diagnostics log updated, zero `Nuru-*.ips` crash reports.

## 2026-12-27 — Slice 12.3a Creator/Cinema Pro UI integration

- **Core:** `ClipInfo.reversed` exposed over UniFFI (bindings/XCFramework rebuilt); `clip_info_exposes_reversed_flag` test also covers bookmarks and `aspect_presets`. `cargo test --release` 90/90 lib tests pass.
- **UI (`Phase12UI.swift`, non-Essential only):** ruler Bookmarks/Beat Pins (`⌥M`, toolbar Pin, click-to-seek, context-menu remove, `120000` ticks/s); Capture Frame (`⌥⌘P`, PNG in App Support `Nuru/Captures` + 2 s V2 still); live Reverse toggle (`⌥R`, context menu, mapped to `TimelineClip.reversed` so the compositor path is used); canvas menu driven by `aspectPresets()`; `ViewerLayerStageOverlay` (drag/scale/rotate, centre/edge snap, one undo group per drag); `KeyframeEditorView` (diamond toggle, easing popover, numeric readout); ms/frame timecode toggle.
- **Known limits:** overlay box assumes half-stage at scale 1; overlay transform sampled mid-clip; deferred items listed in PLAN.md. `swift test` 130 + 3 pass, `swift build` clean.
- **Follow-up completion (Slice 12.3a):** Added `timelineExpanded` toggle (`PlayerScreen.swift`, `PlayerTimelineView.swift`: row heights 46/40→62/52, max content height 210→420) and inline diamond keyframe markers on video clip cards (`clipKeyframeFractions(clipId:duration:)` in `Phase12UI.swift`, rendered at the bottom edge of non-Essential clip cards). Confirmed Finder drag-and-drop onto lanes (`.dropDestination(for: URL.self)` in `PlayerTimelineView.swift`) and numeric readouts beside sliders (`inspectorSlider`, `inspectorFXSlider`, `audioEqSlider`, volume in `ModularShellViews.swift`) already exist.

- **2026-12-28 — Follow-up slice: crash reporting, onboarding, accessibility, perf CI, handoff verify script**
  - Added `macos-app/Sources/NuruApp/CrashReporter.swift` (uncaught exception + signal handlers, local log, export/clear) wired into `NuruApp.init`.
  - Added `macos-app/Sources/NuruApp/NuruOnboardingView.swift` (first-run welcome sheet, UserDefaults-gated) shown from PlayerScreen.
  - Added accessibility label to Nuru main window.
  - Added perf smoke step to `.github/workflows/ci.yml` (nuru-bench build).
  - Added `scripts/verify-handoff.sh` cross-repo contract verification.
  - Checks: swift build + swift test pass; verify-handoff.sh prints HANDOFF CONTRACT OK.

## 2026-12-28 — S5 II LUT & recipe collection v1 (100 entries)

- **Catalog:** added `scripts/build_lut_collection.py` as the single generator for
  `data/lut_collection_v1.json` and `docs/lut-collection.md`: 100 unique entries
  (Official & Technical 10, Film Emulation 25, Cinematic & Moody 20, Travel /
  Street / Everyday 15, Black & White 10, In-Camera S5II Recipes 20; 79 LUT,
  17 Recipe, 4 Hybrid; 96 Free, 4 Paid). Kioo's `lut_collection_data.dart` and
  `kS5iiRecipes` are emitted from the same script.
- **Fetch script:** `scripts/fetch-luts.sh` now also installs Panasonic VARICAM
  33-point E-E pack (35 cubes), Panasonic Creator's LUTs (9), PhotosByZack pack
  (20), Bransford Media V-Log → Rec.709 (33-point only; 65-point cube skipped)
  and the V-Log Alchemy S5II Standard → V-Log adapter, and copies the catalog
  into `_catalog/`. Clean temp-dir run: **199 cubes**, exit 0, 12 categories.
- **Not auto-fetched by design:** LumiLUTs (paid $9), Born Graded (V-Log `.cube`
  generated client-side), CINECOLOR ($0 checkout/email), LUMIX Lab in-app LUTs.
- **Docs:** `docs/luts.md` and `docs/manual/chapters/05_feature_reference.md`
  updated (199 LUTs, collection summary, 33/65-point caveat).
- **Not verified:** no S5 II body test of the 20 recipes, 4 Hybrid My Photo
  Style + LUT flows, LUT opacity/grain or the fw 3.1 39-slot menu; previews for
  original recipes are reference links only.

## 2026-12-28 — LUT creator expansion v2 (165 entries, creator links, new doc)

- **Catalog:** `scripts/build_lut_collection.py` now emits 165 unique entries:
  Official 15, Film 37, Cinematic 36, Travel 21, B&W 12, **Skin Tone & Melanin
  24**, Recipes 20 (144 LUT, 17 Recipe, 4 Hybrid; 93 auto-fetched). Every entry
  carries `creator_name`, `creator_youtube`, `creator_instagram`,
  `creator_website` (also nested as `creator` in JSON): 28 creators/sources,
  15 with a verified YouTube channel.
- **New entries (65):** CameraRig / Sven Bayer 15 (Buy Me a Coffee $0 and 2 paid,
  Cloudflare cart — catalog-only), Gabrielle Blackwood GB LUTs 8 (Blue Mahoe,
  Cinnamon, Hazelnut 65-point; Dark Pecan, Dark Pecan II, Dark Syrup, Tawny,
  Caramel 33-point), Ross & His JPEGs 14 (direct `/s/*.cube`, 33-point, header
  base tags checked), IWLTBAP 9 V-Log L 33-point, Kobbyshots ISL (16-point),
  Sirmee 2, Slammy Photography 6, Prince Meyson 2, Waqas Qazi, Caleb Hoover,
  Dunna Did It, Jamie Fenn 2, Cullen Kelly, Gerald Undone, Leeming LUT Pro.
- **Dedicated LUT doc:** new `docs/luts-creators.md` groups every entry by
  creator with YouTube / Instagram / website links, an index table and a
  "Checked but not added" list (Frame 7 Creative 404, David Ifaola presets,
  The Lazy Filmmaker node tree, Director Qim unverified prices/files, Joo.Works
  iPhone-only, Ross's 3 product pages returning 404).
- **Fetch script:** `scripts/fetch-luts.sh` adds GB 33-point pack + Caramel
  (5, `Skin Tone`), IWLTBAP free pack V-Log folder (9, `Cinematic`) and Ross &
  His JPEGs (14: Film stocks 7, Travel & Nature 5, Black & White 2), with licence
  notes; 65-point GB pack, CameraRig, Kobbyshots and checkout/email items stay
  manual. Clean temp run: **227 cubes**, 13 categories, exit 0.
- **Docs:** `docs/luts.md`, `README.md`, manual chapters 01/02/05 updated.
- **Not verified:** CameraRig, Sirmee, Slammy, Prince Meyson, Waqas Qazi, Caleb
  Hoover, Dunna Did It, Jamie Fenn, Cullen Kelly, Gerald Undone and Leeming files
  were not downloaded (Cloudflare/checkout/email/paid), so their file names,
  grid sizes and base profiles are marked as not stated. Director Qim and three
  Ross LUTs (Classic Negative, Astia, Classic Chrome) are not added.

## 2026-12-28 — LUT doc pass: category grouping + creator recommendations

- **No deletions:** the catalog stays at 165 entries (items 1–165); items 21–40
  (Batch 2: PhotosByZack 21–25, LumiLUTs 26–29, Born Graded 30–35, EditClips
  cinematic 36–40) remain in place with their numbers.
- **Recommendations:** new `recommendation` field on every entry (empty when the
  source publishes none). 41 entries carry a specific recommendation:
  PhotosByZack (15: Like709 + NR −1, sharpness −1, grain Low, colour noise Off),
  LumiLUTs (4: Standard/Rec.709, 80–90% opacity), Born Graded (9: V-Log version,
  +0.7 to +1.0 EV) and 13 individual entries (CINECOLOR, Faded Summer, VARICAM
  BandW HiCon, Ross Daisy/Ash/BONBOA/Autumn/Winter, IWLTBAP 9110, Dunna ETTR,
  Gerald Undone, Leeming LUT Pro, Jamie Fenn DWG). Batch 2 alone: 15 of 20 items.
- **`docs/lut-collection.md`:** detailed cards are now grouped by category
  (`### Category (n entries)`), with a new "Creator recommendations at a glance
  (exposure / profile)" table before the creator index and a "Creator
  recommendation" line on each card that has one. Master table columns unchanged.
- **`docs/luts-creators.md`:** added a "Categories in the catalog" index table
  (entries + item numbers) and a "Creator recommendation" column in every
  per-creator table.
- **Docs:** `docs/luts.md` and manual chapter 05 updated; Nuru manual rebuilt.
- **Not verified:** no live S5 II exposure tests; recommendations come from the
  creator pages/READMEs checked earlier, and generic exposure lines are still
  S5 II guidance, not creator-specific advice.

- **2026-12-28 — LUT wave v3: V-Log conversions, ARRI looks, presets & grades (191 entries, 265 installed)**
  - Added `scripts/build_log_converters.py` (self-checking, 33-point `.cube`, V-Log input) and generated `data/converters/VLOGSLOG.cube` (V-Log/V-Gamut → S-Log3/S-Gamut3.Cine; 18% grey 0.423 → 0.411) and `data/converters/VLOGLOGC.cube` (V-Log/V-Gamut → ARRI LogC3/AWG3 EI 800; 18% grey → 0.391). Neutral grey stays neutral; 35,937 data rows each.
  - Extended `scripts/build_lut_collection.py`: **191 entries** — Official 15, Convert 7, ARRI 9, Film 37, Cinematic 35, Travel 21, B&W 12, Skin 24, Presets & Grades 11, Recipes 20; types LUT 159, Recipe 17, Hybrid 4, Preset 6, Grade 5; 46 creators/sources (22 with YouTube), 53 recommendations. New entries: Nuru V-Log→S-Log3 and V-Log→LogC3, OFFWHITECOLOR V-Log→S-Log3 (paid), ARRI LogC3/LogC4 LUT Packages, ARRI Look Library (LogC3 to Rec.709, LogC3 log-to-log, LogC4 log-to-log 65-pt), LutCalc, Nick Driftwood V-Log→LogC3 (Facebook group) and free 35-LUT V-Log pack (ZIP verified), V-Log Alchemy ARRI Classic 709, Phantom LUTs ARRI Look 5 Pack, Filmkit V-Log LUTs, Emotive Color GHAlex, ALLRAD FILM_Pacific + 27 LUMIX presets, PhotoEtMac S5 II profiles, Kroma Pro S5 II DNG profiles, Visual Park LUMIX Color Palette, Monsieur Camera S5 II/X photo presets, Juan Melara FilmUnlimited, Tom Bolles CinePrint35, HueCraft DCTL Film System, Filmy PowerGrade, GRAINLAB35 PowerGrade. CameraRig ARRI entries moved to ARRI & Alexa Looks.
  - Regenerated `docs/lut-collection.md` (cards grouped by category, type note under the master table), `docs/luts-creators.md`, `data/lut_collection_v1.json`, Kioo `lib/models/lut_collection_data.dart` and `kS5iiRecipes`; rewrote `docs/luts.md` (265 installed LUTs in 14 categories, conversion/ARRI workflow table, 191-entry catalog, sources, non-auto-fetched list); updated `README.md`, manual chapters 01/02/05, `PLAN.md`; rebuilt the Nuru manual.
  - `scripts/fetch-luts.sh`: sections 13–15 — generate Nuru converters into Log conversions (`VLOGSLOG.cube`, `VLOGLOGC.cube`), V-Log Alchemy ARRI Classic 709 into ARRI & Alexa, 35 Nick Driftwood Real Time LUTs into Cinematic (33-point + INPUT: V-Log checked); licence notes written. Clean temp run: **265 cubes, 14 categories**, exit 0 (ARRI & Alexa 1, Cinematic 64, Log conversions 17).
  - Checks: generator asserts pass; converter self-check passes; `bash -n` OK; clean fetch exit 0. Kioo: analyze + targeted tests run separately (see Kioo STATUS_LOG).
  - Not verified: original converters and ARRI pipeline not tested on an S5 II body; ARRI ZIP contents verified (87 looks 33-pt to Rec.709, 87 looks 33-pt LogC3 log-to-log, 87 looks 65-pt LogC4, 48-cube LogC3 package, 22-cube LogC4 package) but not rendered; OFFWHITECOLOR, ALLRAD, HueCraft, Filmy, Payhip pages were read through search/agent because curl returned 429/403.

## 2026-12-29 — Creator OS Roadmap Alignment (Nuru `12.4` + Phase 13 ↔ Kioo Phase 11)

- **Scope:** Docs-only alignment across `Nuru/PLAN.md` and `lumix_monitor/PLAN.md` incorporating the Creator OS notebook notes (4 pages) and voice notes. No code modified.
- **Locked `/grill-me` decisions:**
  1. Fold Offline Podcast/Voiceover Studio into **Nuru `12.4`**, append **Nuru Phase 13 (`13.1–13.4` + Gate)** paired with **Kioo Phase 11 (`11.1–11.6` + Gate)**, and include an **Already Shipped vs. Delta** audit table so agents do not rebuild existing work.
  2. **Reprioritized execution order:** **`12.4` → `13.1` → `13.2` → `13.3` → `13.4`** runs ahead of queued `12.3b`, `12.5`, `12.6`, and `12.7`.
  3. **Director Mode (`scene_plan_v1.json`)** extends Kioo's Slice `6.5` in place (100% offline JSON); Nuru `13.1` auto-assembles multi-scene `.pfilm` timelines, places `VO_LATER` placeholder markers on `Narration`, links `VoiceRecorder` (`9.3`) to jump/record/enhance, and exports `.fcpxml` + CapCut ordered folders/ `.srt`.
  4. **Hybrid Voice Studio:** Nuru `12.4` runs offline **DeepFilterNet** (cached clean WAV in App Support) + live `AVAudioEngine` DSP rack (80 Hz HPF, 110–180 Hz warmth boost, optional subtle pitch/formant polish, presence/de-ess, compressor, `-14/-16 LUFS`, `AUSoundIsolation` preview) + presets (*Clean Voiceover*, *Deep Podcast*, *Warm Documentary*, *Radio Punch*, *Indoor Echo Fix*, creative FX) auto-applying Kioo `11.3`'s `voice_studio_preset`.
  5. **Layout moves in both apps:** Photo/Video mode switch + Theme quick toggle move to the **top-right toolbar** in Nuru (`13.4`) and **right bar** in Kioo (`11.6`).
  6. Update, commit, and push **only** `PLAN.md` and `STATUS_LOG.md` in both repos.
- **Already Shipped vs. Delta summary:** `7.1–7.3` `kioo_session_v1` import/LAN/proxy relink, `7.5` Shoot Catalog parity, `9.3` `VoiceRecorder`, `10.1–10.2` Photo Studio/EXIF borders/EXIF audit, 191-entry LUT catalog v3 (265 cubes), and `8.1–8.4` Contact-Sheet themes/Clipchamp shell/keymaps are already shipped and scoped as delta-only follow-ups.
- **Verification:** Docs-only update (`PLAN.md` + `STATUS_LOG.md`); no code changed, no build or test suite run.

## 2026-12-29 — Gate 2 Follow-Ups, Real S5II Corpus, External NLE & Live Shared-Wi-Fi LAN Check (`186a322` + live pass)

- **Gate 2 Follow-Ups (`186a322`):**
  - Updated `PLAN.md` line 70 summary (`12.7` → `[x]`).
  - Added `location: Option<KiooLocation>` to `KiooTake` (`core-rs/src/kioo_import.rs`) + `KiooTakeInfo` (`core-rs/src/ffi/media.rs`) + Rust test `parses_take_location_field` (`core-rs/tests/kioo.rs`); rebuilt XCFramework (`cargo test` **131/131**).
  - Updated `MediaPoolTests.swift` `testRealS5IICorpusGrouping` corpus path (`"/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19"`): **ran and passed** (`items=532`, `Video:20`, `Photo:512`, `sessions=22`); `swift test` **166/166 passed, 0 skipped**.
  - External NLE check: `xmllint --noout` **OK** on FCPXML 1.10; `/Applications/CapCut.app` launched cleanly with APFS-cloned `01_Intro_T01_CIRCLE.MP4` + `.srt`, then quit cleanly.
- **Live Shared-Wi-Fi LAN Receiver Check (`"Daima Mimi Mkenya "`, `192.168.163.53:49200`):**
  - Started `LAN Receiver (_nuru._tcp)` inside `macos-app/build/Nuru.app` (verified `lsof -iTCP:49200` listening, pairing token `393688`).
  - S22+ Kioo Bonjour `_nuru._tcp` discovered **`Emmanuel's MacBook Air · 192.168.163.53:49200`** live and reached Nuru (`401` with partial token); `GET /kioo/luts` verified `401` (bad token) and `200` (`393688`).
  - Cosmetic note spotted in `nuru_lan_on.png`: `KiooSheet.swift` displays port with locale grouping (`49,200`); harmless display-only issue.
  - External DeepFilterNet / `.mlpackage` models remain optional runtime plug-ins (built-in Rust STFT + mid-side + MetalFX fallbacks used).

## 2027-01-01 — Slice D1: One Unified Shell (`Video | Photo`), Reclaimed Space & 6-Theme Polish

- **Unified shell:** retired the Essential / Creator / Cinema Pro switcher from the UI and app menu. `ShellLayoutPreferences` still decodes legacy `experienceMode` values (`essential`, `creator`, `cinema_pro`, unknown) and maps them to the unified shell (`.cinemaPro` runtime, rounded default) without breaking `.pfilm` loads; added `testLegacyExperienceModesDecodeIntoUnifiedShell`.
- **One top toolbar:** main window uses `.windowStyle(.hiddenTitleBar)`; single 38 px toolbar with project title menu left (78 px traffic-light inset), `Video | Photo` switch centre, 6-surface + corner + legacy theme picker, shortcuts chip and one primary Export menu right (video presets / dual aspect / Advanced / FCPXML / CapCut; Photo exports picks/selected JPEG). Removed duplicate Export button in timeline toolbar. Aspect switching (`16:9`, `9:16`, `3:2 OG`) moved into the viewer Framing badge popover.
- **Timeline:** compact 28 px icon-first toolbar with tooltips/shortcuts (Select, Blade, Add, Split, Delete, Close Gaps, Marker, Pin, Undo/Redo, Tools, Stab, Clean Feed, Filmstrip, Snap, Zoom, height), removed gap above ruler, tighter rows (42/34 px, ruler 16, footer 18), header width 124, empty video/audio tracks collapse until used (`showUnusedTracks` toggle / add-track). Video clips always draw a filmstrip, single cached thumbnail or soft placeholder; inline keyframes always on. Tokenized clip tints and label backgrounds.
- **Theme polish:** `DarkroomStatBand` now takes `palette` and uses surface/accent tokens (all 6 call sites updated); new `NuruToggleButtonStyle` replaces `.toggleStyle(.button)` for Strip, Snap, Mute, Solo, B&W, Chroma; root `.tint(palette.accentAmber)` added to PlayerScreen and Photo Studio; empty state and framing pill tokenized; Quick Guide text updated to unified shell.
- **Status strip:** bottom bar replaced with a 22 px clickable strip showing workspace badge, resolution/bit-depth/render ms, LAN state, status/error; click opens popover with full render/drop-frame details, clip/marker counts and Diagnostics…
- **Verified:** `swift build --package-path macos-app` OK; `swift test --package-path macos-app` **183 passed, 1 pre-existing skipped, 0 failures**; `./scripts/verify-handoff.sh` OK; `graphify update .`; manual rebuilt.
- **Not checked:** live visual/interactive inspection of the running UI on hardware (no display session used); compile + unit tests only.

## 2027-01-01 — Slice D2: Tactile Scrubbers, Collapsible Drawers & Photo/Video Parity

- **Tactile scrubbers:** added `NuruScrubber` / `NuruScrubberRow` in `ThemeComponents.swift` (recessed tick track, centre `0.0` detent, accent fill from zero, thumb, tabular monospace readout, double-click reset, Option-drag fine precision, accessibility adjustable action). Applied to Video Color (WB Temp, Tint, EV, Shadows, Highlights, Contrast, Saturation, LUT Mix), FX (Grain, Vignette, Blur), guide intensity, anamorphic desqueeze, clip Volume and Low/Mid/High EQ; and Photo Studio grade, LUT strength, film effects, Mask X/Y, straighten, double-exposure opacity, wipe and grid density.
- **Collapsible drawers:** added `⌥⌘[` Toggle Left Drawer and `⌥⌘]` Toggle Right Drawer menu commands and notifications; rail/drawer toggles and drawer changes animate at 0.18 s. `DrawerLayoutMetrics` caps and proportionally budgets drawer widths per aspect (9:16 tighter than 16:9) from observed window width so the viewer keeps maximum room; unit-tested.
- **Photo parity:** Photo Studio inbox inspector can collapse from the action bar (`Hide Inspector` / `Show Inspector` button or `⌥⌘]`); its workspace uses palette corner tokens (`palette.radiusControl`) for buttons, badges, crop chips, and scrubbers.
- **Verified:** `swift build --package-path macos-app` OK; `swift test --package-path macos-app` **184 passed, 1 pre-existing skipped, 0 failures**; `./scripts/verify-handoff.sh` OK; `graphify update .`; manual rebuilt.
- **Not checked:** live visual/interactive inspection of the running UI (no display session used); compile + unit tests only.
