# 5. Player, timeline and export (Slices 2.1–4.2 + 5.1 + Phases 8–9)

## Contact-Sheet themes & modular workspace (Phase 8)

Nuru pairs visually with Kioo via the shared `docs/design/design-tokens.json` contract:

- **Themes (Slice 8.1):** **Darkroom Film** (default — Film Black `#11100F`, Matte Black stage `#080707`, Edge-Print Amber `#E6A740`, Grease-Pencil Red `#FF5A4C`) and **Warm Paper Light** (Warm Paper `#F2F2EE`, Developer Ink `#131312`). The Viewer stage stays **Film Black** in both themes so exposure and color judgment are never skewed.
- **Modular Shell (Slice 8.2):** Dual vertical icon rails frame collapsible, resizable **Sidebar 1** (`Media Pool`, `Audio`, `Templates`) and **Sidebar 2** (`LUTs`, `Desqueeze`, `Color`, `Effects`, `Crop`, `Export`). Sidebar widths and collapsed states persist across launches. A floating opaque Framing/Open-Gate pill sits in the top-right corner of the Viewer; the compact `|< -5s ▶ +5s >|` transport bar and slim bottom **Details** bar frame the timeline.
- **Workspaces, 3 Experience Modes & Export Dropdown (Slice 8.3):** One-click workspace switcher (`YouTube 16:9`, `Social 9:16·4:5`, `Open Gate 3:2`, `Photo Studio`), 3 experience modes matching Kioo (`Essential`, `Creator`, `Cinema Pro`), and the top-right amber **Export ▾** dropdown (`480p`, `720p`, `1080p`, `4K UHD`, `GIF`, `10-bit Master`, and `Advanced Export…`).
- **Shortcut Presets (Slice 8.4):** 5 selectable presets (`DaVinci Resolve` default, `Final Cut Pro`, `Premiere Pro`, `CapCut`, `Custom`) with searchable `?` cheat sheet. See Chapter 4.

The Nuru window is a 10-bit, zero-copy player and native timeline with a real-time
3D LUT, colour grade, anamorphic desqueeze, crop, quick cut tools and hardware
export. It puts VideoToolbox decoded frames straight into Metal with no CPU pixel
copies.

## Open and play

1. Start Nuru from `macos-app/build/Nuru.app` (or run `swift run --package-path macos-app nuru`).
2. Click **Add Clip…** (⌘O) or drag one or more `.MOV` / `.MP4` files onto the window.
3. Click **Play** or press **Space**. Drag the slider or the timeline strip to scrub.
   `←` / `→` step one frame; `Home` / `End` jump to start / end. The timecode
   uses the timeline frame rate (the project canvas is 23.976 fps by default).
4. The line under the player shows resolution, pixel format, 10-bit / 8-bit,
   average frame time, frames rendered and dropped frames.

Nuru asks AVFoundation for 10-bit biplanar video (`kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange`,
shown as `x420 (10-bit biplanar video range)`). That keeps 10-bit Lumix footage
at 10 bits from decoder to shader. The shader converts BT.709 Y'CbCr to RGB in
full precision.

## LUT and colour grade (Slice 2.2)

The grade bar under the viewer has:

- **Load LUT…** — opens a `.cube` or `.lut` file. Panasonic's official
  `VLog_to_V709_forV35_ver100.cube` (33³) is the reference LUT. It is uploaded to
  Metal as a `type3D` RGBA16Float texture with linear filtering (trilinear lookup).
- **Sliders** — WB Temp and WB Tint (-100…100), Exposure (-3…+3 EV), Shadows,
  Highlights, Contrast, Saturation (-100…100 each), LUT Mix (0…1).
- **A/B Bypass (B)** — shows the raw decoded picture with no LUT or grade. The
  sliders are locked while bypass is on.
- **Reset Grade** — returns all sliders to neutral; keeps the loaded LUT.
- **Save Look / Restore Look** — shown in the Color inspector when a video clip
  is selected. **Save Look** stores the current grade, LUT, desqueeze and crop
  as that clip's look and adds the `Graded` badge on its timeline card;
  **Restore Look** loads it again. `⌥⌘C` / `⌥⌘V` copy and paste a look onto
  selected clips.

Order of operations (same as `core-rs/src/grade.rs`): LUT → white balance →
exposure in linear light (gamma 2.2) → shadows / highlights → contrast →
saturation. The Metal shader is a line-for-line port of the Rust grade, and the
CPU bridge function `grade_reference` is the test oracle: the Swift test
`testGradeMatchesCoreReference` renders four colour patches with the official
33³ V-Log LUT and every control active, then compares GPU output to CPU output.
Measured max error: **0.0031** (8-bit steps are 0.0039), tolerance 0.025.

## Anamorphic desqueeze (Slice 2.3)

The **Desqueeze** row under the grade bar stretches squeezed anamorphic footage
live in the viewer (no re-encode, no new file):

- **Presets** menu — Off (1.00×), quick factors from `nuru-core` (1.25×, 1.33×,
  1.50×, 1.60×, 1.65×, 1.80×, 2.00× for Full Frame), and named Sirui presets
  (Venus 1.6×, Venus 135mm 1.8×, Saturn, IronStar 1.5×, Astra 1.33×, adapters at
  2.0× and 2.25×).
- **Slider** — 1.00×–3.00×. 1.00× is off; anamorphic factors use the core range
  1.01×–3.00×. Values are clamped to that range.
- **D** — toggles 1.6× (Sirui Venus) on and off.

How it works: Nuru calls `nuru-core` (`desqueeze_geometry`) to get the kept source
rectangle and output shape. The Metal vertex shader applies the keep crop to the
texture coordinates, and the viewer's viewport aspect-fit uses `out_w / out_h`
(source aspect × factor). The pixels are the same decoded 10-bit frames; nothing
is resampled to a file, so quality is kept.

