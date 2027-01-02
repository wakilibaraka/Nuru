# 1 · Quick-Start

Nuru (Swahili for *light*) is a native macOS video and photo editor made for
**Lumix S5II / S5IIX** media: 10-bit 4:2:2 H.264/HEVC `.MOV`, V-Log, 4K/6K open
gate, anamorphic lenses, and S5II stills. It works with the **Kioo** Android
field monitor through data files only (no Kioo code is copied into Nuru). Nuru
is a GPL-3.0-or-later port of Phosphor Film by Dennis Walter Godowsky.

![Nuru main window in Darkroom Film with a real S5II clip, the Media Pool organizer showing 551 shoot items in 23 sessions, and the timeline](../images/01-quickstart-darkroom.jpg)

## The three experience tiers

Nuru has three modes built from Kioo's tiers. They change the tools you see and
the load on your Mac. They never delete project clips. Switch modes in the top
header, or choose **Experience Mode** in the menu bar.

| Tier | Who it is for | Start here |
| --- | --- | --- |
| **Essential** | Fast cuts, colour grades, LUTs, crop and export on any Mac | [Essential](02_essential.md), [Scenario Recipes](06_scenario_recipes.md) |
| **Creator** | YouTube and social edits, multi-track stacking, titles, effects, Media Pool organizer | [Creator](03_creator.md) |
| **Cinema Pro** | Anamorphic footage, scopes, reference wipe, Clean Feed on a second display, Kioo handoff, Local AI, voiceover | [Cinema Pro](04_cinema_pro.md) |

Hover a mode button to read its performance warning. The same warning stays in
the bottom Details bar.

## Workspaces, themes and preview

- **Themes & Photo/Video toggle:** the top-right toolbar cluster holds a
  compact **Video / Photo** switch right beside the **Film / Paper** theme
  button (**Darkroom Film** default ↔ **Warm Paper Light**; **View → Theme**
  also selects the six Studio v2 surfaces and the **View → Corner Style**
  options). Clicking **Photo** opens Photo Studio while remembering your
  active video workspace; clicking **Video** (or closing Photo Studio) returns
  to that video workspace cleanly. The Viewer stage stays Film Black in both
  themes so exposure and colour judgement do not change.
- **Workspaces:** the center header holds the three video aspect presets —
  **YouTube 16:9**, **Social 9:16·4:5** and **Open Gate 3:2** — setting the
  canvas, crop, guide and sidebar tabs in one click.
- **Preview:** **Full**, **1/2**, **1/4** in the Preview menu. Essential locks it
  to 1/4. Preview scales the viewer only; export always renders full quality.
- **Modular shell:** two vertical icon rails open collapsible, resizable sidebars
  (left: Media Pool, Audio, Titles; right: LUTs, Anamorphic, Color, Effects, Crop,
  Export). Drag the hairlines to resize. Layout persists across launches.

![The same S5II clip in Warm Paper Light, with the same Film-Black viewer stage and Media Pool](../images/06-warm-paper-light.jpg)

## What works today

| Part | Status | Where |
| --- | --- | --- |
| Pure Rust editing core (`nuru-core`) + undo/redo history | **Available** | `core-rs/` |
| Swift bridge (`NuruCore`): create, load, save, add, trim, split, undo, redo | **Available** | `core-rs/src/ffi.rs` |
| Zero-copy 10-bit player (AVFoundation → CVMetalTextureCache → Metal) | **Available** | `macos-app/Sources/NuruPlayer/` |
| 3D LUT + colour grade (WB, exposure, shadows, highlights, contrast, saturation), A/B split line | **Available** | Color inspector |
| Anamorphic desqueeze 1.01×–3.00× with Sirui presets | **Available** (Creator/Cinema Pro) | Anam. inspector |
| Multi-track timeline `V1–V6` + `A1–A8` + Narration; trim, move, copy/paste, split, ranges, groups, fades | **Available** | Timeline |
| Titles, PiP overlays, GPU effects (B&W, grain, vignette, blur, chroma key) | **Available** | Templates, Effects |
| Audio mixer, pitch-preserved speed, Clap Sync, EQ, Voice Isolation, Auto-Duck, −14 LUFS, voiceover | **Available** | Audio sidebar, Tools, Export |
| Hardware export: HEVC 10-bit MOV, H.264 MP4, ProRes 422 + PCM; ffmpeg fallback formats | **Available** | Export ▾, Export… |
| LUT Library: 265 free LUTs in 14 categories + 191-entry S5 II catalog + creator doc | **Available** | LUTs inspector + `scripts/fetch-luts.sh` |
| Autosave, crash recovery, `.pfilm` New/Open/Save/Save As | **Available** | File menu, `~/Library/Application Support/Nuru/recovery/` |
| Local AI: captions (`whisper.cpp` / faster-whisper), GGUF assistant (`llama.cpp`), 0600 command bus | **Available** | Tools → Local AI… |
| Kioo handoff: session ingest, Circle rough cut, proxy relink, LAN `_nuru._tcp`, photo sync | **Available** | Kioo Ingest & LAN… |
| Media Pool organizer: groups, 8 color tags, Smart Bins, batch rename, APFS clone / Dual Views | **Available** | Media Pool sidebar |
| Scopes: Waveform, RGB Parade, Vectorscope, Histogram, EL Zone 3.0, Dual Zebras, Clipping Map, Pre/Post-LUT | **Available** | Tools → Scopes, Photo Studio |
| Photo Studio: scan, cull, compare, grade/LUT/crop/straighten, wipe, Auto-WB, double exposure, EXIF audit, batch/carousel/border `.cube`/APFS export | **Available** | Workspace → Photo Studio… |
| Living manual v2.2, screenshot automation, printable A4 PDF | **Available** | `docs/manual/` |

