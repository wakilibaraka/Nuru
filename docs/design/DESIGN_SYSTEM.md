# Kioo & Nuru — Shared Design System, Parity & Efficiency Spec

> **Canonical Token Source:** [`design-tokens.json`](./design-tokens.json) (`v2.5.0`, synced with Kioo Studio v2)
> **License Boundary:** Pure design/data specification authored clean-room for **Kioo** (clean-room companion, zero GPL-3.0 code) and **Nuru** (`GPL-3.0-or-later`). Apps communicate exclusively via data contracts (`design-tokens.json`, `kioo_session_v1.json`, `.cube` LUTs, `.kioo_photo.json` recipes).

---

## 1. Shared Visual Language

### Themes
| Theme Key | Role | Apps | Summary |
| --- | --- | --- | --- |
| `darkroom_film` | **Default** | Kioo + Nuru | Film Black (`#11100F`), Matte Black stage (`#080707`), Edge-Print Amber (`#E6A740`), Grease-Pencil Red (`#FF5A4C`), `Archivo` tabular type. *"Amber lives on film."* |
| `warm_paper_light` | **Optional toggle** | Kioo + Nuru | Warm Paper (`#F2F2EE`), Developer Ink (`#131312`), Sheet Rule (`#CFCEC7`), Paper Amber (`#B47B1B` / `#E6A740` inside Film-Black stat bands), Pencil Red (`#C4261F`). **Viewer stage stays Film Black** (`#11100F`) so exposure/color judgment is never skewed. |
| `refined_classic` | **Preserved fallback** | Kioo only | Existing Phase 6 dark navy/gold perimeter-rail tokens (`#050709` / `#0C0F14` / `#FFD84D`). Never delete its tokens or rail chrome; always 1-tap selectable. |

### *The Pencil Points Rule*
Reserve **Grease-Pencil Red** (`#FF5A4C` on film, `#C4261F` on paper; optional `Permanent Marker` print voice) strictly for **actionable fixes, REC tally, alerts, and the active `▸` pointer** (e.g., `OPEN UP`, `FIX WB`, `NR −5`). Pair with compact **darkroom stat tally bands** (`286 INC WB · 188 SLOW`), **film-frame corner EXIF plates** on grabs/thumbnails, and **keycap chips** (`[WB]`, `[AF-ON]`).

### Clipchamp-Inspired Modular Nuru Shell
- **Dual vertical icon rails** (far left + far right) driving collapsible, resizable **Sidebar 1** (`Import & Sort Media`, Audio, Templates) and **Sidebar 2** (`LUTs`, `Desqueeze`, `Color`, `Effects`, `Crop`, `Export`).
- **Floating Framing / Resolution / Open-Gate icon** on the viewer corner for 1-click aspect & Open-Gate switching.
- **Compact transport bar** (`|<  -5s  ▶  +5s  >|` + Playhead TC + Fit/Zoom) and slim bottom **`Details` status bar**.
- **Timeline clarity:** 8 shared film-safe clip border/tag colors (`amber`, `teal`, `violet`, `rose`, `emerald`, `sky`, `orange`, `slate`), compound `Group 1` cards, multi-item editing, smooth drag-and-drop, and inline hover **Gap Removal** trash icon.
- **Clean Export dropdown:** `480p` / `720p` / `1080p` / `4K UHD` / `GIF` + `10-bit Master`.

### Typography
- **Display & UI:** `Archivo` variable width (`wdth 62` condensed rails/pills → `wdth 100` UI → `wdth 125` headings), `tnum` tabular figures on all timecodes/telemetry/EXIF; native `SF Pro` / `Roboto` fallback.
- **Callout (print/tips only):** `Permanent Marker` (`Marker Felt` fallback) under *The Pencil Points Rule*.
- **Mono:** `JetBrains Mono` / `SF Mono` (`tnum`).
- **Layout:** `4px` spacing grid, radii `4 / 6 / 8 / 12 px`, `1px` hairlines, **`backdrop_blur_over_video: false`**.