Geometry check (`testAnamorphicDesqueezeGridBecomesSquare`): the fixture
`anamorphic_1.6x_squeezed_1920x1280.MOV` stores grid cells **100 × 160 px**. With
desqueeze **1.60×**, the rendered 3072 × 1280 frame has cells **160 × 160 px**
(ratio **1.000**); measured on the real pipeline: 43 frames, 0 dropped. This is
the Slice 2.3 gate.

## Timeline (Slices 3.1–3.3)

The bottom **Timeline** bar shows the video track of the open project:

- **Add Clip…** (⌘O, or drag files onto the window): adds each clip to the end of
  the timeline. The project model lives in `nuru-core` (`.pfilm`).
- **Clips** are drawn as bars scaled to their length. Click a clip to select it (white
  outline). Click or drag on the empty strip area to move the playhead. The white
  line is the playhead.
- **Play** (Space) plays the whole timeline in real time. Nuru builds an
  `AVMutableComposition` from the clips (video + audio tracks); gaps show black.
  At the end playback pauses and the playhead moves back to the start, so **Play**
  restarts.
- **Audio playback** — each clip's sound plays in sync with the picture. **M**
  (speaker button) mutes / unmutes the player.
- **Trim handles** — select a clip and drag the small white handle at its left or
  right edge. The head handle trims the in-point (the clip keeps its timeline spot
  and later clips move left); the tail handle trims the end. One undo step per drag.
- **Drag move / reorder** — drag a clip bar sideways. It snaps to nearby clip edges
  (0.25 s), never overlaps another clip, and lands in the nearest free gap; dragging
  it past a neighbour reorders the two. Also in the right-click menu: **Move to
  Playhead**. One undo step per drop.
- **Copy / Paste** — **Copy** (⌘C) copies the selected clip; **Paste** (⌘V) places it
  at the playhead and pushes later clips right. Both are in the right-click menu too.
- **Rename** — double-click a clip bar, press **Rename…**, or use the clip's right-click
  menu. A sheet asks for the new name; an empty name is not saved. The name is stored
  in the project and shows on the clip bar.
- **Split (S)** — cuts the video clip under the playhead into two clips.
- **Trim In (Q)** — cuts the head of the selected clip (or the clip under the playhead)
  at the playhead. The clip stays in its timeline spot and plays from the playhead;
  later clips move left to close the gap.
- **Trim Out (W)** — cuts the tail of that clip at the playhead; later clips move left.
- **Delete** (⌫) — ripple-deletes the selected clip and closes the gap.
- **Undo** (⌘Z) and **Redo** (⇧⌘Z) — core undo/redo stack; the timeline and viewer
  rebuild after each edit. Every split, trim, move, paste, delete and rename is one
  undo step.

Timeline benchmark with audio (`scripts/timeline-benchmark.sh`, release build,
Apple M3): 12 clips of `P1011097.MP4` (4.80 s) two passes: **119–120 frames, 0
 dropped, 4.8–5.0 % CPU, 56 MB RAM, 12/12 seeks** (scrub avg 19.0 ms, p95 / max
42.3 ms); 24 clips / 24 seeks: **120/120 frames, 0 dropped, 5.2 % CPU, 58.7 MB
RAM**. The automated test (`testTimelinePlaysTwelveClipsAndScrubs`) checks split,
trim in/out, ripple delete, rename and undo; `testTimelinePlaysAudioAndRewindsAtEnd`
checks the audio track, mute and end rewind.

## Multi-track stacking and multi-clip editing (Slices 8.5–8.6)

- **Universal shortcuts & multi-select (8.5):** `⌘C` / `⌘X` / `⌘V` / `⌘D` / `⌘A` / `⇧⌘A` / `⌘Z` / `⇧⌘Z`, `⌥⌘C` / `⌥⌘V` (Copy/Paste Grade), `⇧⌘L` (Detach Audio), `⇧⌫` (Ripple Delete), `⌘=` / `⌘-` / `⌘0` (timeline zoom), and `⌫` (delete) run through the **Edit** menu in every keymap preset. When a text field is focused (Rename, Add Custom Title, the `?` search, Local AI), the same chords edit text natively and never touch the timeline. `⌘`-click and `⇧`-click add clips to the selection; **3 sel** shows in the toolbar. Copy, cut, paste, duplicate and delete act on the whole selection in one undo step.
- **Stacked video & audio tracks (8.6):** video rows **V2…V6** (overlays) stack above **V1**, and audio rows **A1…A8** plus **Narration** sit below. Use **+ Video** / **+ Audio** to show more rows. Drag a clip up or down to another row to move it between tracks; amber snap guides appear while dragging.
- **Track headers:** video tracks have **Eye** (hide/show — hidden tracks are skipped in playback) and **Lock**. Audio tracks have **M** (mute), **S** (solo), **Lock**, and a **dB gain** pill (−24…+12 dB): drag it vertically, double-click to reset to `0.0`. All track states persist in the `.pfilm` project.
- **Clip cards:** video clips show filmstrip thumbnails, a `Graded` badge when a look is attached, diagonal transition hatches, and corner **fade-in / fade-out handles**. Audio clips show dense waveforms with draggable fade-in / fade-out dots and an inline dB readout. **Blade** (scissors) splits a clip exactly where you click; press `Esc` to return to Select.
- **Cleanup & range:** **Close Gaps** removes blank space on the selected clip's track. The bottom range bar shows the visible timeline window with circular grips for zoom and pan.
- **Stacked playback & export:** when more than one video track is active (or a clip has fades), Nuru builds an `AVMutableVideoComposition` with top-down layers and opaque occlusion culling; single-track projects keep the fast path. Layers are aspect-fitted to the V1 canvas, and the same composition drives **Export** (overlay over V1 plus mixed audio verified by `testStackedOverlayAndAudioMixExport`).

