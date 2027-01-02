# 2 · Essential Tier

**Essential** is the lightest mode. It keeps the basic cut, colour, LUT, crop and
export tools and turns off the heavy extras. Use it for fast edits on any Apple
Silicon Mac, or when you want a quiet fan and a long battery life.

![Essential mode with one S5II clip, the right rail limited to Color, LUTs, Crop and Export, and the 2 picture + 2 audio budget in the footer](../images/02-essential-mode.jpg)

Switch to Essential in the top header, or with **Experience Mode → Essential**.

## What Essential changes

- **Two picture clips maximum.** Video clips, still images and titles on the
  picture lanes count toward the limit of 2. A third picture clip is refused.
- **Two separate audio clips maximum.** Audio 1–8 and Narration clips count
  toward the limit of 2. Camera audio inside your two video clips is part of the
  video and does not count as a separate audio clip. A third separate audio clip
  is refused.
- **No desqueeze.** The Anam. tab and desqueeze controls are hidden. `D` and the
  desqueeze menu do nothing in Essential. Export uses a desqueeze factor of 1.0.
- **Basic edits stay on.** Add clips, drag to move, trim handles, Split, Delete,
  Close Gaps, copy/paste, Duplicate, undo/redo, autosave, full colour grading,
  LUT Library, crop and guides remain available.
- **Light engine path.** The viewer uses a 1/4 size Metal drawable. The timeline
  hides filmstrip thumbnails and waveforms. Ruler hover skimming and audio
  scrubbing are off. Scopes, wipe analysis, regular dropped-frame polling and
  most Effects tools are off. Frame counters update ten times a second instead
  of on every frame. Background thumbnail and waveform jobs also wait while
  playback runs in Creator and Cinema Pro; Essential does not start those jobs.
- **Less furniture.** The right rail shows **Color**, **LUTs**, **Crop** and
  **Export** only. The Media Pool organizer, Clean Feed, utility windows and
  audio polish are off. Essential shows the clip list in the Media Pool instead.
- **Effects stay saved.** Essential hides the Effects panel (B&W, grain,
  vignette, blur, chroma key) and the reference wipe. Active effects are hidden,
  not erased. Nuru keeps them and restores them when you return to **Creator**
  or **Cinema Pro**. The status line says
  `Mode: Essential · effects hidden until Creator or Cinema Pro`.
- **Quick Export is shorter.** The top-right Export menu shows 1080p, 720p and
  480p first. Advanced Export… still opens the full export sheet.

## Switch modes safely

1. Click **Essential**, **Creator**, or **Cinema Pro** in the top header.
2. Read the status line. It reports `Mode: Creator` (or the mode you picked).
3. If you pick Essential while the project has more than 2 picture clips or more
   than 2 separate audio clips, Nuru **does not** cut the project. It refuses
   the switch, stays in the current mode, and shows:
   `This project exceeds the Essential limit. Use Creator or Cinema Pro.`
4. To work in Essential, use a new project or first delete clips until the
   project has at most 2 picture clips and 2 separate audio clips.
5. Nuru remembers the mode with the workspace layout. A saved session with a
   large project also falls back to Creator when Essential cannot hold it.
6. Effects active before you switch to Essential stay saved. They return when
   you switch back to Creator or Cinema Pro.

## Where the tools are

- **Top header:** workspace switcher, **Essential / Creator / Cinema Pro**,
  theme toggle (Film / Paper), shortcut preset, amber **Export ▾**.
- **Left rail:** **Media** (clip list and Import Clips…), **Audio** (add Audio
  1–8 or Narration, mute), **Titles** (title templates and PiP in Creator).
- **Right rail in Essential:** **Color** (grade sliders, A/B Split Line, Reset
  Grade), **LUTs** (LUT Library, Load LUT…, LUT Mix), **Crop** (crop chips, aspect
  readout, Guides), **Export** (formats, sizes, options).
- **Viewer controls:** transport (`|< -5s`, play, `+5s >|`), timecode, A/B
  split line, mute, Fit, Preview menu, and the floating framing/Open-Gate pill.
- **Timeline toolbar:** Add Clip…, Split, Detach Audio, Delete, Close Gaps,
  Undo/Redo, Marker, Snap, Fit, Export….
- **Details bar:** resolution, frame colour format, frame time, dropped frames,
  mode warning and active theme.

## Everyday edits

### Open, play and scrub

1. Start Nuru from `macos-app/build/Nuru.app` (or run
   `swift run --package-path macos-app nuru`).
2. Click **Add Clip…** (`⌘O`) or drag one or more `.MOV` / `.MP4` files onto the
   window.