---

## 2. Industry-Standard UI Naming

| Area | Nuru (macOS NLE) | Kioo (Android Field Monitor) |
| --- | --- | --- |
| Media browser / ingest | **Media Pool** | **Media Manager** |
| Main preview stage | **Viewer** | **Monitor** |
| Right properties / tools | **Inspector** | **Tools** |
| App & camera preferences | **Preferences** | **Settings** |
| Multi-track sequence | **Timeline** | **Take Log** |
| Color & LUT controls | **Color** | **LUT / Color** |
| Audio & voiceover | **Audio** | **Audio** |
| Render / delivery | **Export** | **Export / Handoff** |
| Photo workflow | **Photo Studio** | **Photo Studio** |
| Bottom metadata line | **Details** | **Bottom Strip** |

---

## 3. Nuru Keyboard Shortcut Presets (5 Selectable)

Default out of the box: **DaVinci Resolve**. All presets support **Custom** per-action overrides and a searchable `?` cheat sheet.

| Action | DaVinci Resolve *(Default)* | Final Cut Pro | Premiere Pro | CapCut |
| --- | --- | --- | --- | --- |
| Play / Pause | `Space` | `Space` | `Space` | `Space` |
| Shuttle Rev / Stop / Fwd | `J` / `K` / `L` | `J` / `K` / `L` | `J` / `K` / `L` | `J` / `K` / `L` |
| Frame Step Back / Fwd | `←` / `→` | `←` / `→` | `←` / `→` | `←` / `→` |
| Mark In / Out | `I` / `O` | `I` / `O` | `I` / `O` | `I` / `O` |
| Split / Blade at Playhead | `⌘B` (or `B`) | `⌘B` (or `B`) | `⌘K` (or `C`) | `⌘B` |
| Ripple Delete | `⌫` (or `⇧⌫`) | `⌫` | `⇧⌫` | `⌫` |
| Group / Ungroup Clips | `⌥⌘G` / `⌥⌘U` (`G` quick) | `⌥G` / `⇧⌘G` | `⌘G` / `⇧⌘G` | `⌘G` / `⇧⌘G` |
| Undo / Redo | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` | `⌘Z` / `⇧⌘Z` |
| Zoom Timeline In / Out | `⌘+` / `⌘-` | `⌘+` / `⌘-` | `+` / `-` | `⌘+` / `⌘-` |
| Add Marker | `M` | `M` | `M` | `M` |
| Mute Toggle | `⇧M` (or menu) | `V` (disable) | `M` (track) | `M` |
| Export | `⇧⌘E` (or `⌘E`) | `⌘E` | `⌘M` | `⌘E` |

*(Custom overrides are persisted per user and never mutate built-in preset definitions.)*

---

## 4. Kioo ↔ Nuru Clean-Room Feature Parity Matrix

| Direction | Feature / Capability | Data Contract | Target Slices |
| --- | --- | --- | --- |
| **Kioo → Nuru** | 3 Experience Modes (`Essential` / `Creator` / `Cinema Pro`) | Shared mode definitions | Nuru `8.3` |
| **Kioo → Nuru** | Exposure & Color Scopes (Histogram, EL Zone `-6..+6`, Dual Zebras, Clipping Map, Pre/Post-LUT, Vectorscope Skin-Tone I-Line) | Spec parity (native Metal/Swift) | Nuru `10.2` |
| **Kioo → Nuru** | EXIF Health Audit + 1-tap Gray-World Auto-WB | Shared audit rules | Nuru `10.2` |
| **Kioo → Nuru** | EXIF-Framed Social Stills & Carousels (`4:5` / `1:1` / `9:16` / `3:2`) | `.kioo_photo.json` / EXIF tags | Nuru `10.1` |
| **Kioo → Nuru** | `#LUMIXPHOTOSTYLE NAT` `.cube` export & Linear-Light Double Exposure | `.cube` + manifest JSON | Nuru `10.2` |
| **Kioo → Nuru** | Kioo-style 8-chapter screenshot A4 Living User Manual | Manual template structure | Nuru `11.1` |
| **Nuru → Kioo** | Media Pool grouping (Time Session / Rating / Photo-vs-Video / 8 Color Tags) | `clip_color_tags` + `kioo_session_v1.json` | Kioo `7.2b` |
| **Nuru → Kioo** | On-Set Photo Quick Cull (`Pick` / `Keep` / `Reject`) + Look Recipe | `kioo_session_v1.json` / `.kioo_photo.json` | Kioo `7.2b` |
| **Nuru → Kioo** | 1-tap Take/Photo Voice Note (reuses Kioo Phase 3 `AudioMonitorEngine`) | WAV/FLAC + `take` link | Kioo `7.2b` |
| **Nuru → Kioo** | Workspace Framing Presets (`YouTube 16:9`, `Social 9:16/4:5`, `Open Gate 3:2`, `Photo 3:2`) | Shared preset geometry | Kioo `7.2b` |

