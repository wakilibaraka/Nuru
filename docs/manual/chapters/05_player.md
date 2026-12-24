# 5. Player and timeline (Slices 2.1–3.1)

The Nuru window is a 10-bit, zero-copy player and native timeline with a real-time
3D LUT, colour grade and anamorphic desqueeze. It puts VideoToolbox decoded frames
straight into Metal with no CPU pixel copies.

## Open and play

1. Start Nuru from `macos-app/build/Nuru.app` (or run `swift run --package-path macos-app nuru`).
2. Click **Open…** (⌘O) or drag a `.MOV` / `.MP4` onto the window.
3. Click **Play** or press **Space**. Drag the slider to scrub.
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

## Timeline (Slice 3.1)

The bottom **Timeline** bar shows the video track of the open project:

- **Add Clip…** (⌘O, or drag files onto the window): adds each clip to the end of
  the timeline. The project model lives in `nuru-core` (`.pfilm`).
- **Clips** are drawn as bars scaled to their length. Click or drag on the strip to
  move the playhead. The white line is the playhead.
- **Play** (Space) plays the whole timeline in real time. Nuru builds an
  `AVMutableComposition` from the clips; gaps show black. The same zero-copy 10-bit
  Metal path renders the frames.
- **Split at Playhead** (`S`): splits the video clip under the playhead through
  `nuru-core`.
- **Undo** (⌘Z) and **Redo** (⇧⌘Z): core undo/redo stack; the timeline and viewer
  rebuild after each edit.

Timeline scrub benchmark (`scripts/timeline-benchmark.sh 12 12`, release build,
Apple M3): **12 clips** of `P1011097.MP4` (0.4 s each, 4.80 s timeline):
118 / 118 frames rendered, output **x420 10-bit**, **0 dropped frames**, **7.4 %
CPU**, **48.6 MB RAM**, scrub seek-to-first-frame latency **avg 19.0 ms**, **p95 /
max 42.3 ms** across 12 seeks. The automated test
(`testTimelinePlaysTwelveClipsAndScrubs`) also checks split + undo through the core
(12 clips → 13 → 12).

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

- Timeline playback covers the video track only. Audio tracks, trim handles, drag
  to move, delete, reorder, copy/paste and autosave come in later Phase 3 slices.
- Clips of different frame sizes play at the first clip's natural size; the
  viewer does not fit mixed sizes yet.
- The grade and desqueeze controls are still viewer-wide; they are not saved per
  clip in `.pfilm` yet.
- Desqueeze uses Full Frame coverage, Stretch Width and no extra vignette crop or
  delivery-aspect crop in the viewer. The core supports all of them; the UI
  exposes them when clips get their lens settings.
- No export yet (Phase 5).
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is
  the safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not
  crushed to 8 bits.
- The app is ad-hoc signed for local use, not notarised.