## Phase 9 tools (Slices 9.0–9.4)

![Phase 9 tools: freeze frame on V2, speed ramp on V1, reversed clip, VO on Narration and the Media Pool organizer](../images/04-phase9-editing-tools.png)

### Speed, scrubbing and editing (9.0 + 9.2)

- **Hover skimming & audio scrubbing (9.0):** rest the pointer on the timeline ruler to show an amber skim line and a small JPEG preview of the frame under the pointer (paged `ScrubCache`). Press **⇧S** to turn audible scrubbing on or off. While it is on, dragging on the ruler plays short sound snippets (use headphones). Background thumbnails, waveforms and scrub pages wait while playback runs and start again when it stops.
- **Live track toggles (9.0):** the Eye button and audio **M** / **S** / gain controls update the running player in place. They do not rebuild the timeline or stop playback.
- **Clip groups (9.2):** select two or more clips and click **Group** in the timeline toolbar. The clips get a colored 2 pt border and a chip such as `Group 1 [▶1 · 🖼1 · ↻1]` shows in the toolbar; click the chip to select the group. **Ungroup** removes the group. Group and Ungroup are each one undo step and are saved in the `.pfilm` project.
- **Sticky Edges (9.2):** dragging a clip snaps to clip edges, the playhead and 0 s within 0.25 s. Once snapped, the clip stays on that edge until you drag more than 0.45 s past it, so small hand movements do not break the snap. Turn **Snap** off in the timeline toolbar when you want free placement.
- **Hover Gap Removal (9.2):** move the pointer over a track with an empty gap between clips. A small red **trash** button appears in the gap. Click it to close the gaps on that track (**Close Gaps** does the same for the selected clip's track).
- **Freeze Frame (9.2):** put the playhead over a video clip and choose **Tools → Freeze Frame at Playhead** (or right-click the clip → **Freeze Frame**). Nuru saves a PNG still of that exact frame and places it on **V2** for 2 seconds at the playhead. The still is an overlay clip: trim it, move it, rename it or delete it like any picture.
- **Reverse Clip (9.2):** select a video or audio clip and choose **Tools → Reverse Selected Clip** (or right-click the video clip → **Reverse Clip**). Nuru reverses the whole source with local `ffmpeg` (`reverse` / `areverse`), stores a new file in `Application Support/Nuru/Reversed`, and points the clip at it. The clip keeps its timeline spot, trim, speed and grade. `ffmpeg` must be installed (`brew install ffmpeg`).
- **Speed Ramps (9.2):** right-click a video clip → **Speed → Ramp 0.5× → 1× → 2×** (or **2× → 1× → 0.5×**), or use **Tools → Speed Ramp**. Nuru splits the clip into three equal parts and applies the speeds in order. A clip must be at least 0.6 s long. Undo steps back through the ramp parts.

### Power-user Media Pool organizer (9.1)

![Media Pool organizer with 551 S5II items grouped into 23 time sessions](../images/05-phase9-media-pool.png)

- In the **Media Pool** sidebar, click **Scan Shoot Folder…** and pick a shoot folder (for example `Pictures/Lumix S5II/2026-12-19`). Nuru scans video, photo, audio and Kioo proxy files without moving them.
- Pick a **Group by** dimension: **Time Session**, **Media Type**, **Kioo Rating** (`Circle`/`Keep`/`NG`/`Outtake`/`Unrated`), **Lens / Aspect**, **Color Tag** (8 tags) or **Smart Bins**. Each group shows its item count. Click a group to show its files, click a file to add it to the timeline, or click its color dot to set one of the 8 color tags.
- **Smart Bins:** right-click a session, type, rating or color-tag group and choose **Save as Smart Bin…**. Give it a name. The bin updates as you tag or rate files. Open **Group by → Smart Bins** to see its matches; click the trash icon or right-click the bin to delete it.
- **Batch rename:** type a pattern in the **Rename pattern** field. Tokens are `{name}`, `{session}`, `{type}`, `{rating}`, `{date}`, `{n}` and padded `{n:03}`. Open the **⋯** menu → **Apply Rename Pattern…**. Nuru shows a confirmation with an example before it renames any file.
- **Zero-copy export:** the **⋯** menu offers **Export Grouped Clones…** (folders per group) and **Export Dual Views…** (`By_Time` and `By_Group` folders). On APFS these use `clonefile` so they take almost no extra disk space; on other volumes they fall back to a normal copy. Each clone uses the current rename pattern.
- The organizer also opens in its own window from the **Color** inspector → **Detach Media Pool Window**, or **Tools → Detach Media Pool Window**.

### Audio polish and voiceover (9.2 + 9.3)

- **Live Track VU meters:** the bottom edge of every audio track header (`A1…A8` and `N`) shows a live green/amber/red level bar while audio plays. The Audio sidebar also shows the narration meter.
- **3-band clip EQ + Voice Isolation:** select an audio clip (or a video clip with camera audio) in the **Audio** sidebar. Use the **Low**, **Mid** and **High** sliders (−12…+12 dB). Turn on **Voice Isolation** for a 90 Hz high-pass and a +4 dB presence lift at 2.8 kHz. EQ settings apply to live playback and to export, and save in the `.pfilm` project as one undo step per change.
- **Auto-Duck Music Under Narration:** turn it on in the Audio sidebar, **Tools** menu, or with the command `duck.set`. Audio 1–4 tracks drop by 8 dB while a narration clip is speaking; overlapping music ducks and camera audio stays unchanged. Auto-Duck applies to live playback and export.
- **−14 LUFS export:** turn on **Normalize to −14 LUFS** in the **Export** inspector, the **Tools** menu or the Advanced Export sheet. Export measures the stereo mix with K-weighted loudness (ITU-R BS.1770-style gates), scales it to −14 LUFS, then applies the master limiter.
- **Voiceover recorder (9.3):** in the **Audio** sidebar, click **Record VO (3-2-1)**. After a 3-2-1 countdown, Nuru records a 48 kHz mono 16-bit WAV with a live Peak/RMS level bar and a red **CLIP** warning when the input is too hot. Click **Stop VO** to finish; the take is added to the **Narration** row at the playhead and saved under `Application Support/Nuru/Narration`. The monitor stays muted unless headphones are detected (headphone guard).

### Multi-display and utility windows (9.4)

- **Clean Feed:** click **Clean Feed** in the timeline toolbar to open a borderless full-screen 10-bit Metal output on Display 2. It follows the main viewer while you play, scrub and grade. If Display 2 is unplugged, Clean Feed closes and the picture returns to the main window.
- **Detachable Scopes / Media Pool:** in the **Color** inspector or **Tools** menu, choose **Detach Scopes Window** or **Detach Media Pool Window**. The Scopes window shows the live Waveform / RGB Parade / Vectorscope from the current frame; the Media Pool window shows the same scan, groups, color tags, rename pattern and clone export as the sidebar. Close a utility window from its own Close button or the same menu item.
- **Modes:** **Essential** keeps the light path: no scopes, Clean Feed, utility windows, organizer or audio polish. **Creator** adds Group, the Media Pool organizer, Auto-Duck, clip EQ/Voice Isolation, −14 LUFS export and right-click Freeze Frame / Reverse Clip / Speed Ramp. **Cinema Pro** adds the **Tools** menu, scopes, reference wipe, Clean Feed, desqueeze and detached Scopes / Media Pool windows. See the mode table in Chapter 6.

## Mode limits in the player (Phase 9 update)

**Essential** locks the viewer to 1/4 preview, turns off desqueeze and hides
filmstrip thumbnails, waveforms, hover skimming, audio scrubbing, Effects,
scopes, wipe, Clean Feed and extra track tools. It allows 2 picture clips and 2
separate audio clips. **Creator** uses 1/2 preview by default and adds Effects,
titles, templates, Group and the Media Pool organizer. **Cinema Pro** uses Full
preview by default and has all tools, including Clean Feed, detachable Scopes /
Media Pool windows, Freeze Frame, Reverse Clip, Speed Ramps and clip audio
polish. See [Experience modes and tutorials](06_experience_modes_and_tutorials.md)
for the warning table, screenshots and step-by-step tutorials.

## Crop (Slice 3.2)

The **Crop** menu in the grade bar (next to Desqueeze) gives a centred crop of the
picture: Off, 16:9, 9:16, 1:1, 4:5, 4:3, 2.39:1 and 2.76:1. The viewer shows the
cropped picture at the chosen shape; desqueeze is applied first, then the crop.
Export writes the cropped size. Grade, desqueeze, crop and LUT path can also be
saved per clip with **Tools → Save Current Look to Selected Clip**; otherwise the
controls stay viewer-wide.

## Aspect ratio info and guides (Slice 3.5)

The Crop menu names the use of each shape and the grade bar shows the current
output shape and size for the first clip (source × desqueeze → crop):

| Crop | Use | Example readout (3840×2560 open gate) |
|---|---|---|
| 16:9 | YouTube · TV | `16:9 · YouTube · TV · 3840×2160` |
| 9:16 | Reels · Shorts · TikTok | `9:16 · Reels · Shorts · TikTok · 1440×2560` |
| 1:1 | Square post | `1:1 · Square post · 2560×2560` |
| 4:5 | Portrait post | `4:5 · Portrait post · 2048×2560` |
| 4:3 | Classic | `4:3 · Classic · 3412×2560` (even-rounded) |
| 2.39:1 | Cinema scope | `2.39:1 · Cinema scope · 3840×1606` |
| 2.76:1 | Ultra Panavision | `2.76:1 · Ultra Panavision · 3840×1390` |

Sizes are even-rounded for video encoders. The export sheet repeats the crop use.

**Guides (G)** cycle Off → **Thirds** → **Social safe**. Guides are drawn on the
fitted picture area, so they follow crop, desqueeze and window size. Thirds shows
the 3×3 grid; Social safe shows a dashed 90 % safe area with centre lines (idea
from Kioo frame guides / safe zones).

## Audio playback (Slice 3.3)

The composition has a second, audio track fed from each clip's sound; clips
without audio are skipped. **M** or the speaker button mutes / unmutes. Audio is
mixed at unity gain for now (per-clip volume and the 4-track mixer come later).

## Autosave, recovery and `.pfilm` files (Slice 3.3)

Nuru keeps a recovery copy of your work so closing, a crash or a power cut does
not lose it:

- `~/Library/Application Support/Nuru/recovery/session.pfilm` — the project
  (clips, cuts, names, order).
- `~/Library/Application Support/Nuru/recovery/viewer.json` — grade values, LUT
  path, desqueeze factor, crop, playhead, preview quality and mute.

Both are written 0.7 s after an edit or viewer change, when playback pauses, when
the window closes and when Nuru quits. On the next launch Nuru restores them
automatically and shows **Restored last session**.

File menu (`Nuru` window): **New Project** (⌘N, clears timeline and recovery),
**Open Project…** (⇧⌘O, `.pfilm`), **Save** (⌘S), **Save As…** (⇧⌘S). `Save` asks
for a path the first time. The timeline header shows the project name.

## LUT Library (Slice 3.4)

The grade bar has **LUT Library** next to **Load LUT…**. It lists every `.cube` /
`.lut` in `~/Library/Application Support/Nuru/luts/<Category>/`, grouped by
category. Select a look to load it; the viewer and export use it at once. **No LUT**
clears it; **Reload Library** rescans the folder.

Run `./scripts/fetch-luts.sh` once to install **133 free LUTs** in 12 categories:

| Category | LUTs | What it is |
|---|---|---|
| LUMIX V-Log | 15 | Panasonic official V-Log → V709 + 14 LUMIX Color Lab creator V-Log looks |
| LUMIX Photo Styles | 8 | Color Lab Standard-base looks (Deep Forest, Golden Hour, Night Time, Teal Orange) |
| Cinematic, Film stocks, Wedding & Portrait, Travel & Nature, Moody, Black & White, Clean & Commercial, Vintage, Bold & Stylized | 97 | EditClips free LUT library (Rec.709 in/out) |
| Log conversions | 13 | Camera log → Rec.709, including V-Log → Rec.709 |

Sources and licences are in [`docs/luts.md`](../luts.md) and in `_licences/` in
the LUT folder. **LUMIX Lab Top 10** is shown only inside the LUMIX Lab app
(Panasonic publishes no list or file links), and the original LUMIX Color Lab
photo-style LUTs (Natural / CineLike / Standard) need a free LUMIX BASE TOKYO
login. Export those `.cube` files from the app or download them, drop them into
`~/Library/Application Support/Nuru/luts/LUMIX V-Log/` (or your own category) and
click **Reload Library**. **Load LUT…** still opens any single file.

## Preview quality, speed and thermals (Slice 3.5)

**Preview: Full / 1/2 / 1/4** scales the viewer drawable size only. The 4K
hardware decoder and export always stay full quality; smaller preview reduces Metal
fragment work and display scanout, not decoder load:

| Preview | Drawable | Avg / max Metal render (4K + LUT + grade) | Frames / dropped | CPU / RAM |
|---|---|---|---|---|
| Full | 3840×2560 | **4.45 / 8.96 ms** | 120 / 0 | 4.6 % / 52.6 MB |
| 1/2 | 1920×1280 | **2.00 / 6.01 ms** | 120 / 0 | 4.2 % / 51.4 MB |
| 1/4 | 960×640 | **1.77 / 6.68 ms** | 120 / 0 | 4.7 % / 52.1 MB |

Advice: on an M3 the full-quality preview already runs well above real time, so
1/2 is enough on battery or a warm laptop; 1/4 gives the lowest GPU work and heat.
It does not change export quality or time.

While paused, the viewer draws only when the picture changes (seek, pause, grade,
crop, desqueeze) and stops after the frame settles; while playing it draws at the
source frame rate (25 fps here, not 60). With a 4K clip loaded and paused, Nuru's
idle CPU fell from **40.7 %** to **3.9–4.2 %** (RSS ≈ 121 MB).

Export stays hardware VideoToolbox HEVC Main 10 / H.264 High / ProRes 422 with no quality cut.
Further speed without quality loss is planned: smart render for untouched clips
and background/queue export.

## Export (Slice 5.1, Silver Screen)

**Export…** (⌘E, toolbar and Timeline bar) opens the sheet and saves the whole
timeline to a new file. Export now runs through the **same shared Metal shader
graph as the viewer**: grade, 33³ LUT, anamorphic desqueeze, crop, GPU effects
(B&W, grain, vignette, blur, chroma key), CoreText titles, PiP overlays and
captions are all baked into the output. Each frame goes `AVAssetReader` (10-bit) →
Metal → `AVAssetWriter` / VideoToolbox hardware encoder. Per-clip looks saved with
**Tools → Save Current Look to Selected Clip** are applied during export: each
clip's distinct `.cube` LUT is loaded once and replaces the global LUT for that
clip's frames (missing or invalid LUT files are logged and skipped). Clips with a
different size or aspect ratio are fitted inside the project canvas with black
bars; they are never stretched.

**Planner (`nuru-core` `export.rs`).** The sheet asks the Rust planner
(`plan_native_export`) for size, container, bitrate and an estimated file size.
Size presets are **480p, 720p, 1080p, 1440p, 4K and 6K**, fitted to the picture
shape (2.39:1 at 4K is 3840×1600; 1.6× desqueeze of 3840×2560 at 4K is
3840×1600). Tick **1080p / 720p / 480p** under Multi-size batch to write extra
files named `film-<size>.<ext>` next to the main export, one after another.

**Atomic writes.** Every export is written to the core `export::part_path`
location (`.<name>.<ext>.part`) and renamed to the real name only after the
writer or ffmpeg succeeds. A failed or cancelled export never leaves a broken
file under the final name.

| Format | Engine | Video | Audio |
|---|---|---|---|
| MOV · HEVC 10-bit | VideoToolbox | HEVC Main 10, 10-bit, BT.709 tags | AAC stereo 48 kHz 192 kbit/s |
| MP4 · H.264 | VideoToolbox | H.264 High 8-bit | AAC stereo 48 kHz 192 kbit/s |
| MOV · ProRes 422 | VideoToolbox | Apple ProRes 422 (`apcn`), 10-bit 4:2:2 | LPCM 32-bit float stereo 48 kHz (`pcm_f32le`) |
| AVI | ffmpeg fallback | H.264 + MP3 192 kbit/s | MP3 |
| MKV | ffmpeg fallback | stream copy of H.264 render + AAC | AAC |
| GIF | ffmpeg fallback | 25/2 = 12.5 fps palette-optimised, width ≤ 480 px, max 20 s | none |
| FLAC | ffmpeg fallback | none (64×64 intermediate for the graph) | FLAC lossless 48 kHz |
| Opus | ffmpeg fallback | none | Ogg Opus 160 kbit/s stereo 48 kHz |

**ffmpeg fallback** is auto-detected on PATH and in `/opt/homebrew/bin`,
`/usr/local/bin`, `/usr/bin` (`FFmpeg.locate()`). If ffmpeg is missing the sheet
shows an orange hint (`brew install ffmpeg`); native formats still work.

**Live benchmark (Apple M3, 2026-12-24):**

| Test | Output | Frames | Time | Speed | ffprobe |
|---|---|---|---|---|---|
| P1011097, 33³ V-Log LUT + grade + 1.6× desqueeze + title + logo PiP, **4K planner** | 3840×1600 HEVC MOV, 8.0 MB | 120 / 4.80 s | 1.93 s | **2.49× realtime** | hevc, yuv420p10le, bt709 |
| P1011097, LUT + grade + 1.6× desqueeze, full 6144×2560 | 20.2 MB | 120 | 4.41 s | 1.09× realtime (hardware ceiling at 15.7 MP) | hevc, yuv420p10le |
| Anamorphic fixture 1920×1280, 1.6× desqueeze, ProRes 422 | 3072×1280 MOV, 41.2 MB | 48 / 2.00 s | 0.45 s | **4.42× realtime** | prores, yuv422p10le |
| Anamorphic fixture, 1.6× desqueeze, H.264 MP4 | 3072×1280 MP4, 3.3 MB | 48 | 0.68 s | **2.96× realtime** | h264, yuv420p |
| Anamorphic fixture, MKV fallback | 3072×1280 MKV | 48 | 0.77 s | 2.59× realtime | h264 in matroska |
| Anamorphic fixture, GIF fallback | 480×200 GIF | 25 | 0.55 s | 3.67× realtime | gif |
| P1011097, ProRes 422 + PCM at 1080p | 1620×1080 MOV | 120 | 0.62 s | **7.73× realtime** | prores yuv422p10le + pcm_f32le stereo 48 kHz |
| P1011097, FLAC / Opus fallback | 48 kHz stereo | 120 | 0.53 / 0.54 s | 9.12× / 8.87× realtime | flac / opus stereo 48 kHz |

**Gamma check:** the anamorphic fixture's mean luma is 134.03; the bypass
H.264 export at 1.6× desqueeze decodes to 131.67 (Δ −2.36 levels from scaling
and YUV rounding), so there is no gamma shift. HEVC output is tagged BT.709
primaries/transfer/matrix. Export tests cover planner sizes, atomic `.part`
cleanup, ProRes + LPCM audio, ffmpeg MKV/GIF/FLAC fallback, B&W FX and a
CoreText title overlay composited into the file.

**App icon and branding:** `scripts/make-app-icon.sh` builds
`macos-app/Resources/Nuru.icns` (16–1024 px) from `docs/media/logo.png`;
`Info.plist` declares `CFBundleIconFile = Nuru` and version 0.3.0. Upstream
`data/io.github.the_cate_tech.PhosphorFilm.*`, the Phosphor hicolor icons and
`build-aux/` Linux packaging are removed; the Makefile builds and tests the
macOS app.

## Opening files and window behavior

Nuru is a single-window editor. Open a movie with Finder **Open With → Nuru**,
`open -a Nuru clip.MP4`, the **Add Clip…** button, or drag files onto the window.
`.pfilm` projects open in the same window. Info.plist registers `public.movie`
and the `baraka.nuru.pfilm` project type, and disables macOS window restoration so
old windows do not come back. Timeline clip thumbnails are clipped to the 36 pt
clip bar. The main window minimum is 1240×760 pt, so the grade, transport and
timeline rows stay on one line without clipping. The viewer redraws itself on
load, on paused edits and during playback.

## Tested media and numbers

Measured on Apple M3 with `scripts/playback-benchmark.sh 10`:

| Clip | Grade | Output | Frames | Avg / max render | Dropped | CPU | Peak RAM |
|---|---|---|---|---|---|---|---|
| `P1011097.MP4` (Lumix open gate 3840×2560 HEVC Main 10, 25 fps) | none | x420 10-bit | 120 / 120 | 2.97 / 10.27 ms | 0 | 9.2 % | 54.5 MB |
| `S5II_4K_10bit_422.MOV` (3840×2160 H.264 High 4:2:2 10-bit, 23.976 fps) | none | x420 10-bit | 95 / 95 | 2.90 / 6.97 ms | 0 | 10.2 % | 53.9 MB |
| `P1011097.MP4` | 33³ V-Log LUT + grade | x420 10-bit | 120 / 120 | **3.62 / 7.24 ms** | **0** | 8.9 % | 56.5 MB |
| `anamorphic_1.6x_squeezed_1920x1280.MOV` | desqueeze 1.60× | x420 10-bit | 48 / 48 | **2.17 / 4.53 ms** | **0** | 7.1 % | 35.8 MB |

The Slice 2.2 gate is **< 8 ms per frame** with the LUT and grade active; measured
3.62 ms average at 3840×2560. The Slice 2.3 gate is grid cells 160 × 160 (1:1)
with 0 dropped frames; passed.

## Menu and help

- **Nuru → About Nuru**: version, GPL-3.0-or-later licence and credits for
  Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).