Known limits and honest notes are in [Troubleshooting & Glossary](08_troubleshooting_glossary.md).

## Requirements

- macOS on Apple Silicon (arm64) and Xcode 16 or later
- Rust 1.92 or later (`rustup target add aarch64-apple-darwin`)
- A Lumix S5II / S5IIX for real-media checks; put clips in `test-media/` (gitignored)
- Optional: `ffmpeg` on PATH for AVI/MKV/GIF/FLAC/Opus export, Reverse Clip and some
  assistant tools
- For the manual: Python 3 and Google Chrome (PDF step)
- For screenshots: macOS Screen Recording permission for your terminal

## Build and test today

```bash
git clone https://github.com/wakilibaraka/Nuru.git
cd Nuru

# 1. Rust core tests (expected: 118 unit + 15 integration = 133 passed)
cargo test --manifest-path core-rs/Cargo.toml

# 2. Build the Rust → Swift bridge (static library + XCFramework + NuruCore bindings)
./scripts/build-rust-macos.sh

# 3. Swift tests (expected: 91 NuruPlayerTests + 3 NuruCoreTests = 94 passed)
swift test --package-path macos-app

# 4. Build the app bundle (macos-app/build/Nuru.app, bundle ID baraka.nuru.id)
./scripts/package-app.sh          # add --run to open it

# 5. Optional playback benchmark on real Lumix media
./scripts/prepare-test-media.sh
./scripts/playback-benchmark.sh
```

The upstream Linux sources in `src/` and the root `Cargo.toml` are kept for
reference only and do not build on macOS.

## First steps

1. Open `macos-app/build/Nuru.app` (or run `./scripts/package-app.sh --run`).
2. Click **Import Clips…** (`⌘O`) or drag `.MOV` / `.MP4` files onto the window.
   Clips land on `V1` in order.
3. Press `Space` to play. `←` / `→` step one frame; `Home` / `End` jump to the
   start or end.
4. Click a clip, then grade it in **Color** or pick a look in **LUTs**. Press `B` to turn on the A/B split line (raw left, graded right); drag the line to compare. Scroll the wheel over scrubbers, the viewer or timeline to adjust, zoom or scrub; pinch on the trackpad to zoom the timeline and photo preview.
5. Click the amber **Export ▾** button (or `⌘E`) to save the timeline.
6. For stills, click **Photo** in the top-right toolbar (or **Workspace → Photo
   Studio…**) and choose your shoot folder. Pinch or drag the grid density
   slider (`2..6` columns) to resize thumbnails, and press `\` (or click **A/B** / hold the eye icon) to compare Original vs Graded as a centre split line; drag the line or scroll over the preview to move it, scroll normally to zoom, pinch or drag to zoom/pan, and double-click to reset.

Step-by-step lessons are in [Scenario Recipes](06_scenario_recipes.md).

## The manual itself (v2.2)

This manual matches Kioo's eight-chapter living format:

1. [Quick-Start](01_quickstart.md)
2. [Essential Tier](02_essential.md)
3. [Creator Tier](03_creator.md)
4. [Cinema Pro Tier](04_cinema_pro.md)
5. [Feature Reference](05_feature_reference.md)
6. [Scenario Recipes](06_scenario_recipes.md)
7. [Shortcuts & Cheat Sheets](07_shortcuts_cheat_sheets.md)
8. [Troubleshooting & Glossary](08_troubleshooting_glossary.md)

Every user-facing slice updates its chapter and rebuilds the book before its
commit. The in-app **Help → Nuru Quick Guide** shows the same quick-start
material. Rebuild commands and the screenshot script are in
[Chapter 8](08_troubleshooting_glossary.md).
