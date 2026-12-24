# 5. Player (Slice 2.1)

The Nuru window is a 10-bit, zero-copy player. It puts VideoToolbox decoded
frames straight into Metal with no CPU pixel copies.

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

## Tested media and numbers

Measured on Apple M3 with `scripts/playback-benchmark.sh 10`:

| Clip | Source | Output | Frames | Avg / max render | Dropped | CPU | Peak RAM |
|---|---|---|---|---|---|---|---|
| `P1011097.MP4` | Lumix open gate 3840×2560 HEVC Main 10, 25 fps, 4.8 s | x420 10-bit | 120 / 120 | 5.04 / 156.09 ms | 0 | 8.4 % | 49.9 MB |
| `S5II_4K_10bit_422.MOV` | Synthetic 3840×2160 H.264 High 4:2:2 10-bit, 23.976 fps, 4.0 s | x420 10-bit | 95 / 95 | 5.10 / 204.36 ms | 0 | 8.6 % | 49.5 MB |

The max render time is the first frame only (texture cache and GPU warm-up).
Steady-state frames take about 5 ms at 4K.

## Menu and help

- **Nuru → About Nuru**: version, GPL-3.0-or-later licence and credits for
  Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).
- **Help → Nuru Quick Guide** (⌘?): short guide to this build.
- **Help → Nuru User Manual on GitHub**: opens this manual.

## Limits in this slice

- No LUT, colour grade or anamorphic desqueeze in the player yet. They arrive
  in Slices 2.2 and 2.3.
- One clip at a time; no timeline, audio mixer or export yet.
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is
  the safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not
  crushed to 8 bits.
- The app is ad-hoc signed for local use, not notarised.