- **Help → Nuru Quick Guide** (⌘?): short guide to this build.
- **Help → Nuru User Manual on GitHub**: opens this manual.

## Limits in this slice

- Export carries the live AVAudioEngine multi-track mix: camera, Audio 1–4 and
  narration, each with its clip volume and pitch-preserved speed. The mix is
  rendered offline at 48 kHz stereo and written as AAC in HEVC/H.264 MP4/MOV or
  PCM in ProRes; ffmpeg formats get the same mix. If every voice is muted the
  export is silent instead of falling back to camera audio. Titles, PiP and GPU
  effects are included in export.
- Clips of different frame sizes are fitted (letterboxed or pillarboxed, never
  stretched) inside the project canvas in export.
- The grade, desqueeze and crop controls are viewer-wide defaults; per-clip looks
  (grade, LUT path, desqueeze, crop) are saved in `.pfilm` with **Save Look** in
  the Color inspector or **Tools → Save Current Look to Selected Clip**, and
  restored with **Restore Look** or **Restore Selected Clip Look**.
- Per-clip mute and solo are saved in `.pfilm` and undo/redo with the other edits.
- Crop is a centred aspect crop (presets). Freehand crop edges and move/zoom inside
  the crop come later. Size examples use even rounding for encoders.
- Export skips empty timeline gaps rather than padding them with black (cut tools
  and drag move can leave gaps). Previews run at the source frame rate; preview
  quality reduces GPU/display work only, not 4K decoding.