**Strict GPL-3.0 Isolation Rule:** Zero Rust/Swift/GPL code from `Nuru` (or upstream `phosphor-film`) may ever enter `lumix_monitor` (Kioo). Interop is strictly **data files and local HTTP/Bonjour JSON contracts**.

---

## 5. Cross-App Speed, CPU/GPU & Battery Efficiency Blueprint

### Kioo (Flutter / Android — S22+ + S5II)
- **Preserve `8df17df` baseline:** `120 Hz` refresh lock, `WIFI_MODE_FULL_LOW_LATENCY`, `LumixUdpReassembler` (512 KB cap), latest-frame mailbox, persistent `_HistWorker` / `_ScopeWorker` isolates (`TransferableTypedData` + `_queued` + `Zone.root.run`), `RepaintBoundary` around live video & static overlays, `FilterQuality.low`, `allmenu` cache, thermal auto-step-down.
- **No GPU blur over live video:** `backdrop_blur_over_video: false` — never place `BackdropFilter` over live video feeds.
- **Single `ThemeExtension`:** Centralize `Darkroom Film`, `Warm Paper Light`, and `Refined Classic` in one immutable `ThemeExtension` so theme reads cause zero per-frame allocations.
- **Silent poll resilience (Slice `7.0`):** Wrap secondary polls (`_refreshExposure`, `_refreshAperture`, `_refreshShutter`, `_refreshCurmenu`, `_refreshLens`) inside `lib/lumix/lumix_client.dart` `_runSyncTick` in `try/catch` so hotspot contention never emits `Unhandled Exception: TimeoutException`.

### Nuru (SwiftUI / Metal / Rust — Apple Silicon macOS)
- **Split monolithic `PlayerScreen.swift` (3,208 lines, ~55 `@State` properties)** in Slice `7.0` into focused `ObservableObject` stores (`TimelineStore`, `ViewerStore`, `InspectorStore`, `MediaPoolStore`) so 100 ms playhead ticks invalidate only the playhead/timecode leaf view.
- **Off-`MainActor` analysis worker:** Move `FrameAnalysis.analyze` and `WipeOverlay` `CGImage` conversion off `MainActor` onto a single `.utility` `DispatchQueue`, capped at **15 Hz** while playing and **0 Hz** when hidden or paused.
- **True idle sleep:** Keep `MTKView` strictly paused when idle (`isPaused = true`, `enableSetNeedsDisplay = false`). Targets: **idle CPU `< 2%`**, `0%` GPU, **playback CPU `< 10%`**, **RAM `< 300 MB`**, **0 dropped frames**, **4K export `> 1.5×` realtime**.
- **Fast 24 MP Photo & RAW browsing:** Use `LazyVGrid` + `CGImageSourceCreateThumbnailAtIndex` (bounded pixel size, LRU cache) for 6000×4000 JPGs and `.RW2` embedded previews (`core-rs/src/stills.rs`).
- **Zero duplicate GPU pipeline:** Photo Studio reuses `MetalFrameRenderer` (`LutLibrary`, `grade.rs`, crop/rotate uniforms) directly.
- **Zero-copy APFS album exports:** Use `FileManager.copyItem` / `clonefile` when exporting sorted folders on APFS volumes so dual views (By Time + By Person/Tag) consume zero extra disk space.