3. Click **Play** or press `Space`. Drag the slider or the timeline strip to
   scrub. Use the scroll wheel over the timeline to scrub, Shift/⌘-scroll to zoom, or pinch on the trackpad; scroll the playback slider to seek (Option = one frame). `←` / `→` step one frame; `Home` / `End` jump to start or end.
4. The line under the player shows resolution, pixel format, frame time, frames
   rendered and dropped frames.

Nuru asks AVFoundation for 10-bit biplanar video
(`kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange`, shown as
`x420 (10-bit biplanar video range)`). That keeps 10-bit Lumix footage at 10 bits
from decoder to shader.

### Cut, trim, move and copy

- Click a clip bar to select it. Double-click or **Rename…** gives it a new name.
- **Trim handles:** select a clip and drag the white handle at its left or right
  edge. The head handle trims the in-point; the tail handle trims the end. One
  undo step per drag.
- **Drag move / reorder:** drag a clip sideways. It snaps to nearby clip edges
  (0.25 s), never overlaps, and reorders past a neighbour.
- **Split** (`S` or `⌘B`), **Trim In** (`Q`), **Trim Out** (`W`), **Delete**
  (`⌫`) ripple-delete the selected clip. Every edit is one undo step.
- **Copy / Paste** (`⌘C` / `⌘V`): Paste places the clip at the playhead and
  pushes later clips right.
- **Range selection:** hold `Shift` and drag on the timeline. Buttons copy, cut,
  ripple-delete, slow (0.5×) or fast (2.0×) the range.
- **Undo / Redo:** `⌘Z` / `⇧⌘Z`.

### Grade, LUT and crop

- **Color:** WB Temp and Tint, Exposure (−3…+3 EV), Shadows, Highlights,
  Contrast, Saturation, LUT Mix. **A/B Split Line** (`B` or `⌥B`) shows raw on the left and graded on the right with a draggable line in the middle; double-click the line to centre it. **Reset Grade** returns to neutral and keeps the LUT. Scroll the wheel over any scrubber to adjust it, Shift for coarse and Option for fine.
- **LUTs:** **LUT Library** lists every `.cube` / `.lut` in
  `~/Library/Application Support/Nuru/luts/<Category>/`, grouped by category.
  **Load LUT…** opens one file. **No LUT** clears it; **Reload Library** rescans.
  Run `./scripts/fetch-luts.sh` once to install 265 free LUTs in 14 categories
  (the 191-entry S5 II LUT, recipe, preset & grade catalog and `luts-creators.md`
  land in `_catalog/` and are described in [Feature Reference](05_feature_reference.md)).
- **Grade order** (same as `core-rs/src/grade.rs`): LUT → white balance →
  exposure in linear light (gamma 2.2) → shadows / highlights → contrast →
  saturation. The GPU test compares Metal output with the Rust reference: max
  error **0.0031** (8-bit steps are 0.0039).
- **Crop:** Off, 16:9, 9:16, 1:1, 4:5, 4:3, 2.39:1, 2.76:1. The Crop panel
  names the use and shows the output size (for example
  `9:16 · Reels · Shorts · TikTok · 1440×2560`).
- **Guides** (`G`): Off → Thirds → Social safe (dashed 90 % area). Guides follow
  crop, desqueeze and window size.

### Audio playback

Clip sound plays in sync with the picture. **M** mutes or unmutes. At the end,
playback pauses and the playhead returns to the start, so **Play** restarts.

### Save, recover and export

- `⌘N` New Project, `⇧⌘O` Open Project (`.pfilm`), `⌘S` Save, `⇧⌘S` Save As.
- Nuru autosaves 0.7 s after an edit or viewer change and when playback pauses.
  After a crash or force-quit, the next launch restores the exact `.pfilm` state
  and shows **Restored last session**.
- **Export ▾** shows 1080p, 720p and 480p first in Essential. Export bakes the
  grade, LUT, crop and audio into HEVC 10-bit MOV or H.264 MP4 through the same
  Metal shader graph as the viewer. **Advanced Export…** opens formats such as
  ProRes 422, plus multi-size batch and −14 LUFS normalisation.

## Essential fast path check

In a 15-minute Essential soak on a Mac with two 30 s 3840×2560 25 fps S5II HEVC
clips and an AAC track, the app used **0.0 % CPU when idle** and **4.95–6.90 %
CPU while playing** (median **5.94 %**). Peak memory was **214.6 MB** with
**0 dropped frames** across 21,799 rendered frames. The Nuru window stayed at
1440×900 on the primary display. The 4K export test ran at **2.23× realtime**.
Numbers depend on your Mac, footage resolution and frame rate. Use these as a
relative guide: Essential lowers playback load, and 4K media still needs a faster
Mac or a lower preview size.

For a full lesson, see [Scenario Recipes](06_scenario_recipes.md).