- Side panels (left media/projects, right inspector) are planned only; the grade,
  LUT, desqueeze, crop and timeline controls stay where they are for now.
- Closing/opening recovery is automatic; the window-close and ⌘Q save path is
  wired to `willTerminate`/`onDisappear` but was not automated in the checks (the
  autosave files were verified from a live launch).
- Desqueeze uses Full Frame coverage, Stretch Width and no extra vignette crop or
  delivery-aspect crop in the viewer. The core supports all of them; the UI
  exposes them when clips get their lens settings.
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is
  the safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not
  crushed to 8 bits.
- The app is ad-hoc signed for local use, not notarised.


## Range editing, thumbnails and crash-safe autosave (Slice 3.2)

- **Range selection:** hold `Shift` and drag on the timeline strip. The selected
  span turns orange and a range row appears with **Copy Range**, **Cut Range**,
  **Delete Range**, **Slow 0.5×**, **Fast 2.0×** and **Clear**. Cut and delete
  ripple later clips left (one undo step); slow stretch keeps pitch in the audio
  mixer and lengthens the timeline.
- **Thumbnails:** clip bars show cached frame thumbnails from a bounded
  background cache (24 entries, 160 px, LRU + byte budget). A 12-clip timeline
  stays inside the cache budget instead of growing RAM.
