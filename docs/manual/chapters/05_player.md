# 5. Player, timeline and export (Slices 2.1–5.1)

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

## Timeline (Slices 3.1–3.2)

The bottom **Timeline** bar shows the video track of the open project:

- **Add Clip…** (⌘O, or drag files onto the window): adds each clip to the end of
  the timeline. The project model lives in `nuru-core` (`.pfilm`).
- **Clips** are drawn as bars scaled to their length. Click a clip to select it (white
  outline). Click or drag on the strip to move the playhead. The white line is the
  playhead.
- **Play** (Space) plays the whole timeline in real time. Nuru builds an
  `AVMutableComposition` from the clips; gaps show black. The same zero-copy 10-bit
  Metal path renders the frames.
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
  rebuild after each edit. Every split, trim, delete and rename is one undo step.

Timeline scrub benchmark (`scripts/timeline-benchmark.sh 12 12`, release build,
Apple M3): **12 clips** of `P1011097.MP4` (0.4 s each, 4.80 s timeline):
118 / 118 frames rendered, output **x420 10-bit**, **0 dropped frames**, **7.4 %
CPU**, **48.6 MB RAM**, scrub seek-to-first-frame latency **avg 19.0 ms**, **p95 /
max 42.3 ms** across 12 seeks. The automated test
(`testTimelinePlaysTwelveClipsAndScrubs`) also checks split, trim in/out, ripple
delete, rename and undo through the core.

## Crop (Slice 3.2)

The **Crop** menu in the grade bar (next to Desqueeze) gives a centred crop of the
picture: Off, 16:9, 9:16, 1:1, 4:5, 4:3, 2.39:1 and 2.76:1. The viewer shows the
cropped picture at the chosen shape; desqueeze is applied first, then the crop.
Export writes the cropped size. Crop, like grade and desqueeze, is viewer state for
now, not yet stored per clip in `.pfilm`.

## Export (Slice 5.1)

**Export…** (⌘E, toolbar and Timeline bar) opens a small sheet and saves the whole
timeline to a new file. The current grade, LUT, desqueeze and crop are **baked in**
to the exported pictures. Two formats are offered:

- **MOV · HEVC 10-bit** — best for Lumix 10-bit footage. Hardware HEVC Main 10
  (10 bits per component, 4:2:0); smaller files, good for archive and Apple devices.
- **MP4 · H.264** — best for sharing. Hardware H.264 High 8-bit; plays on almost
  any phone, TV or web site.

Output size follows the first clip: source size × desqueeze factor, then the crop
aspect (for example 3840×2560 cropped to 16:9 writes 3840×2160; the 1920×1280
anamorphic fixture at 1.6× cropped to 1:1 writes 1280×1280). Bitrate is set for
high quality (about 0.09 bits per pixel per frame for HEVC, 0.18 for H.264, clamped
to 6–160 Mbit/s). Colour tags are written as BT.709 (primaries, transfer, matrix).

Sound from the source clips is included as **AAC stereo 48 kHz** (192 kbit/s). If
a clip has no audio, the export has no sound. A progress bar shows the export
state and the finished summary shows file size, format, frame count and speed.

Export benchmark (`scripts/export-benchmark.sh`, release build, Apple M3,
`P1011097.MP4` 4.80 s at 3840×2560 with the 33³ V-Log LUT and grade baked in):

| Format | File | Frames | Audio | Time | Speed |
|---|---|---|---|---|---|
| HEVC 10-bit MOV (Main 10, yuv420p10le) | 12.7 MB | 120 | AAC stereo 48 kHz | 2.86 s | **1.68× realtime** |
| H.264 MP4 (High, yuv420p) | 22.0 MB | 120 | AAC stereo 48 kHz | 2.80 s | **1.71× realtime** |

The export test `testExportBakesDesqueezeCropAndKeepsTenBit` exports the
anamorphic fixture at 1.6× with a 1:1 crop. The H.264 file decodes to 1280×1280
with grid cells **160×160 px** (desqueeze + crop baked), and the HEVC file's format
description reports **10 bits per component**. `testExportBakesGradeAndIncludesAudio`
checks that a +1.5 EV exposure brightens exported frames and that an AAC track is
written.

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

- Timeline playback and export cover the video track only. Audio tracks, mixer,
  clip volume/mute, drag to move, trim handles, reorder, copy/paste, autosave and
  the `.pfilm` save/open window come in later Phase 3 slices. Source clip audio is
  exported as AAC stereo.
- Clips of different frame sizes play (and export) at the first clip's natural
  size; mixed sizes are not fitted to the canvas yet.
- The grade, desqueeze and crop controls are still viewer-wide; they are not saved
  per clip in `.pfilm` yet.
- Crop is a centred aspect crop (presets). Freehand crop edges and move/zoom inside
  the crop come later.
- Export skips empty timeline gaps rather than padding them with black (cut tools
  keep the video track gapless today). Speed ramps, transitions and titles are not
  in export yet.
- Desqueeze uses Full Frame coverage, Stretch Width and no extra vignette crop or
  delivery-aspect crop in the viewer. The core supports all of them; the UI
  exposes them when clips get their lens settings.
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is
  the safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not
  crushed to 8 bits.
- The app is ad-hoc signed for local use, not notarised.
