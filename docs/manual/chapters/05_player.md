# 5. Player (Slices 2.1–2.2)

The Nuru window is a 10-bit, zero-copy player with a real-time 3D LUT and colour
grade. It puts VideoToolbox decoded frames straight into Metal with no CPU pixel
copies.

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

## Tested media and numbers

Measured on Apple M3 with `scripts/playback-benchmark.sh 10`:

| Clip | Grade | Output | Frames | Avg / max render | Dropped | CPU | Peak RAM |
|---|---|---|---|---|---|---|---|
| `P1011097.MP4` (Lumix open gate 3840×2560 HEVC Main 10, 25 fps) | none | x420 10-bit | 120 / 120 | 2.97 / 10.27 ms | 0 | 9.2 % | 54.5 MB |
| `S5II_4K_10bit_422.MOV` (3840×2160 H.264 High 4:2:2 10-bit, 23.976 fps) | none | x420 10-bit | 95 / 95 | 2.90 / 6.97 ms | 0 | 10.2 % | 53.9 MB |
| `P1011097.MP4` | 33³ V-Log LUT + grade | x420 10-bit | 120 / 120 | **3.61 / 12.73 ms** | **0** | 10.2 % | 57.1 MB |

The Slice 2.2 gate is **< 8 ms per frame** with the LUT and grade active; measured
3.61 ms average at 3840×2560. (Earlier 5 ms readings included one-off startup
warm-up in the average.)

## Menu and help

- **Nuru → About Nuru**: version, GPL-3.0-or-later licence and credits for
  Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).
- **Help → Nuru Quick Guide** (⌘?): short guide to this build.
- **Help → Nuru User Manual on GitHub**: opens this manual.

## Limits in this slice

- No anamorphic desqueeze in the player yet (Slice 2.3).
- One clip at a time; no timeline, audio mixer or export yet.
- The grade is per-viewer; it is not saved into `.pfilm` clips yet (timeline
  editing arrives in Phase 3).
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is
  the safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not
  crushed to 8 bits.
- The app is ad-hoc signed for local use, not notarised.