- **Speed badge:** clips at non-1× speed show e.g. `0.5×` next to the name.

### Crash-safe autosave and exact recovery

Nuru keeps two copies while you edit:

1. The **core session** (`nuru-core` `autosave`): a locked JSON copy in
   `~/Library/Application Support/Nuru/recovery/`. A live run holds an OS file
   lock, so only a dead run's copy can be recovered. The lock disappears with
   the process on a crash or force-quit.
2. `session.pfilm` + `viewer.json`: fallback project copy and viewer settings
   (grade, LUT, desqueeze, crop, playhead, preview quality, mute).

On launch Nuru asks the core to recover the newest dead-session copy into
`session.pfilm` (byte-for-byte the last edited state), then loads it. A normal
quit removes the core copy. Verified by `EditStressTests`: 25 rapid edits and
undo/redo during playback, 0 crashes, 0 dropped frames, 12-clip scrub average
about 10 ms (target under 16 ms), and a simulated force-quit whose recovered
`.pfilm` is byte-for-byte identical to the saved project.


## Multi-track audio, pitch-preserved speed and Clap Sync (Slice 4.1)

- **Mixer:** camera audio, **Audio 1–4** and **Narration** play through
  `AVAudioEngine`. Each clip is a voice: `AVAudioPlayerNode` →
  `AVAudioUnitTimePitch` (rate 0.1×–8.0×, pitch 0 = preserved) → main mixer.
  When a timeline has audio clips, the AVPlayer track is muted and the mixer
  owns all sound; the composition track remains the fallback.