### Kioo Studio v2 Token Handoff (v2.5.0, 2026-12-31)
- **Studio surfaces:** Kioo's 6 surface textures (`Anodized Graphite`, `Warm Carbon`, `Brushed Slate`, `Warm Paper / Linen`, `Daylight Alabaster`, `Studio Stone / Fog`) are in `surface_textures`; the Nuru-native `darkroom_film` / `warm_paper_light` themes stay unchanged for parity tests and selectable alongside the 6 surfaces. `studio_dark` and `daylight_paper` are also included for Kioo v2 reference.
- **Nuru consumption (Slice N1):** Nuru's macOS theme layer (`NuruTheme.swift`) reads `surface_textures` (canvas, matte `#0A0B0D` media stage, rail, panel, elevated, well, hairline, grain), `layout.corner_styles` (`Rounded` 24/16/12/999, `Boxy` 4/4/3/4), and `layout.corner_style_defaults` (`essential`/`creator` → `Rounded`, `cinema_pro` → `Boxy`). Surfaces and corner style are selectable from **View → Theme** / **View → Corner Style** and the `theme.set` / `corner.set` command bus.
- **Availability & plain-language naming:** `availability_states` (`active`, `standby`, `unavailable`) and `essential_naming_map` (e.g. Brightness → EV) document Kioo's Essential mode vocabulary.
- **Ergonomics defaults:** `layout.handedness_default` is **`right`** so Kioo rails and REC buttons sit away from the notch / Dynamic Island; `left` remains a saved preference.
- **Director plans:** `layout.director_plan` lists the 10 scenario plans from Kioo `kBuiltInShootPresets`, with **`wedding`** as the default 12-step Wedding Day flow.

### Accessibility audit (Slice N4, 2026-12-31)
- **Window and shell:** the main editor window has the VoiceOver label `Nuru main editor window`. The shared shell top bar exposes labels for the **Photo / Video** mode switch (with selected state), the theme toggle (current theme in the label), and the sidebar collapse actions. All header menus use text labels.
- **Transport and timeline:** every icon-only transport control (go to start, jump back 5 s, previous frame, play/pause, next frame, jump forward 5 s, go to end), the A/B bypass button, mute/unmute, and timeline zoom in/out carry explicit `accessibilityLabel` values that match their tooltip. Where a letter is used (for example `A/B`), the glyph stays visible but the spoken label is the full action.
- **Photo Studio:** grid density buttons, batch select buttons, the press-and-hold original peek control, the inspector Film Effects sliders (all with visible text labels), and the main action buttons carry labels. The onboarding steps combine into one spoken sentence per step.
- **Diagnostics:** the diagnostics log has a label, and the new crash log **Export** and **Clear** buttons have labels plus disabled states when the log is empty.
- **Keyboard:** every action in the photo and video surfaces also has a menu item, command-bus action, or keyboard shortcut; text fields take normal typing and never trigger canvas keys. Focus order follows the visual layout (top bar → left rail → sidebar → canvas → inspector → transport).
- **Contrast and type:** Nuru native themes pass the 4.5:1 WCAG AA contrast test; Studio v2 surface tokens are kept verbatim for parity and may stay below AA on muted text (see the N1 status note).
- **Not checked:** a live VoiceOver walkthrough with a screen reader and full keyboard-only manual pass still needs a person in front of the built app.

### Real Media Benchmark Corpus
`/Users/baraka/Pictures/Lumix S5II/2026-12-19` — real Lumix S5II shoot archive (`249` `6000×4000` JPGs across 9 time sessions, Individuals/Groups/Scenes, 14 Outtakes, 4 `Instagram_Ready` carousels, and `27` `3840×2560` 10-bit HEVC Open-Gate `.MP4`/`.MOV` clips).