- **Adding audio:** the **Add Audio** menu adds a backup recording to Audio 1–4
  or a voice-over to Narration at the playhead. Blue lanes show audio tracks
  and the purple lane shows narration. Right-click a lane for volume
  (50 / 100 / 150 %), speed and **Remove Audio Clip**. Camera clips are muted
  from the mixer only for picture playback; clip volume 0 silences one clip.
- **Narration meter:** a tap on narration voices feeds the waveform meter next
  to **Mute** (RMS mapped to 0–1).
- **Speed:** right-click a video clip → **Speed** (50 %, 100 %, 200 %, 400 %),
  or Shift-drag a range and use **Slow 0.5×** / **Fast 2.0×**. Timeline
  composition scales the video and timeline length; audio speed is handled by
  the mixer with pitch lock. Offline check: 440 Hz tone at 50 % renders 441 Hz
  in 2.03 s; at 200 % renders 441 Hz in 0.51 s.
- **Clap Sync:** right-click a video clip → **Clap Sync with Audio…**, choose
  the backup/Kioo file. Nuru decodes both to 8 kHz mono via `AVAssetReader`
  (`AudioDecoder`), calls `nuru-core` `audiosync::find_offset` through
  `clapSync8k`, and places the backup on Audio 1 at the aligned time. Status
  line reports the offset in ms and confidence. The synthetic fixture
  `Kioo_backup_clap_offset_350ms.wav` detects **+350.38 ms** (within ±5 ms of
  350 ms, confidence 1.00); a real Kioo backup shifted by 2 s detects
  **+2000.0 ms**.


## Titles, PiP overlays, aspect presets and GPU effects (Slice 4.2)

- **Aspect presets:** the Effect row under the grade sliders has one-click
  framing buttons: **16:9**, **9:16 Short**, **4:5**, **1:1**, **Scope 2.39**.
  They set the same crop used by the Crop menu and guides.
- **GPU effects (Metal fragment shader):** toggles **B&W** and **Chroma key**,
  sliders **Grain**, **Vignette** and **Blur**. Chroma key replaces green-screen
  pixels with black; vignette darkens corners; grain animates with timeline
  time; blur is a 5-tap shader sample of the decoded plane (works on YUV and
  BGRA). Verified on a synthetic frame: B&W equal channels, keyed green under
  30, vignette corner darker by 40+, grain changes pixels, blur softens a sharp
  edge.
- **Titles (CoreText):** **Add Title…** opens a sheet with templates mapped
  from `nuru-core` `titles.rs`, text, size (0.02–0.30 of picture height), bold,
  box behind text and opaque title card. Titles go on **Overlay 1 or 2** at the
  playhead for 2.5 s. Text family, ARGB color/background, alignment and
  animation (fade/rise/drift/drop envelope) follow `TitleInfo` from the core.
  A 320×180 alignment check shows top-aligned text in rows 20–37 and
  bottom-aligned text in rows 144–161, so texture orientation is upright.
- **PiP / 2 overlay tracks:** **Add PiP Image** places a still on Overlay 1
  (bottom-right, 27 % width, 3.5 % margin) or Overlay 2 (top-right), preserving
  the image aspect inside the visible picture aspect. Overlay lanes show yellow
  **T** (title) and teal **PiP** bars; right-click to remove or rename.
  `OverlayCompositor` caches up to 8 title and 8 image textures and includes an
  overlay only while the playhead is inside its time range.
- **Live benchmark:** P1011097.MP4 with the official 33³ V-Log LUT + grade,
  1.6× desqueeze (output aspect 2.400), CoreText title and logo PiP on
  Overlay 2: **120/120 frames, 0 dropped, 7.17–7.29 ms average GPU frame time**
  (max 13.4 ms), 5.2 % CPU, 72.2 MB RAM, 10-bit x420 path preserved.


## Local AI: captions, assistant and command bus (Phase 6)

Open **Tools → Local AI: Captions, Assistant, Command Bus…** in the effect row.
Everything runs on this Mac; Nuru downloads nothing and sends nothing off the
machine.

- **Captions:** choose a speech engine (whisper.cpp `ggml-*.bin` model or
  faster-whisper model) and a language, then press **Write Captions**. Nuru
  mixes the timeline audio, converts it to 16 kHz mono WAV, runs the local model
  and groups words into captions (max 74 characters / 6 seconds). Captions are
  saved inside the `.pfilm`, shown live with a boxed bottom style and burned
  into exports. Use **Import SRT…**, **Export SRT…** and **Clear Captions** to
  work with subtitles; a caption batch is one undo step.
- **Assistant:** choose a `.gguf` chat model; Nuru starts `llama-server` on a
  random loopback port with a random key and shows **Eject** to free memory.
  Ask in plain words. The model sees the clip list, durations and captions, not
  the picture or sound. It may only propose `split`, `delete`, `speed`,
  `volume`, `rename` and `set_duration` edits for existing clips. Review the
  proposals and press **Apply** — one **Undo** reverts the whole batch.
- **Command bus:** off by default. Switch on **Let local tools control Nuru**
  to listen on `~/Library/Application Support/Nuru/nuru.sock` (permissions
  0600, local only, no TCP port). Try
  `/Applications/Nuru.app/Contents/MacOS/nuru --cmd '{"cmd":"status"}'`.
  Supported commands are listed in `docs/COMMANDS.md`.
- **Limits:** Nuru does not bundle speech or chat models. Install whisper.cpp
  and a `ggml-*.bin` model, or llama.cpp (`llama-server`) yourself. Captions
  keep whisper.cpp segment timestamps, and the sheet lists captions rather than
  editing them word by word (edit an SRT file and import it). The assistant has
  no frame vision in this build.


## Workspace tools, scopes, wipe, relink and export presets (0.5.1)

- **Tools menu (effect row):** Before/After Wipe, Scopes, Auto-Reframe Subject
  (crop), Save Current Look to Selected Clip / Restore Selected Clip Look (enabled
  when a clip is selected), Project Canvas, Zoom Timeline In / Out / 100%,
  Recovery Snapshots…, Relink Missing Media…, Save Copy with Media…, Diagnostics…
  and Local AI.
- **Scopes:** the Scopes panel shows Waveform, RGB Parade or Vectorscope traces
  of the current frame. It now uses the last decoded frame when playback is
  paused, so toggling or seeking while paused updates the scope; **Close** hides
  the panel.
- **Before/After Wipe:** drag anywhere on the viewer or drag the divider. The
  left side shows the raw picture before the grade, the right side shows the
  graded picture, with BEFORE / AFTER labels. It works together with Scopes.
- **Mute / solo:** select a clip to show **M** and **S** next to **Vol**. Both are
  stored in the `.pfilm` clip, survive save and reopen, and undo/redo with
  **Undo** / **Redo**.
- **Relink sheet:** when recovery or an opened project has offline media, Nuru
  opens **Relink & Portable Project** automatically and lists each missing file.
  **Relink Folder…** searches a chosen folder and its subfolders by file name;
  **Save Copy with Media…** collects the project and media; otherwise the sheet
  says all media files are online.
- **Export presets:** the Preset menu updates Format, the planner line and the size
  estimate. Choosing another Format by hand updates Preset too, showing
  `Custom — <format>` for ffmpeg-only formats; multi-size batch buttons appear
  only for native formats. Long planner notes wrap instead of clipping.
- **Checks:** Rust `clip_audio_state` test covers mute/solo save, reopen, solo
  replacement, undo/redo and invalid ids; Swift `ExportTests` cover a per-clip LUT
  applied in export and a mixed-size timeline where the second clip is letterboxed
  with black bars, not stretched.
