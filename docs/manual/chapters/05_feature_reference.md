# 5 · Feature Reference

This chapter is the full reference for every Nuru feature. Tier chapters
([Essential](02_essential.md), [Creator](03_creator.md),
[Cinema Pro](04_cinema_pro.md)) show what each mode includes; this chapter shows
how each tool works and its measured numbers.

## 5.1 Player and 10-bit pipeline

Nuru's viewer is a 10-bit, zero-copy player with a native timeline, real-time
3D LUT, colour grade, anamorphic desqueeze, crop, quick cut tools and hardware
export. It puts VideoToolbox decoded frames straight into Metal with no CPU
pixel copies.

1. Start Nuru from `macos-app/build/Nuru.app` (or run
   `swift run --package-path macos-app nuru`).
2. Click **Add Clip…** (`⌘O`) or drag one or more `.MOV` / `.MP4` files onto the
   window. Open a movie with Finder **Open With → Nuru** or `open -a Nuru
   clip.MP4`. `.pfilm` projects open in the same window.
3. Click **Play** or press **Space**. Drag the slider or the timeline strip to
   scrub. `←` / `→` step one frame; `Home` / `End` jump to start or end.
4. The line under the player shows resolution, pixel format, frame time, frames
   rendered and dropped frames.

Nuru asks AVFoundation for 10-bit biplanar video
(`kCVPixelFormatType_420YpCbCr10BiPlanarVideoRange`, shown as
`x420 (10-bit biplanar video range)`). That keeps 10-bit Lumix footage at 10 bits
from decoder to shader. The shader converts BT.709 Y'CbCr to RGB in full
precision.

Measured on Apple M3 with `scripts/playback-benchmark.sh 10`:

| Clip | Grade | Output | Frames | Avg / max render | Dropped | CPU | Peak RAM |
| --- | --- | --- | --- | --- | --- | --- | --- |
| `P1011097.MP4` (Lumix open gate 3840×2560 HEVC Main 10, 25 fps) | none | x420 10-bit | 120 / 120 | 2.97 / 10.27 ms | 0 | 9.2 % | 54.5 MB |
| `S5II_4K_10bit_422.MOV` (3840×2160 H.264 High 4:2:2 10-bit, 23.976 fps) | none | x420 10-bit | 95 / 95 | 2.90 / 6.97 ms | 0 | 10.2 % | 53.9 MB |
| `P1011097.MP4` | 33³ V-Log LUT + grade | x420 10-bit | 120 / 120 | **3.62 / 7.24 ms** | **0** | 8.9 % | 56.5 MB |
| `anamorphic_1.6x_squeezed_1920x1280.MOV` | desqueeze 1.60× | x420 10-bit | 48 / 48 | **2.17 / 4.53 ms** | **0** | 7.1 % | 35.8 MB |

**Preview quality:** **Preview: Full / 1/2 / 1/4** scales the viewer drawable
size only. The 4K hardware decoder and export always stay full quality; smaller
preview reduces Metal fragment work and display scanout, not decoder load:

| Preview | Drawable | Avg / max Metal render (4K + LUT + grade) | Frames / dropped | CPU / RAM |
| --- | --- | --- | --- | --- |
| Full | 3840×2560 | **4.45 / 8.96 ms** | 120 / 0 | 4.6 % / 52.6 MB |
| 1/2 | 1920×1280 | **2.00 / 6.01 ms** | 120 / 0 | 4.2 % / 51.4 MB |
| 1/4 | 960×640 | **1.77 / 6.68 ms** | 120 / 0 | 4.7 % / 52.1 MB |

While paused, the viewer draws only when the picture changes (seek, pause,
grade, crop, desqueeze) and stops after the frame settles; while playing it draws
at the source frame rate. In the Phase 11 15-minute 4K soak in Essential, idle
CPU was **0.0 %** and RSS was about **144 MB** while paused (peak **214.6 MB**
while playing). Playing 4K used **4.95–6.90 % CPU** (median **5.94 %**) with
**0 dropped frames** across 21,799 rendered frames, and 4K export ran at
**2.23× realtime**.

**Opening files and window behavior:** Nuru is a single-window editor. Info.plist
registers `public.movie` and the `baraka.nuru.pfilm` project type, and disables
macOS window restoration so old windows do not come back. Timeline clip
thumbnails are clipped to the 36 pt clip bar. The main window minimum is
1200×760 pt, so the grade, transport and timeline rows stay on one line without
clipping. The viewer redraws itself on load, on paused edits and during playback.

## 5.2 Colour grade and LUT Library

The grade controls live in the **Color** inspector:

- **Sliders:** WB Temp and WB Tint (−100…100), Exposure (−3…+3 EV), Shadows,
  Highlights, Contrast, Saturation (−100…100 each), LUT Mix (0…1).
- **A/B Split Line (B / ⌥B):** shows the raw decoded picture on the left and the graded picture with LUT on the right, separated by a centre line. Drag the white handle or scroll over the viewer to move the split; double-click the line to return to 50 %. Sliders stay editable while comparing.
- **Reset Grade:** returns all sliders to neutral; keeps the loaded LUT.
- **Save Look / Restore Look:** shown when a video clip is selected. **Save Look**
  stores the current grade, LUT, desqueeze and crop as that clip's look and adds
  the `Graded` badge on its timeline card; **Restore Look** loads it again.
  `⌥⌘C` / `⌥⌘V` copy and paste a look onto selected clips.

**Order of operations** (same as `core-rs/src/grade.rs`): LUT → white balance →
exposure in linear light (gamma 2.2) → shadows / highlights → contrast →
saturation. The Metal shader is a line-for-line port of the Rust grade, and the
CPU bridge function `grade_reference` is the test oracle: the Swift test
`testGradeMatchesCoreReference` renders four colour patches with the official 33³
V-Log LUT and every control active, then compares GPU output to CPU output.
Measured max error: **0.0031** (8-bit steps are 0.0039), tolerance 0.025.

**LUT Library:** **Load LUT…** opens any `.cube` or `.lut` file. Panasonic's
official `VLog_to_V709_forV35_ver100.cube` (33³) is the reference LUT; it is
uploaded to Metal as a `type3D` RGBA16Float texture with linear filtering
(trilinear lookup). **LUT Library** lists every `.cube` / `.lut` in
`~/Library/Application Support/Nuru/luts/<Category>/`, grouped by category,
with a top **Pinned** section (also shown at the top of the Photo Studio LUT
picker) that seeds favorite film looks (*Warm 200*, *Gold 200*, *Chrome*,
*Fold* and aliases such as `Kodak Gold 200`, `Classic Chrome`, `Kilifi Faded`,
`warm400`, `gold200`) once via `nuru.pinnedLutsSeeded` without overriding if
you explicitly unpin all looks. Click the star icon beside any LUT to pin or
unpin it. Select a look to load it; viewer and export use it at once. **No
LUT** clears it; **Reload Library** rescans the folder.

Run `./scripts/fetch-luts.sh` once to install **265 LUTs** in 14 categories:

| Category | LUTs | What it is |
| --- | --- | --- |
| LUMIX V-Log | 46 | Panasonic official V-Log → V709, 14 LUMIX Color Lab creator looks and 31 Varicam 33-point E-E LUTs |
| LUMIX Photo Styles | 8 | Color Lab Standard-base looks (Deep Forest, Golden Hour, Night Time, Teal Orange) |
| Film stocks | 34 | EditClips, 15 PhotosByZack looks (Portra 400, Kodak Gold 200, CineStill 800T, Classic Chrome, Velvia, Eterna) and 7 Ross & His JPEGs LUTs (1992, Firebird, Daisy, Earth, Hibiscus, Kitaura, Ontario) |
| Cinematic | 64 | EditClips (12), PhotosByZack (3), 5 Panasonic Creator's LUTs, 9 IWLTBAP V-Log L LUTs (6500–9730) and 35 Nick Driftwood Free Real Time LUTs (V-Log → sRGB) |
| Travel & Nature | 22 | EditClips (12), PhotosByZack (1), 4 Panasonic Creator's LUTs (Chasm Lake, Dusty Earth, Leafy Greens, Lock Box) and 5 Ross & His JPEGs LUTs (BONBOA, Neagh, Autumn, Spring, Summer) |
| Black & White | 16 | EditClips (10), 4 Varicam BandW looks (BandW HiCon, BandW MidCon, BandW LoCon, BandW LoCon Dark) and 2 Ross & His JPEGs LUTs (Ash, Winter) |
| Skin Tone | 5 | Gabrielle Blackwood GB LUTs 33-point (Dark Pecan, Dark Pecan II, Dark Syrup, Tawny, Caramel); built for Blackmagic RAW → Rec.709, not V-Log |
| Log conversions | 17 | EditClips (13), Bransford Media V-Log → Rec.709 (33-point), the V-Log Alchemy S5II Standard → V-Log adapter and the two original Nuru converters (VLOGSLOG.cube V-Log → S-Log3, VLOGLOGC.cube V-Log → ARRI LogC3) |
| ARRI & Alexa | 1 | V-Log Alchemy ARRI Classic 709 for V-Log (33-point, #LUMIXPHOTOSTYLE VLOG) |
| Bold & Stylized | 9 | EditClips (8) and PhotosByZack Rich Tones |
| Wedding & Portrait, Moody, Clean & Commercial, Vintage | 43 | EditClips free LUT library (Rec.709 in/out) |

The same release ships a **191-entry S5 II LUT, recipe, preset & grade
collection** in `docs/lut-collection.md` and `data/lut_collection_v1.json`:
15 Official/Technical, 7 Log & Colour Conversions, 9 ARRI & Alexa Looks,
37 Film Emulation, 35 Cinematic & Moody, 21 Travel/Street, 12 Black & White,
24 Skin Tone & Melanin, 11 Lightroom Presets & Grades and 20 in-camera Photo
Style recipes (including 4 Hybrid My Photo Style + LUT recipes). By type:
159 LUT, 17 Recipe, 4 Hybrid, 6 Preset and 5 Grade. Every entry carries a
creator name and verified YouTube / Instagram / website links where they exist;
`docs/luts-creators.md` groups all entries by creator (46 creators/sources,
22 with a YouTube channel). Detailed cards are grouped by category, and a
**Creator recommendations at a glance** table lists the 53 entries where the
source publishes a specific profile, exposure, opacity or camera-setting
recommendation. Kioo's Look Hub shows the same catalog with **Convert**,
**ARRI**, **Skin** and **Presets** category chips, plus creator links and any
recommendation in the usage notice, and mirrors the 21 recipe cards as
LabLooks. Copies land in `_catalog/` inside the LUT folder.

**V-Log → other logs and ARRI looks:** put a converter first, then use LUTs for
that target log. `VLOGSLOG.cube` (V-Log/V-Gamut → S-Log3/S-Gamut3.Cine) and
`VLOGLOGC.cube` (V-Log/V-Gamut → ARRI LogC3/AWG3 EI 800) are original,
math-derived 33-point converters generated by `scripts/build_log_converters.py`;
they are not tested on an S5 II body. OFFWHITECOLOR sells a paid V-Log → S-Log3
cube/DCTL, LutCalc generates other targets, and Nick Driftwood / Emotive Color
GHAlex cover V-Log → ARRI LogC in their own ways. Official ARRI LUT packages and
the ARRI Look Library are free from ARRI but not bundled (no explicit
redistribution licence): apply ARRI LogC3 LUTs after a V-Log → LogC3 converter;
ARRI LogC4 LUTs need LogC4 input and cannot be used on LogC3 images. V-Log
Alchemy's ARRI Classic 709 look takes V-Log directly and is installed in
**ARRI & Alexa**. Presets (`.xmp`, DCP/DNG, in-camera JPEG photo presets) and
grades (Resolve PowerGrade/DCTL) are post-only and never load in the LUT
Library.

Not auto-fetched: LumiLUTs (paid, $9 each), Born Graded (V-Log `.cube` generated
client-side), CINECOLOR ($0 checkout), CameraRig ($0/paid Buy Me a Coffee,
Cloudflare cart), the 65-point GB LUTS PACK 2.0 (Blue Mahoe, Cinnamon, Hazelnut —
convert to 33-point), Kobbyshots ISL (268 MB Drive ZIP), Sirmee, Slammy, Prince
Meyson, Waqas Qazi, Caleb Hoover, Dunna Did It, Jamie Fenn, Cullen Kelly, Gerald
Undone, Leeming LUT Pro and LUMIX Lab in-app LUTs. Also catalog-only: OFFWHITECOLOR
V-Log → S-Log3 (paid), official ARRI LUT packages and Look Library (free from ARRI,
not bundled), Phantom LUTs ARRI Look 5 Pack, Filmkit, Emotive Color GHAlex,
Nick Driftwood's V-Log → LogC3 transform LUTs (Facebook group), LutCalc, the
Lightroom presets/profiles (ALLRAD, PhotoEtMac, Kroma, Visual Park, Monsieur
Camera) and Resolve grades (Juan Melara, Tom Bolles, HueCraft, Filmy,
GRAINLAB35). Bransford's ZIP ships a 33-point and a 65-point cube; the script
installs only the 33-point `BMVlogVgamutto709.cube` because the S5 II accepts
2–33 points. Sources and
licences are in `docs/luts.md`, `docs/luts-creators.md` and `_licences/` in the
LUT folder. **LUMIX Lab Top 10** is shown only inside the LUMIX Lab app (Panasonic
publishes no list or file links), and the original LUMIX Color Lab photo-style
LUTs (Natural / CineLike / Standard) need a free LUMIX BASE TOKYO login. Export
those `.cube` files from the app or download them, drop them into
`~/Library/Application Support/Nuru/luts/LUMIX V-Log/` (or your own category) and
click **Reload Library**. **Load LUT…** still opens any single file.

## 5.3 Anamorphic desqueeze

The **Anam.** inspector stretches squeezed anamorphic footage live in the viewer
(no re-encode, no new file):

- **Presets:** Off (1.00×), quick factors from `nuru-core` (1.25×, 1.33×, 1.50×,
  1.60×, 1.65×, 1.80×, 2.00× for Full Frame), and named Sirui presets (Venus
  1.6×, Venus 135mm 1.8×, Saturn, IronStar 1.5×, Astra 1.33×, adapters at 2.0×
  and 2.25×).
- **Slider:** 1.00×–3.00×. 1.00× is off; anamorphic factors use the core range
  1.01×–3.00×. Values are clamped to that range.
- **D:** toggles 1.6× (Sirui Venus) on and off.

**How it works:** Nuru calls `nuru-core` (`desqueeze_geometry`) to get the kept
source rectangle and output shape. The Metal vertex shader applies the keep crop
to the texture coordinates, and the viewer's viewport aspect-fit uses
`out_w / out_h` (source aspect × factor). The pixels are the same decoded 10-bit
frames; nothing is resampled to a file, so quality is kept.

**Geometry check** (`testAnamorphicDesqueezeGridBecomesSquare`): the fixture
`anamorphic_1.6x_squeezed_1920x1280.MOV` stores grid cells **100 × 160 px**. With
desqueeze **1.60×**, the rendered 3072 × 1280 frame has cells **160 × 160 px**
(ratio **1.000**); measured on the real pipeline: 43 frames, 0 dropped.

## 5.4 Timeline, tracks and editing

The bottom **Timeline** bar shows the open project:

- **Add Clip…** (`⌘O`, or drag files onto the window) adds each clip to the end
  of the timeline. The project model lives in `nuru-core` (`.pfilm`).
- **Clips** are drawn as bars scaled to their length. Click a clip to select it
  (white outline). Click or drag on the empty strip area to move the playhead.
  The white line is the playhead.
- **Play** (Space) plays the whole timeline in real time. Nuru builds an
  `AVMutableComposition` from the clips (video + audio tracks); gaps show black.
  At the end playback pauses and the playhead moves back to the start.
- **Audio playback:** each clip's sound plays in sync with the picture. **M**
  (speaker button) mutes / unmutes the player.
- **Trim handles:** select a clip and drag the small white handle at its left or
  right edge. The head handle trims the in-point; the tail handle trims the end.
  One undo step per drag.
- **Drag move / reorder:** drag a clip bar sideways. It snaps to nearby clip
  edges (0.25 s), never overlaps another clip, and lands in the nearest free gap;
  dragging it past a neighbour reorders the two. Also in the right-click menu:
  **Move to Playhead**. One undo step per drop.
- **Copy / Paste:** **Copy** (`⌘C`) copies the selected clip; **Paste** (`⌘V`)
  places it at the playhead and pushes later clips right.
- **Rename:** double-click a clip bar, press **Rename…**, or use the right-click
  menu. An empty name is not saved. The name is stored in the project.
- **Split** (`S` / `⌘B`), **Trim In** (`Q`), **Trim Out** (`W`), **Delete**
  (`⌫`) work on the clip under the playhead and ripple later clips left.
- **Undo** (`⌘Z`) and **Redo** (`⇧⌘Z`): every split, trim, move, paste, delete and
  rename is one undo step.
- **Range selection:** hold `Shift` and drag on the timeline strip. The selected
  span turns orange and a range row appears with **Copy Range**, **Cut Range**,
  **Delete Range**, **Slow 0.5×**, **Fast 2.0×** and **Clear**. Cut and delete
  ripple later clips left (one undo step); slow stretch keeps pitch in the audio
  mixer and lengthens the timeline.
- **Thumbnails:** clip bars show cached frame thumbnails from a bounded
  background cache (24 entries, 160 px, LRU + byte budget). A 12-clip timeline
  stays inside the cache budget instead of growing RAM.
- **Speed badge:** clips at non-1× speed show e.g. `0.5×` next to the name.

Timeline benchmark with audio (`scripts/timeline-benchmark.sh`, release build,
Apple M3): 12 clips of `P1011097.MP4` (4.80 s) two passes: **119–120 frames, 0
dropped, 4.8–5.0 % CPU, 56 MB RAM, 12/12 seeks** (scrub avg 19.0 ms, p95 / max
42.3 ms); 24 clips / 24 seeks: **120/120 frames, 0 dropped, 5.2 % CPU, 58.7 MB
RAM**. The automated tests `testTimelinePlaysTwelveClipsAndScrubs` and
`testTimelinePlaysAudioAndRewindsAtEnd` cover split, trim in/out, ripple delete,
rename, undo, audio and end rewind.

### Stacked tracks and clip tools

- **Tracks:** video rows **V2…V6** stack above **V1**, audio rows **A1…A8** plus
  **Narration** sit below. Use **+ Video** / **+ Audio** to show more rows. Drag
  a clip up or down to another row; amber snap guides appear while dragging.
- **Track headers:** video tracks have **Eye** and **Lock**. Audio tracks have
  **M** (mute), **S** (solo), **Lock**, and a **dB gain** pill (−24…+12 dB).
  All track states persist in `.pfilm`.
- **Clip cards:** filmstrip thumbnails, `Graded` badge, transition hatches, fade
  handles; audio clips show dense waveforms with fade dots and dB. **Blade**
  splits a clip where you click; `Esc` returns to Select.
- **Timeline scrubbing:** drag the ruler, the red playhead cap or an empty lane
  to pause and seek to the nearest frame. The zoomed timeline follows playback.
- **File drops:** drop video on a picture lane or audio on a sound lane to place
  it at the nearest frame under the pointer. The clip must fit in an unlocked
  lane. A drop that does not fit leaves the timeline as it was.
- **Hover skimming and audio scrubbing:** rest the pointer on the timeline ruler
  to show an amber skim line and a small JPEG preview (paged `ScrubCache`). Press
  **⇧S** to turn audible scrubbing on or off (use headphones). Background
  thumbnails, waveforms and scrub pages wait while playback runs.
- **Live track toggles:** Eye, **M**, **S** and gain update the running player in
  place; they do not rebuild the timeline or stop playback.
- **Clip groups:** select two or more clips and click **Group**. Clips get a
  colored 2 pt border and a chip such as `Group 1 [▶1 · 🖼1 · ↻1]`. Click the chip
  to select the group. **Ungroup** removes it. Both are undoable and saved in
  `.pfilm`.
- **Sticky Edges:** dragging a clip snaps to clip edges, the playhead and 0 s
  within 0.25 s. Once snapped, the clip stays until you drag more than 0.45 s
  past the edge. Turn **Snap** off for free placement.
- **Hover Gap Removal:** a red **trash** button appears in an empty gap between
  clips. Click it to close gaps on that track (**Close Gaps** does the same for
  the selected clip's track).
- **Freeze Frame:** **Tools → Freeze Frame at Playhead** (or right-click →
  **Freeze Frame**) saves a PNG still of that exact frame and places it on **V2**
  for 2 seconds at the playhead.
- **Reverse Clip:** **Tools → Reverse Selected Clip** (or right-click →
  **Reverse Clip**) reverses only the clip's own trimmed source range in place
  with local `ffmpeg` (`reverse` / `areverse`), stores a new file in
  `Application Support/Nuru/Reversed`, and points the clip at it. The clip keeps
  its spot, source in-point, trim, speed and grade; frames outside the range
  stay in their original order. `ffmpeg` must be installed (`brew install ffmpeg`).
- **Speed Ramps:** right-click → **Speed → Ramp 0.5× → 1× → 2×** (or
  **2× → 1× → 0.5×**), or **Tools → Speed Ramp**. Nuru splits the clip into three
  equal parts and applies the speeds in order. A clip must be at least 0.6 s
  long. Undo steps back through the ramp parts.
- **Stacked playback and export:** when more than one video track is active (or
  a clip has fades), Nuru builds an `AVMutableVideoComposition` with top-down
  layers and opaque occlusion culling; single-track projects keep the fast path.
  Layers are aspect-fitted to the V1 canvas, and the same composition drives
  **Export**.

## 5.5 Crop, aspect info and guides

**Crop** gives a centred crop of the picture: Off, 16:9, 9:16, 1:1, 4:5, 4:3,
2.39:1 and 2.76:1. The viewer shows the cropped picture at the chosen shape;
desqueeze is applied first, then the crop. Export writes the cropped size. The
Crop panel names the use and shows the current output shape and size for the
first clip (source × desqueeze → crop):

| Crop | Use | Example readout (3840×2560 open gate) |
| --- | --- | --- |
| 16:9 | YouTube · TV | `16:9 · YouTube · TV · 3840×2160` |
| 9:16 | Reels · Shorts · TikTok | `9:16 · Reels · Shorts · TikTok · 1440×2560` |
| 1:1 | Square post | `1:1 · Square post · 2560×2560` |
| 4:5 | Portrait post | `4:5 · Portrait post · 2048×2560` |
| 4:3 | Classic | `4:3 · Classic · 3412×2560` (even-rounded) |
| 2.39:1 | Cinema scope | `2.39:1 · Cinema scope · 3840×1606` |
| 2.76:1 | Ultra Panavision | `2.76:1 · Ultra Panavision · 3840×1390` |

Sizes are even-rounded for video encoders. The export sheet repeats the crop use.
**Guides (G)** cycle Off → **Thirds** → **Social safe** → **16:9 + 9:16**. Guides
are drawn on the fitted picture area, so they follow crop, desqueeze and window
size. Thirds shows the 3×3 grid; Social safe shows a dashed 90 % safe area with
centre lines. **16:9 + 9:16** (dual guide) shows the amber 16:9 master frame and
a cyan 9:16 frame at the same time. Drag anywhere in the viewer to slide the
9:16 frame left or right and reframe the vertical crop. Every guide mode has an
adjustable **Guide strength** slider (10–100 %) in the Framing popover and the
Crop inspector; higher strength draws stronger lines and dims more of the
picture outside the 16:9 frame.

## 5.6 Audio: mixer, speed, Clap Sync and polish

- **Mixer:** camera audio, **Audio 1–8** and **Narration** play through
  `AVAudioEngine`. Each clip is a voice: `AVAudioPlayerNode` →
  `AVAudioUnitTimePitch` (rate 0.1×–8.0×, pitch 0 = preserved) → main mixer. When
  a timeline has audio clips, the AVPlayer track is muted and the mixer owns all
  sound; the composition track remains the fallback.
- **Adding audio:** the **Add Audio** menu adds a backup recording to Audio 1–8
  or a voice-over to Narration at the playhead. Right-click a lane for volume
  (50 / 100 / 150 %), speed and **Remove Audio Clip**. Clip volume 0 silences
  one clip.
- **Narration meter:** a tap on narration voices feeds the waveform meter next
  to **Mute** (RMS mapped to 0–1).
- **Speed:** right-click a video clip → **Speed** (50 %, 100 %, 200 %, 400 %),
  or Shift-drag a range and use **Slow 0.5×** / **Fast 2.0×**. Timeline length
  scales; audio speed is handled by the mixer with pitch lock. Offline check:
  440 Hz tone at 50 % renders 441 Hz in 2.03 s; at 200 % renders 441 Hz in
  0.51 s.
- **Clap Sync:** right-click a video clip → **Clap Sync with Audio…**, choose the
  backup/Kioo file. Nuru decodes both to 8 kHz mono via `AVAssetReader`
  (`AudioDecoder`), calls `nuru-core` `audiosync::find_offset` through
  `clapSync8k`, and places the backup on Audio 1 at the aligned time. Status line
  reports the offset in ms and confidence. The synthetic fixture
  `Kioo_backup_clap_offset_350ms.wav` detects **+350.38 ms** (within ±5 ms of
  350 ms, confidence 1.00); a real Kioo backup shifted by 2 s detects
  **+2000.0 ms**.
- **3-band clip EQ + Voice Isolation:** select an audio clip (or a video clip
  with camera audio) in the **Audio** sidebar. **Low**, **Mid**, **High** cover
  −12…+12 dB. **Voice Isolation** adds a 90 Hz high-pass and a +4 dB presence
  lift at 2.8 kHz. EQ applies to live playback and export and saves in `.pfilm`
  as one undo step per change.
- **Auto-Duck Music Under Narration:** turn it on in the Audio sidebar, **Tools**
  menu, or with `duck.set`. Audio 1–8 tracks drop by 8 dB while a narration clip
  speaks; overlapping music ducks and camera audio stays unchanged. Applies to
  live playback and export.
- **−14 LUFS export:** turn on **Normalize to −14 LUFS** in the **Export**
  inspector, the **Tools** menu or the Advanced Export sheet. Export measures the
  stereo mix with K-weighted loudness (ITU-R BS.1770-style gates), scales it to
  −14 LUFS, then applies the master limiter.
- **Live Track VU meters:** the bottom edge of every audio track header shows a
  live green/amber/red level bar while audio plays.
- **Voiceover recorder:** in the **Audio** sidebar, click **Record VO (3-2-1)**.
  After a 3-2-1 countdown, Nuru records a 48 kHz mono 16-bit WAV with a live
  Peak/RMS level bar and a red **CLIP** warning when the input is too hot. Click
  **Stop VO** to finish; the take is added to **Narration** at the playhead and
  saved under `Application Support/Nuru/Narration`. The monitor stays muted
  unless headphones are detected (headphone guard).
- **Studio Audio & Offline Podcast/Voiceover Studio (Slice 12.4):**
  - **Stage 1 Offline Speech Cleanup:** checks optional local DeepFilterNet
    binaries under `~/Library/Application Support/Nuru/engines/deepfilternet/`
    (or `PATH`) first and otherwise runs pure-Rust `rustfft` STFT MMSE/Wiener
    noise reduction plus late-tail spectral de-reverb (`clean_speech_wav`),
    caching 48 kHz WAVs under `~/Library/Application Support/Nuru/VoiceCleanup/`
    keyed by source path, size, and mtime (never mutating original media).
  - **Stage 2 Live & Export DSP Rack:** 80 Hz HPF, 110–180 Hz warmth/proximity
    boost, optional subtle pitch polish (via separated `AVAudioUnitTimePitch`),
    3–4 kHz presence lift, 6–8 kHz de-esser, Apple `DynamicsProcessor`
    compressor, `-14 / -16 LUFS` loudness targeting, and live `AUSoundIsolation`
    toggle with PDC latency reporting.
  - **Envelopes, Reverb, 3D Spatial & Vocal Separation:** per-buffer ramped
    volume and pan envelopes (zero zipper noise), `AVAudioUnitReverb` presets
    (`Studio`, `Room`, `Hall`, `Cathedral`, `Plate`), stereo→mono downmix into
    `AVAudioEnvironmentNode` for 3D Spatial Audio, and a hybrid CoreML vocal
    separator slot (`engines/vocals/*.mlpackage`) with mid-side fallback. Live
    playback and `VideoExporter` share the identical DSP chain.
  - **1-Tap Presets & Kioo Auto-Apply:** *Clean Voiceover*, *Deep Podcast*,
    *Warm Documentary*, *Radio Punch*, *Indoor Echo Fix*, *Telephone*,
    *Megaphone*, and *Cinematic Reverb* round-trip cleanly with Kioo
    `kioo_session_v1.json` `voice_studio_preset`. Essential mode keeps its
    minimal fast path untouched.

## 5.7 Titles, PiP overlays, aspect presets and GPU effects

- **Aspect presets:** the Effect row has one-click framing buttons: **16:9**,
  **9:16 Short**, **4:5**, **1:1**, **Scope 2.39**. They set the same crop used by
  the Crop menu and guides.
- **GPU effects (Metal fragment shader):** toggles **B&W** and **Chroma key**;
  sliders **Grain**, **Vignette** and **Blur**. Chroma key replaces green-screen
  pixels with black; vignette darkens corners; grain animates with timeline
  time; blur is a 5-tap shader sample of the decoded plane (works on YUV and
  BGRA). Verified on a synthetic frame: B&W equal channels, keyed green under
  30, vignette corner darker by 40+, grain changes pixels, blur softens a sharp
  edge. Active GPU effects are hidden, not erased, when you switch to Essential;
  they return in Creator or Cinema Pro.
- **Video stabilization (preview + export):** choose **Off**, **Light**,
  **Standard** or **Strong** in the **Effects** inspector (Creator/Cinema Pro)
  or the timeline **Stab** menu. Light, Standard and Strong crop about 4 %, 7.5 %
  and 12 % from each side and smooth camera shake from a 64×36 luma motion
  estimate. The crop transform is also baked into exported video. Slow pans
  stay visible; the path resets on seek or cut. The selected strength is saved
  with the viewer session, so autosave and recovery restore it when you reopen
  Nuru; an exported `.pfilm` file alone does not carry viewer settings. The
  strength is hidden in Essential and returns in Creator or Cinema Pro. Checked
  in the built app on a 1080p 10-bit 4:2:2 clip: the picker shows
  `Crop 4% / 8% / 12% each side`, the timeline **Stab** menu checks the active
  strength and switches it, the preview scales the picture by 1.087× / 1.176× /
  1.316×, a Strong H.264 export bakes the 1.316× crop, and Strong survives quit
  and relaunch.
- **2-Pass Vision Stabilization (12.5, Creator / Cinema Pro):** click **Analyze
  2-Pass** in the **Effects** inspector to estimate frame-to-frame translation at
  `~640×360` using Vision `VNTranslationalImageRegistrationRequest` (with luma
  gradient fallback), smooth the trajectory with a zero-phase Gaussian filter
  (**Smooth** `10%–100%`, re-smoothed instantly without re-decoding), and lock
  an exact auto-zoom border clamp (`Zoom` + `crop %/side`) so stabilized frames
  never expose black edges. Results are cached under
  `~/Library/Application Support/Nuru/StabilizationCache/<fnv64>_<size>_<mtime>_v1.json`
  indexed by **source media time** (never writing sidecars into media folders),
  so splitting or slipping a clip reuses the cached path in both playback and
  export.
- **Hybrid Super Resolution (12.5, Creator / Cinema Pro):** pick **Fast Spatial
  2× (MetalFX)** (`MTLFXSpatialScaler` on Apple Silicon with GPU bicubic
  fallback) or **CoreML 2× (Local .mlpackage)** (imports local `.mlpackage` /
  `.mlmodelc` models into `~/Library/Application Support/Nuru/engines/upscale/`,
  never downloading external URLs, and falls back cleanly to Fast Spatial 2× if
  no model is installed). Disabled automatically in Essential mode.
- **Vision Magic Mask & Magic Remover (12.6, Creator / Cinema Pro):** pick
  **Magic Mask** (subject cutout) or **Magic Remover** (multi-ring radial
  neighborhood inpaint fill) in the **Effects** inspector. Set an ROI box
  (`Center`, `Full`, or `X/Y/W/H`) and click **Analyze Mask** to run macOS 14+
  Vision `VNTrackObjectRequest` → `VNGenerateForegroundInstanceMaskRequest`
  with 3-frame temporal alpha smoothing. Masks cache as full-range luma `.mp4`
  files under `~/Library/Application Support/Nuru/MagicMaskCache/<fnv64>_<size>_<mtime>_v1.mp4`
  indexed by **source media time** (never writing sidecars into media folders,
  so splits and slips reuse the mask cache) and bind plane 0 directly as
  `.r8Unorm` via `CVMetalTextureCache`. Supports **Feather**, **Invert Mask**,
  and an optional local `.mlpackage` / `.mlmodelc` import slot under
  `~/Library/Application Support/Nuru/engines/magicmask/` (never downloading
  external URLs). Disabled automatically in Essential mode.
- **Titles (CoreText):** **Add Title…** opens a sheet with templates mapped from
  `nuru-core` `titles.rs`, text, size (0.02–0.30 of picture height), bold, box
  behind text and opaque title card. Titles go on **Overlay 1 or 2** at the
  playhead for 2.5 s. Text family, ARGB color/background, alignment and
  animation (fade/rise/drift/drop envelope) follow `TitleInfo` from the core. A
  320×180 alignment check shows top-aligned text in rows 20–37 and bottom-aligned
  text in rows 144–161, so texture orientation is upright.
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

## 5.8 Autosave, recovery and `.pfilm` files

Nuru keeps two copies while you edit, so closing, a crash or a power cut does not
lose work:

1. **Core session** (`nuru-core` `autosave`): a locked JSON copy in
   `~/Library/Application Support/Nuru/recovery/`. A live run holds an OS file
   lock, so only a dead run's copy can be recovered. The lock disappears with the
   process on a crash or force-quit.
2. `session.pfilm` + `viewer.json`: fallback project copy (clips, cuts, names,
   order) and viewer settings (grade, LUT, desqueeze, crop, stabilization
   strength, playhead, preview quality, mute).

Both are written 0.7 s after an edit or viewer change, when playback pauses, when
the window closes and when Nuru quits. On launch Nuru asks the core to recover
the newest dead-session copy into `session.pfilm` (byte-for-byte the last edited
state), then loads it; it shows **Restored last session**. A normal quit removes
the core copy.

**File menu (`Nuru` window):** **New Project** (`⌘N`, clears timeline and
recovery), **Open Project…** (`⇧⌘O`, `.pfilm`), **Save** (`⌘S`), **Save As…**
(`⇧⌘S`). `Save` asks for a path the first time. The timeline header shows the
project name.

Verified by `EditStressTests`: 25 rapid edits and undo/redo during playback,
0 crashes, 0 dropped frames, 12-clip scrub average about 10 ms (target under
16 ms), and a simulated force-quit whose recovered `.pfilm` is byte-for-byte
identical to the saved project.

## 5.9 Export

**Export…** (`⌘E`, toolbar and Timeline bar) opens the sheet and saves the whole
timeline to a new file. Export runs through the **same shared Metal shader graph
as the viewer**: grade, 33³ LUT, anamorphic desqueeze, crop, GPU effects (B&W,
grain, vignette, blur, chroma key), CoreText titles, PiP overlays and captions
are baked into the output. Each frame goes `AVAssetReader` (10-bit) → Metal →
`AVAssetWriter` / VideoToolbox hardware encoder.

Per-clip looks saved with **Save Look** or **Tools → Save Current Look to
Selected Clip** are applied during export: each clip's distinct `.cube` LUT is
loaded once and replaces the global LUT for that clip's frames (missing or
invalid LUT files are logged and skipped). Clips with a different size or aspect
ratio are fitted inside the project canvas with black bars; they are never
stretched.

**Planner (`nuru-core` `export.rs`):** the sheet asks the Rust planner
(`plan_native_export`) for size, container, bitrate and estimated file size. Size
presets are **480p, 720p, 1080p, 1440p, 4K and 6K**, fitted to the picture shape
(2.39:1 at 4K is 3840×1600; 1.6× desqueeze of 3840×2560 at 4K is 3840×1600).
Tick **1080p / 720p / 480p** under Multi-size batch to write extra files named
`film-<size>.<ext>` next to the main export.

**Dual-aspect export (16:9 + 9:16 at once):** the **Aspect** menu in the export
sheet has **Same as picture**, **16:9 landscape**, **9:16 vertical** and **16:9 +
9:16 (both)**. The last choice writes two files in one export run:
`film-16x9.<ext>` and `film-9x16.<ext>`. Each version is centre-cropped from the
same graded timeline; the 9:16 crop uses the horizontal reframe position from
the **16:9 + 9:16** viewer guide (or 50 % if you never dragged it). If you also
tick a Multi-size batch, each aspect version gets its own preset sizes
(`film-16x9-1080p.mp4`, `film-9x16-1080p.mp4`, ...). Quick Export also respects
the chosen Aspect mode; **Export ▾ → Export 16:9 + 9:16 (both)…** opens the
sheet with both aspects already selected. Export shows the target size for each
aspect before it starts.

**Presets:** the Preset menu updates Format, the planner line and the size
estimate. Choosing another Format by hand updates Preset too, showing
`Custom — <format>` for ffmpeg-only formats; multi-size batch buttons appear only
for native formats.

**Atomic writes & zero forced watermarks:** every export is written to the core
`export::part_path` location (`.<name>.<ext>.part`) and renamed to the real name
only after the writer or ffmpeg succeeds. A failed or cancelled export never
leaves a broken file under the final name. Neither video exports nor Photo Studio
batch/carousel exports ever stamp a forced or default `"KIOO"` / `"Nuru"`
watermark — only explicit timeline overlays or user-opted-in border frames are
rendered.

| Format | Engine | Video | Audio |
| --- | --- | --- | --- |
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
| --- | --- | --- | --- | --- | --- |
| P1011097, 33³ V-Log LUT + grade + 1.6× desqueeze + title + logo PiP, **4K planner** | 3840×1600 HEVC MOV, 8.0 MB | 120 / 4.80 s | 1.93 s | **2.49× realtime** | hevc, yuv420p10le, bt709 |
| P1011097, LUT + grade + 1.6× desqueeze, full 6144×2560 | 20.2 MB | 120 | 4.41 s | 1.09× realtime (hardware ceiling at 15.7 MP) | hevc, yuv420p10le |
| Anamorphic fixture 1920×1280, 1.6× desqueeze, ProRes 422 | 3072×1280 MOV, 41.2 MB | 48 / 2.00 s | 0.45 s | **4.42× realtime** | prores, yuv422p10le |
| Anamorphic fixture, 1.6× desqueeze, H.264 MP4 | 3072×1280 MP4, 3.3 MB | 48 | 0.68 s | **2.96× realtime** | h264, yuv420p |
| Anamorphic fixture, MKV fallback | 3072×1280 MKV | 48 | 0.77 s | 2.59× realtime | h264 in matroska |
| Anamorphic fixture, GIF fallback | 480×200 GIF | 25 | 0.55 s | 3.67× realtime | gif |
| P1011097, ProRes 422 + PCM at 1080p | 1620×1080 MOV | 120 | 0.62 s | **7.73× realtime** | prores yuv422p10le + pcm_f32le stereo 48 kHz |
| P1011097, FLAC / Opus fallback | 48 kHz stereo | 120 | 0.53 / 0.54 s | 9.12× / 8.87× realtime | flac / opus stereo 48 kHz |

**Gamma check:** the anamorphic fixture's mean luma is 134.03; the bypass H.264
export at 1.6× desqueeze decodes to 131.67 (Δ −2.36 levels from scaling and YUV
rounding), so there is no gamma shift. HEVC output is tagged BT.709
primaries/transfer/matrix. Export tests cover planner sizes, atomic `.part`
cleanup, ProRes + LPCM audio, ffmpeg MKV/GIF/FLAC fallback, B&W FX and a CoreText
title overlay composited into the file.

**App icon and branding:** `scripts/make-app-icon.sh` builds
`macos-app/Resources/Nuru.icns` (16–1024 px) from `docs/media/logo.png`;
`Info.plist` declares `CFBundleIconFile = Nuru`. Upstream
`data/io.github.the_cate_tech.PhosphorFilm.*`, the Phosphor hicolor icons and
`build-aux/` Linux packaging are removed; the Makefile builds and tests the macOS
app.

## 5.10 Local AI: captions, assistant and command bus

Open **Tools → Local AI: Captions, Assistant, Command Bus…** in the effect row.
Everything runs on this Mac; Nuru downloads nothing and sends nothing off the
machine.

- **Captions:** choose a speech engine (whisper.cpp `ggml-*.bin` model or
  faster-whisper model) and a language, then press **Write Captions**. Nuru mixes
  the timeline audio, converts it to 16 kHz mono WAV, runs the local model and
  groups words into captions (max 74 characters / 6 seconds). Captions are saved
  inside the `.pfilm`, shown live with a boxed bottom style and burned into
  exports. Use **Import SRT…**, **Export SRT…** and **Clear Captions** to work
  with subtitles; a caption batch is one undo step.
- **Assistant:** choose a `.gguf` chat model; Nuru starts `llama-server` on a
  random loopback port with a random key and shows **Eject** to free memory. Ask
  in plain words. The model sees the clip list, durations and captions, not the
  picture or sound. It may only propose `split`, `delete`, `speed`, `volume`,
  `rename` and `set_duration` edits for existing clips. Review the proposals and
  press **Apply** — one **Undo** reverts the whole batch.
- **Command bus:** off by default. Switch on **Let local tools control Nuru** to
  listen on `~/Library/Application Support/Nuru/nuru.sock` (permissions `0600`,
  local only, no TCP port). Try
  `/Applications/Nuru.app/Contents/MacOS/nuru --cmd '{"cmd":"status"}'`.
  Supported commands are listed in `docs/COMMANDS.md` (including `ui.state`,
  `theme.set`, `workspace.set`, `mode.set`, `keymap.set`, Clean Feed, voiceover,
  organizer and `photo.*`).
- **Limits:** Nuru does not bundle speech or chat models. Install whisper.cpp
  and a `ggml-*.bin` model, or llama.cpp (`llama-server`) yourself. Captions
  keep whisper.cpp segment timestamps, and the sheet lists captions rather than
  editing them word by word (edit an SRT file and import it). The assistant has
  no frame vision in this build.

## 5.11 Kioo → Nuru shoot-to-edit workflow

The **Kioo** Android field monitor (`wakilibaraka/kioo-lumix-monitor`) writes
data files that Nuru reads. Kioo and Nuru share data files only: no Kioo code is
copied into Nuru, so Kioo stays free of GPL code.

| Artifact | Location on the phone |
| --- | --- |
| Take log | `Downloads/Kioo/KIOO_takes_<stamp>.json` (and `.csv`) |
| Resolve markers | `Downloads/Kioo/KIOO_resolve_markers_<stamp>.csv` |
| Proxy clip | `Movies/Kioo/KIOO_<slate>_<stamp>[_lens].mp4` |
| Backup audio | `Music/Kioo/Audio/` (WAV 48 kHz or AAC) |
| Grabbed still | `DCIM/Kioo/KIOO_<stamp>[_lens].png` |
| Camera originals | `DCIM/Kioo/Camera/`, `Movies/Kioo/Camera/` |

The session file `kioo_session_v1.json` carries `lens.desqueeze`, `lut_name`,
`framing`, `proxy_file` ↔ `camera_file`, rating (`CIRCLE` / `KEEP` / `NG`),
shoot context (`Gimbal`, `Tripod`, `Handheld`), markers, photo culls and look
recipes. Nuru also reads legacy `KIOO_takes_*.json`.

**The workflow:**

1. **On set — Kioo.** Shoot with the S5II and monitor with Kioo. Mark good takes
   `CIRCLE` and rejects `NG`. Grab a clean-feed still and record backup audio.
2. **Ingest — Nuru.** Drop a Kioo session folder or JSON (`kioo_session_v1.json`
   or `KIOO_takes_*.json`) onto the window, or open **Tools → Kioo Session & LAN
   Handoff…**. Nuru shows `CIRCLE`/`KEEP`/`NG` badges, lens squeeze factors, LUT
   names, audio offsets, photo cull counts, look recipe counts, `gallery_items`
   counts, timezone (`captured_tz_offset`), and GPS `location` labels. When
   `gallery_items` are present (Slice 13.2), Nuru bulk-ingests photos, video
   proxies, capture timestamps with timezone offset, optional GPS coordinates,
   ratings, color tags, custom labels, `look_recipe`, `voice_note_file`, and
   `voice_studio_preset` directly into **Media Pool** and **Photo Studio** (or
   click **Ingest Gallery** in the Kioo sheet).
3. **Assembly — Build Rough Cut / Build Director Cut.** Click **Build Rough Cut**
   to place `CIRCLE` takes (optionally including `KEEP` and B-Cam clips on
   Overlay 1) in chronological order as one undoable edit with LUT opacity,
   delivery canvas and anamorphic desqueeze pre-applied. `NG` takes stay
   excluded. When `scene_plan_v1` is present in `kioo_session_v1.json` (Slice
   13.1), **Build Director Cut** groups and sorts takes by planned scene order
   (`CIRCLE`, or best `KEEP` fallback per scene), honors `Scene N - T1/T2/T3`
   `take_label`s, carries `voice_studio_preset`, and places cyan `[VO_LATER]`
   placeholder bookmarks on the timeline wherever `voiceover_cue` is flagged.
   Use **Prev VO** / **Next VO** in the **Audio** sidebar to jump between VO
   markers, record onto **Narration**, and click **Enhance Voice (12.4)**.
   Export the assembled timeline via **Export FCPXML (1.10)…** (valid FCPXML
   1.10 with rational `"<dur>/<fps>s"` times and scene + `[VO_LATER]`
   `<marker>`s) or **CapCut Folder + .srt…** (`01_<Slug>_T02_CIRCLE.<ext>` via
   zero-copy APFS `clonefile` + sequential `<Project>_cues.srt`).
4. **Edit and grade.** Live V-Log → V-709 Metal LUT, anamorphic desqueeze,
   reference wipe against the Kioo still, clap sync with the backup WAV, trims,
   splits and speed ramps.
5. **Relink — Relink Proxies → S5II Originals.** Click **Relink Proxies → S5II
   Originals…** and choose the originals folder. Nuru matches by `camera_file` /
   `relative_path` basename then stripped `KIOO_`/`_PXY` stem across both
   timeline clips and ingested Media Pool / Photo Studio gallery proxies,
   rejects ambiguous duplicates and too-short video originals, and preserves
   timeline timing, look, desqueeze, ratings, color tags, custom labels,
   `look_recipe`, `voice_note_file`, TZ, and GPS metadata (zero timeline drift).
6. **Export.** Hardware VideoToolbox export (H.264 / HEVC / ProRes) with the same
   Metal grade and desqueeze. "Keep recorded pixels" stores squeezed pixels with
   a pixel-aspect flag, no resampling.
7. **Wireless drop.** Open **Tools → Kioo Session & LAN Handoff… → LAN Handoff**
   and toggle **Enable LAN Receiver (`_nuru._tcp`)** (OFF by default). Pair Kioo
   with the displayed local IP/port (`49200`) and 6-digit `X-Nuru-Token` to
   accept LAN/loopback-only `POST /kioo/session`, `GET /kioo/luts`,
   `GET /kioo/luts?name=<file>.cube`, and `GET /kioo/reference` (clean graded PNG
   of the current frame). Bus commands `kioo.lan.start`, `kioo.lan.status` and
   `kioo.lan.stop` control it.

**Rich recipes and take cues (Slices N2 and N3):** `gallery_items[].look_recipe`
can carry Kioo's `MediaEditMeta` JSON (`look_id`, `look_strength`,
`adjust_params`, `film_effects`, trims). Nuru parses it, maps tone, white
balance, HSL controls, look strength, trims, double exposure and all Kioo film
effects (grain, fade, halation, glow, relight, blur kind/amount, radial mask
scope and double-exposure blend mode) into **Photo Studio** preview and export
without dropping Kioo-only fields. A Photo Studio edit writes the same fields
back to `kiooMediaEditJSON`, so Kioo can read the recipe again (round trip).
Nuru also shows a short recipe summary plus take cue/note counts in the Kioo
sheet and Received Sessions list. `NuruTakeRecord` ratings, notes,
take markers, slate claps and mid-take setting changes become markers in
**FCPXML 1.10** and cue lines in the CapCut `.srt`.

**Photo sync:** the same session file carries `photo_culls` (file + rating) and
`look_recipes`; see [Photo Studio](05_feature_reference.md#photo-studio). **Kioo
Export** merges them without losing existing `takes` or `luts`.

**Manual lens and desqueeze notes:**

- Kioo stores a per-lens desqueeze factor (`1.0` – `2.5×`); Nuru accepts
  `1.01` – `3.00×`.
- Kioo's `1.0`, `1.33`, `1.5`, `1.6`, `1.8`, `2.0` quick factors match Nuru's Full
  Frame preset list (except 1.25 from Kioo's lens registry).
- Nuru defaults a Kioo lens to Full Frame coverage with 0 % corner trim; change
  it per clip or in My Lenses.

## 5.12 Themes, modular shell and workspaces

Nuru pairs visually with Kioo via the shared `docs/design/design-tokens.json`
contract:

- **Themes:** **Darkroom Film** (default — Film Black `#11100F`, Matte Black
  stage `#080707`, Edge-Print Amber `#E6A740`, Grease-Pencil Red `#FF5A4C`) and
  **Warm Paper Light** (Warm Paper `#F2F2EE`, Developer Ink `#131312`). Six
  Studio v2 surfaces are also available in **View → Theme**: **Anodized
  Graphite**, **Warm Carbon**, **Brushed Slate** (dark) and **Warm Paper /
  Linen**, **Daylight Alabaster**, **Studio Stone** (light). Studio surfaces
  use a matte near-black media stage (`#0A0B0D` on Graphite and all light
  surfaces), and the Viewer stage stays dark in every theme so exposure and
  colour judgement are never skewed. `backdrop_blur_over_video` is locked to
  `false`; no blur is drawn over video. The unified top toolbar has one
  **theme picker** listing all 6 surfaces, **Rounded / Boxy** corners and the
  legacy Film / Paper themes; **View → Theme** and **View → Corner Style** also
  work.
- **Corner style:** **Rounded** is the unified default; **Boxy** (BMPCC) is
  available from the same theme picker or **View → Corner Style**.
- **Pencil Points Rule:** Grease-Pencil Red is reserved for errors, alerts, REC
  and the active pointer.
- **Typography:** Archivo (with tabular numerals) when installed; JetBrains Mono
  for code and timecode; Permanent Marker (or Marker Felt) for callouts; system
  font fallback otherwise.
- **Unified shell (Slice D1):** one window chrome serves **Video** and
  **Photo**. The native titlebar is hidden and merged into one 38 px top
  toolbar: project title menu left, **Video | Photo** switch centre, theme
  picker + shortcut chip + single primary **Export** button right. There is no
  Essential / Creator / Cinema Pro switcher; every pro tool (filmstrips,
  scopes, anamorphic desqueeze, audio polish, markers, stabilization, titles,
  PiP, effects, Clean Feed, Kioo, Local AI) is available on demand. Legacy
  projects and preferences that saved a mode value decode cleanly into the
  unified shell. In Photo mode the same Export button exports picks or the
  selected photo as JPEG.
- **Modular shell:** dual vertical icon rails frame collapsible, resizable
  **Sidebar 1** (Media Pool, Audio, Templates) and **Sidebar 2** (LUTs, Anam.,
  Color, Effects, Crop, Export). Sidebar widths and collapsed states persist
  across launches. A floating Framing/Open-Gate pill sits in the top-right
  corner of the Viewer; its menu holds the **16:9 / 9:16 / 3:2 OG** aspect
  switches plus framing and guides. The compact `|< -5s ▶ +5s >|` transport bar
  and a slim **22 px status strip** frame the timeline; click the strip to open
  full render and drop-frame details and **Diagnostics…**.
- **Timeline (Slice D1):** compact icon-first toolbar with hover tooltips and
  shortcuts (Select, Blade, Add Clip, Split, Delete, Close Gaps, Marker, Pin,
  Undo/Redo, Tools, Stabilization, Clean Feed, Filmstrip, Snap, Zoom, height).
  Empty tracks collapse until needed; use the footer track buttons or the
  expand-empty-tracks toggle to reveal them. Video clips always show picture
  content (multi-frame filmstrip when **Filmstrip** is on, otherwise one cached
  thumbnail, or a soft placeholder).
- **Themes:** every control uses Studio v2 surface and accent tokens for all
  6 themes (Graphite, Carbon, Slate, Paper, Alabaster, Stone) instead of stock
  macOS blue or fixed black pills.
- **Tactile scrubbers (Slice D2):** Video Color (WB Temp, Tint, EV, Shadows,
  Highlights, Contrast, Saturation, LUT Mix, FX, desqueeze, guides), Audio
  (clip Volume and Low/Mid/High EQ), and Photo Studio adjustments (grade,
  film effects, straighten, double-exposure opacity, wipe and grid density)
  use the machined `NuruScrubber`: fine recessed tick track, centre `0.0`
  detent, accent fill from zero, tabular monospace readout, **double-click to
  reset**, **Option-drag** for fine precision, and **scroll wheel** adjustment
  (Shift coarse, Option fine). Scroll over the timeline to scrub, Shift/⌘/Control-scroll to zoom, pinch to zoom, and double-click the ruler to fit. Scroll over the viewer to zoom the timeline or move an A/B split; the photo preview supports wheel zoom, pinch zoom, drag pan and double-click reset.
- **Collapsible drawers (Slice D2):** left and right drawers animate open and
  closed from the rail buttons, the drawer collapse buttons, or
  **View → Toggle Left Drawer (`⌥⌘[`)** / **Toggle Right Drawer (`⌥⌘]`)**.
  Drawer widths auto-size per aspect so 9:16 and 16:9 stages keep maximum
  preview area. Photo mode has the same collapsible inspector (**Hide
  Inspector** in the action bar or `⌥⌘]`), the same unified toolbar, machined
  scrubbers, 6-theme surfaces and Rounded/Boxy corner tokens as Video mode.
- **Shortcuts:** see [Shortcuts & Cheat Sheets](07_shortcuts_cheat_sheets.md).
- **Shortcut presets:** DaVinci Resolve (default), Final Cut Pro, Premiere Pro,
  CapCut and Custom; see [Shortcuts & Cheat Sheets](07_shortcuts_cheat_sheets.md).
- **Languages & RTL (Slice 13.3):** Nuru ships an Apple String Catalog
  (`Localizable.xcstrings` in `Nuru_NuruPlayer.bundle`) covering all **26 Lumix
  S5II UI languages**: `en`, `sw`, `de`, `fr`, `es`, `it`, `pt`, `nl`, `sv`,
  `da`, `fi`, `no`, `pl`, `cs`, `hu`, `ro`, `tr`, `el`, `ru`, `uk`, `ja`,
  `zh-Hans`, `zh-Hant`, `ko`, `th`, and `ar` (Arabic with full **right-to-left
  RTL** layout mirroring). Switch live from **View → Language** or the right
  rail **Preferences & Tools → Language** menu (`System Default` or any of the
  26 languages; persisted in `UserDefaults`, or via `language.set` on the local
  command bus).

## 5.13 Photo Studio — field-to-delivery

**Available** (Slices 10.1, 10.2, the 249-photo gate, and the Slice N3 / shell
update). Open it from the **Photo** side of the top-toolbar **Video | Photo** switch,
**Workspace → Photo Studio…**, or the bus command `photo.open`. Photo
Studio now runs **inside the shared Nuru window shell** (same top bar, left rail,
sidebars and transport) instead of a separate sheet. Its panes adapt to the window
size: on narrow windows the side panels stack and the grid density changes. It
reuses the same `MetalFrameRenderer`, LUT library, grade math and `stills.rs`
embedded-JPEG preview as the video editor, so photos and video share one colour
pipeline.

![Photo Studio on the real 249-photo S5II folder: 249/249 grid, wipe split with RAW and GRADE labels, 4:5 crop, Dual Zebras with legend, EXIF card and delivery buttons](../images/05-photo-studio.jpg)

The same sheet in **Warm Paper Light** — the viewer stage stays Film Black:

![Photo Studio in Warm Paper Light with the same real photo, grade and Dual Zebras scope](../images/07-photo-studio-warm-paper.jpg)

### Scan and cull

1. Click **Choose Folder…** and pick a shoot folder. Nuru scans JPG, HEIC, PNG,
   TIFF and RAW files recursively. RAW files show their embedded JPEG through
   `stills.rs`; the original file is never changed.
2. APFS-cloned dual views (for example `By_Time` + `By_Person_and_Group`) share
   a file name and byte size. Nuru keeps the `By_Time` copy and skips the clone.
   Files under `_Outtakes` start with the **Outtake** rating.
3. Click a thumbnail or use `←` / `→` to move. Use the **Filter** menu for
   `All`, `Picks`, `Unrated`, `Rejected` and `Outtakes`.
4. Rate with the buttons, the context menu, or the keyboard:

| Key | Rating | Badge |
| --- | --- | --- |
| `P` | Pick / Circle | amber `P` |
| `K` | Keep | green `K` |
| `X` | Reject / NG | red `X` |
| `U` | Unrated | none |
| `O` (context menu) | Outtake | violet `O` |

Ratings and edits save to `~/Library/Application Support/Nuru/photo-studio.json`,
keyed by file name. **Compare** (also `photo.compare` on the command bus) shows
the selected photo beside the next photo in the current filter, side by side,
raw.

**Gate measurement (2026-12-19 Photos):** 484 files on disk → 235 APFS clones
skipped → **249 unique photos** (235 unrated + 14 outtakes) in **0.974 s**,
including preview start.

### Edit

Select a photo and use the right inspector:

- **Look & Grade:** LUT picker, LUT strength, Temperature, Tint, Exposure,
  Shadows, Highlights, Contrast, Saturation, **Reset grade**.
- **Framing:** crop chips `Original`, `3:2`, `4:5`, `1:1`, `9:16`; rotate
  left/right; Straighten ±15°; **Paper border**. A crop is applied in the Metal
  vertex shader.
- **A/B Split Line:** turn on **A/B** (or press `\`), press `B` for the wipe, or hold the eye icon. The preview shows raw | graded with a draggable centre line and `RAW · BEFORE` / `GRADE + LUT · AFTER` labels. Drag the line or scroll over the preview to move it, double-click to centre it; scroll normally to zoom the photo, pinch to zoom, drag to pan, and double-click the photo to reset zoom. `B` also toggles the split from the keyboard.
- **Copy / Paste look:** **Copy Look** (`C`) copies the grade and LUT; **Paste
  Look** (`V`) applies it to the selected photo or names, and **Apply to Picks**
  paints the current look onto every Circle/Keep photo. Crop, straighten and
  border stay per-photo.
- **Auto WB:** one click solves Gray-World channel means through the grade's WB
  gains and writes Temperature/Tint.
- **Double Exposure:** choose an overlay photo and set Opacity and Blend mode
  (`Balance`, `Additive`, `Screen`, `Lighten`). The default Screen blend runs in
  linear light (`1 − (1 − base) × (1 − overlay × opacity)`). Live preview shows
  the result; clear it with **Clear**.
- **Film Effects (Kioo parity, Slice N3):** a **Film Effects** section in the
  inspector matches Kioo's `FilmEditEffects`. It has **Grain**, **Fade** (from
  Kioo `LabEditParams`), **Adj grain**, **Halation**, **Glow**, **Relight**, and
  **Blur** (`Off`, `Zoom Blur`, `Motion Blur`) with **Blur amount** and a
  **Mask** scope (`Both`, `Subject`, `Background`) with **Mask X** / **Mask Y**
  when a side is selected. These render in both preview and full-resolution
  export through the shared Metal/CPU effect pipeline.

Rotate and straighten run before the Metal crop, so the preview may be slightly
smaller than the 1200 px long edge when straighten is non-zero. Paper border is
previewed and applied on export; because the mat adds pixels around the image, a
framed export's outer aspect differs slightly from the crop chip.

### Scopes and monitoring

The **Scopes** section in Photo Studio (and the video Scopes panel) offers:

| Scope | What it shows |
| --- | --- |
| Waveform / RGB Parade / Vectorscope | existing trace scopes, now with a vectorscope **skin-tone I-line** and reference box |
| **Histogram** | 256-bin luma histogram |
| **EL Zone 3.0** | 13 exposure zones from −6 to +6 stops around 18 % grey |
| **Dual Zebras** | shadow (<5 %) and highlight (>95 %) coverage plus a cell map; fixed legend below the canvas |
| **Clipping Map** | per-cell clipped areas in blue (shadow) and red (highlight) |

Photo Studio adds a **Pre-LUT source** switch: the scope reads the ungraded raw
frame or the post-grade/post-LUT frame. Scope data keeps 64×32 luma/RGB plates
and 128×72 half-sampled vectors, plus the histogram, EL zones and clipping cells.

### EXIF Health Audit and Camera/Rig card

The **Shot & EXIF** card shows camera, lens, focal length, aperture, shutter,
ISO, pixel size, aspect, capture date and white-balance mode. **Audit EXIF**
checks all scanned photos and lists per-photo flags:

| Flag | Rule |
| --- | --- |
| `stuck_wb` | EXIF white balance is Manual |
| `slow_shutter` | shutter slower than 1/60 s |
| `high_iso_stopped_down` | ISO ≥ 3200 at f/8 or smaller |
| `non_3_2` | pixel aspect is not 3:2 (±0.03) |

On the 249 real S5II JPGs the audit took **0.142 s** and flagged **9 files**, all
`slow_shutter`; there were no manual-WB, high-ISO-stopped-down or non-3:2 frames.
The card identifies the rig as **Lumix S5II · DC-S5M2 · 3:2 open gate**.

### Delivery

Choose an export folder in **Deliver** (default `~/Pictures/Nuru Photo Studio
Exports`). Exports use the full-resolution source unless noted:

- **Batch Export:** JPEG, HEIF or PNG in the per-format folders (`Batch`, `heif`,
  `png`). The selected photo can also be exported directly with **Export JPEG** /
  **HEIF**.
- **Carousels 4:5·1:1·9:16·3:2:** one JPEG per aspect into
  `Carousels/Carousel_<aspect>/` (long edge capped at 1440 px in the sheet).
- **Paper border / EXIF frame:** warm paper mat with a caption line (file, camera,
  lens) and a second line (focal, aperture, shutter, ISO, pixel size).
- **Export .cube:** bakes the current grade and LUT into a 33³
  `#LUMIXPHOTOSTYLE NAT` `.cube` with `TITLE`, `LUT_3D_SIZE 33` and domain lines.
- **Clone Album (APFS):** clones Circle/Keep (or named/batch) originals into
  `Album_Circle/`, `Album_Keep/`, `Album_NG/`, `Album_Outtake/` with
  `clonefile(2)` and copies the bytes if APFS clone is unavailable.

**Gate measurement:** selected photo `094405_church_exterior.JPG` graded with
T +18, tint −4, exposure +0.35, shadows +8, highlights −12, contrast +10,
saturation +8, 4:5 crop, straighten +1.5°, then border on:

| Output | Result |
| --- | --- |
| Batch JPEG (4:5, no border) | `3325×4156`, 3.34 MB, 0.57 s |
| Batch HEIF | `3325×4156`, 2.61 MB, 0.55 s |
| Batch PNG | `3325×4156`, 23.49 MB, 1.02 s |
| Paper-border JPEG | `3557×4687`, 3.45 MB, 0.55 s |
| Carousels (4 picks × 4 aspects) | **16 JPEGs**, 0 errors, 1.06 s; samples `997×997`, `798×997`, `561×997`, `1440×960` |
| `.cube` | 35,942 lines, header `#LUMIXPHOTOSTYLE NAT` |
| APFS clone album | 4 originals cloned, byte-identical |

### Kioo photo sync

**Kioo Export** merges `photo_culls` and `look_recipes` into a
`kioo_session_v1.json` without losing existing `takes` or `luts`; **Kioo Import…**
applies `photo_culls` ratings to matching file names and adds look recipes.
`look_recipes` carries the grade object plus an optional `cube_file`. Gate result:
19 culls (3 circle, 1 keep, 1 NG, 14 outtake), 5 look recipes written; an existing
`takes` row survived; importing into a store with one rating cleared restored the
NG rating and loaded 5 presets. LUT live check: after copying the baked `.cube`
into the app LUT folder and rescanning, the picker showed 1 LUT and preview
rendered with it (`094405.cube`, strength 0.80).

### Photo Studio limits

- Photo Studio is mouse/keyboard/trackpad driven; the same actions are available on the
  local command bus as `photo.*` (see `docs/COMMANDS.md`). `--cmd` checks were
  run against the built app in an isolated home. In Photo mode the global
  shortcuts stay active: `⌘E` exports the current photo picks, `?` opens the
  shortcut sheet, and menu commands work; text fields still take normal typing.
- Double-exposure blend is CPU-based and caps the working image at 3000 px on the
  long edge; move it to Metal if 24 MP double-exposure exports are needed.
- **Compare** uses the next photo in the active filter and renders raw previews; it is not a second graded viewer. For raw-vs-graded, use the A/B split line. Preview zoom and pan are for inspection only and are not baked into export.
- Scopes in Photo Studio are driven by the preview; video scopes refresh from the
  paused/live frame path, with the new modes drawn by the same `ScopesPanel`.
- Kioo cull rows carry `file` and `rating`; colour tags are reserved in the schema
  but not written by Nuru yet.
- The preview crop is applied in Metal at preview resolution; exports render the
  full-resolution source.

## 5.14 Editing core, `.pfilm` and Swift bridge

The Rust crate `nuru-core` (`core-rs/`) holds everything that does not depend on
a UI. It is reused from Phosphor Film (GPL-3.0-or-later) and has no GTK or
GStreamer dependencies.

**The `.pfilm` project:** a project is plain JSON saved with the extension
`.pfilm`. It holds:

- name, canvas size and frame rate (default 3840×2160 at 23.976 fps)
- Video track, 5 overlay/picture tracks (`V2..V6`), 8 audio tracks (`A1..A8`),
  Narration track
- clips: media files, still images, titles; each with start, in-point, duration,
  grade, desqueeze, volume, effects, mute, solo, audio FX and track state

Nothing is destructive: edits change this model, never the footage files.

**Edits:** trim, split, cut/copy/paste, ripple delete, transitions, speed
(0.1×–8×), titles, captions (SRT), colour grade (LUT, white balance, exposure,
shadows, highlights, contrast, saturation, chroma key), desqueeze 1.01×–3.00×,
fade and motion keyframes, clip groups, audio tracks and limits.

**Undo / redo:** a snapshot stack (100 steps). Every edit made through the
bridge is undoable. A failed or rejected edit does not touch the project or the
history. History is per session; it is not saved inside `.pfilm`.

**Swift bridge (`NuruCore`):** the UniFFI bridge exposes a `ProjectHandle`
object:

| Operation | What it does |
| --- | --- |
| `createProject(name:)` | New empty project |
| `loadPfilm(path:)` | Open a `.pfilm` file |
| `savePfilm(path:)` | Save the project as `.pfilm` |
| `addClip(spec:)` | Add a media clip on a track at a time (host passes media facts) |
| `trimClip(id:newStart:newDuration:)` | Move start and change length; in-point follows |
| `splitClip(id:at:)` | Split the clip at a timeline time; returns the new right clip id |
| `undo()` / `redo()` | Step through the history; return `true` when changed |
| `timeline()` | Read-only view: name, canvas, duration, clips, undo/redo state |
| `clip(id:)` | One clip by id |
| `captionsJson()` / `setCaptionsJson(json:)` | Read or replace captions (undoable) |
| `applyEdits(editsJson:)` | Run assistant edit proposals as one undoable transaction |
| `captionsToSrt(json:)` / `captionsFromSrt(text:)` | SRT encode / decode via `captions.rs` |

Tracks are `TrackSlot.video`, `.audio(index: 0...7)`, `.narration` and
`.overlay(index: 0...4)` (the stacked `V2..V6` picture lanes). Errors come back as Swift
errors with a plain message (for example "that trims past the end of the
source"). Swift calls should run off the main thread when they touch files.

**Engine folders:** Nuru looks for local speech and language engines in
`~/Library/Application Support/Nuru/engines` first, and in the upstream
`~/.local/share/phosphor` folder only as a fallback. `NURU_LLAMA_SERVER`
overrides the llama-server path. Speech engines look in `engines/whisper`
(whisper.cpp models), `engines/llama.cpp` (llama-server) and `engines/venv` +
`engines/whisper` (faster-whisper). See `docs/LOCAL-AI.md` for the exact search
order. `.pfilm` files also store captions written by the speech model or
imported from `.srt`.

## 5.15 Workspace tools, scopes, wipe and relink

- **Tools menu (timeline toolbar, Cinema Pro):** Before/After Wipe, Scopes,
  Auto-Reframe Subject (crop), Save Current Look to Selected Clip / Restore
  Selected Clip Look (enabled when a clip is selected), Project Canvas, Zoom
  Timeline In / Out / 100%, Recovery Snapshots…, Relink Missing Media…, Save Copy
  with Media…, Diagnostics…, Freeze Frame, Reverse Clip, Speed Ramp, Auto-Duck,
  Detach Scopes / Media Pool and Local AI.
- **Diagnostics and crash log:** **Diagnostics…** shows recent app events and
  system details (**Copy diagnostics**), plus a **Crash log** row. Use **Export
  crash log…** to save `~/Library/Logs/Nuru/crash.log` to a file, or **Clear crash
  log** to remove it. Both buttons show their state in the sheet.
- **Scopes:** see [Cinema Pro](04_cinema_pro.md) and
  [Photo Studio scopes](05_feature_reference.md#photo-studio). Video scopes use
  the last decoded frame when playback is paused, so toggling or seeking while
  paused updates the scope; **Close** hides the panel.
- **Before/After Wipe:** drag anywhere on the viewer or drag the divider. The
  left side shows the raw picture before the grade, the right side shows the
  graded picture, with BEFORE / AFTER labels. It works together with Scopes.
- **Reference Wipe:** load a still from **Reference Wipe → Load Reference
  Still…** to compare against a Kioo grab or saved frame.
- **Mute / solo:** select a clip to show **M** and **S** next to **Vol**. Both
  are stored in the `.pfilm` clip, survive save and reopen, and undo/redo with
  **Undo** / **Redo**.
- **Relink sheet:** when recovery or an opened project has offline media, Nuru
  opens **Relink & Portable Project** automatically and lists each missing
  file. **Relink Folder…** searches a chosen folder and its subfolders by file
  name; **Save Copy with Media…** collects the project and media; otherwise the
  sheet says all media files are online.
- **Checks:** Rust `clip_audio_state` test covers mute/solo save, reopen, solo
  replacement, undo/redo and invalid ids; Swift `ExportTests` cover a per-clip LUT
  applied in export and a mixed-size timeline where the second clip is
  letterboxed with black bars, not stretched.

## 5.16 Multi-display and utility windows

- **Clean Feed:** click **Clean Feed** in the timeline toolbar to open a
  borderless full-screen 10-bit Metal output on Display 2. It follows the main
  viewer while you play, scrub and grade. If Display 2 is unplugged, Clean Feed
  closes and the picture returns to the main window. Bus commands
  `cleanfeed.toggle` control it.
- **Detachable Scopes / Media Pool:** in the **Color** inspector or **Tools**
  menu, choose **Detach Scopes Window** or **Detach Media Pool Window**. The
  Scopes window shows the live Waveform / RGB Parade / Vectorscope from the
  current frame; the Media Pool window shows the same scan, groups, color tags,
  rename pattern and clone export as the sidebar. Close a utility window from its
  own Close button or the same menu item. Bus commands `utility.scopes` and
  `utility.media` toggle them.
- **Modes:** **Essential** keeps the light path (no scopes, Clean Feed, utility
  windows, organizer or audio polish). **Creator** adds Group, the Media Pool
  organizer, Auto-Duck, clip EQ/Voice Isolation, −14 LUFS export and right-click
  Freeze Frame / Reverse Clip / Speed Ramp. **Cinema Pro** adds the **Tools**
  menu, scopes, reference wipe, Clean Feed, desqueeze, Kioo tools and detached
  Scopes / Media Pool windows.

## 5.17 Help and About

- **Nuru → About Nuru:** version, GPL-3.0-or-later licence and credits for
  Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).
- **Help → Nuru Quick Guide** (`⌘?`): quick-start guide to this build, matched to
  manual v2.2.
- **Help → Nuru User Manual on GitHub:** opens the living manual.

## 5.18 Limits in this build

- Export carries the live AVAudioEngine multi-track mix: camera, Audio 1–8 and
  narration, each with its clip volume and pitch-preserved speed. The mix is
  rendered offline at 48 kHz stereo and written as AAC in HEVC/H.264 MP4/MOV or
  PCM in ProRes; ffmpeg formats get the same mix. If every voice is muted the
  export is silent instead of falling back to camera audio. Titles, PiP and GPU
  effects are included in export. Essential exports without GPU effects and with
  desqueeze off; the active effects and desqueeze setting return when you switch
  back to Creator or Cinema Pro.
- Clips of different frame sizes are fitted (letterboxed or pillarboxed, never
  stretched) inside the project canvas in export.
- The grade, desqueeze and crop controls are viewer-wide defaults; per-clip looks
  (grade, LUT path, desqueeze, crop) are saved in `.pfilm` with **Save Look** in
  the Color inspector or **Tools → Save Current Look to Selected Clip**, and
  restored with **Restore Look**.
- Per-clip mute and solo are saved in `.pfilm` and undo/redo with the other
  edits.
- Crop is a centred aspect crop (presets). Freehand crop edges and move/zoom
  inside the crop come later. Size examples use even rounding for encoders.
- Export skips empty timeline gaps rather than padding them with black.
- Preview runs at the source frame rate; preview quality reduces GPU/display work
  only, not 4K decoding.
- Desqueeze uses Full Frame coverage, Stretch Width and no extra vignette crop or
  delivery-aspect crop in the viewer. The core supports all of them.
- The player requests `x420` (10-bit 4:2:0 biplanar). Requesting `x422` from
  AVPlayerItemVideoOutput returned no frames for the 4:2:2 clip, so `x420` is the
  safe 10-bit request; 4:2:2 chroma is resampled by VideoToolbox, not crushed to
  8 bits.
- The app is ad-hoc signed for local use, not notarised.
- Photo Studio limits (double exposure cap, raw Compare previews, Kioo colour
  tags) are listed with [Photo Studio](05_feature_reference.md#photo-studio).

## Shoot Catalog, Time-of-Day Grouping & Google Drive CloudSync

- **Universal Sort & Calendar/TOD Grouping**: Use the **`⇅`** (`arrow.up.arrow.down`) button beside **Group by** to cycle `Newest` / `Oldest` / `Name` / `Size`. New grouping modes match Kioo: `Date (Y / M / D)`, `Part of Day` (`Dawn`, `Morning`, `Midday`, `Afternoon`, `Golden Hour`, `Evening`, `Night`), `Hour of Day`, `Shoot & Chapter`, and `Genre`.
- **10 Pro Shoot Presets & `shoot_catalog`**: Scanning a folder containing `kioo_session_v1.json` automatically loads Kioo's `shoot_catalog` (Shoot Days, Multi-Day Parent Events, Chapter Windows, and Genre tags). Start any of the 10 matching presets (`Wedding`, `Church / Sabbath`, etc.) from the Organizer `⋯` menu, or tag individual items via their Genre submenu.
- **Google Drive / Photos CloudSync Delivery Folder**: Pick a target folder (auto-detects Google Drive for Desktop `My Drive/Kioo-Nuru-Share` when installed) and click **Sync** to mirror qualifying items (`Picks & Edited` by default) as zero-copy APFS clones / copies plus native 2048 px client Web JPEGs. `CloudSync/` folders are automatically excluded from Organizer scans so synced deliveries never duplicate.

## Offline Local Asset Library & Creative Overlays (Slice 12.3b)

- **Local Asset Library (`LocalAssetLibrary.swift`)**: 100% offline catalog and
  drop-in scanner across **6 categories** (`LUTs`, `Transitions`, `Fonts`,
  `Stickers`, `SFX`, `MotionPresets`) under
  `~/Library/Application Support/Nuru/AssetPacks/{LUTs,Transitions,Fonts,Stickers,SFX,MotionPresets}`.
  - **LUTs:** links installed `.cube`/`.lut` packs from `LutLibrary` plus drop-in LUT packs.
  - **Transitions:** 11 built-in GPU transitions (`Crossfade`, `Dip to Black`, `Slide Left`, `Slide Up`, `Push`, `Zoom Punch`, `Wipe Left`, `Circle Iris`, `Whip Pan Blur`, `Glitch Cut`, `Light Leak`) plus `.json` drop-ins.
  - **Fonts:** curated installed fonts plus `.ttf`/`.otf`/`.ttc` drop-ins registered on demand via CoreText.
  - **Stickers:** 12 procedural offline badge/SF-Symbol stickers (`REC ●`, `OPEN GATE 3:2`, `Callout Arrow ↗`, `Star ★`, `Verified ✓`, `Sparkle ✦`, `Location Pin`, `Take Slate`, `Heart ♥`, `Viewfinder`, `LIVE`, `S5II Camera`) rendered to transparent `CGImage`/`MTLTexture`, plus drop-in PNG/SVG/JPG/HEIC packs.
  - **SFX:** 8 deterministic offline 48 kHz mono 16-bit PCM WAV effects (`Whoosh`, `UI Pop`, `Film Click`, `Shutter Snap`, `Warm Chime`, `Riser`, `Ding`, `Bass Hit`) generated on demand under `AssetPacks/SFX/.builtin/`, plus drop-in `.wav`/`.aif`/`.mp3`/`.m4a` clips.
  - **Motion Presets:** 7 keyframed animation curves (`Pop In`, `Slide Up`, `Slide Left`, `Gentle Zoom`, `Pulse`, `Spin In`, `Fade Drift`) plus `.json` drop-ins.
- **Handwriting Overlays:** Freehand stroke recorder (`HandwritingCanvasSheet`) persists `ClipKind::Handwriting` (`strokes_json`, `draw_in_s`, `erase_out_s`) in `.pfilm` and renders progressive draw-in / erase-out strokes in `OverlayCompositor` with quantized LRU `MTLTexture` caching.
- **Kinetic Captions & Word-Level Timings:** `SpeechCaptioner.whisperCppJSON` parses `whisper-cli -ojf -ml 1 -sow`, merging BPE/SentencePiece sub-word and punctuation tokens, tightening silence gaps, and falling back deterministically to character-weighted proportional timing when tokens lack valid sub-word timestamps. `KineticCaptionRenderer` renders active-word highlights (`Highlight Pill`, `Underline Bar`, `Color Pop`, optional `Scale Pop`) synced to timeline time and cached per `(captionID, activeWordIndex, style)`.
- **Essential Mode Invariant:** `Essential` hides the `Templates` tab, skips asset scanning, and renders standard lightweight overlays only with zero extra idle allocations or timers.

## Phase 12 Stability, 4:2:2 vs 4:2:0 Decode & V2+ Auto-Proxy (Slice 12.7)

- **4:2:2 vs 4:2:0 10-bit Decode on Apple Silicon (Apple M3):**
  - `105241_video_05.MP4` (real S5II 3840×2560 HEVC Main 10 `4:2:0`, requesting `x420`): **224.1 fps** (**4.46 ms/frame**, **16.4% CPU**, `144.4 MB` RSS).
  - `S5II_4K_10bit_422.MOV` (3840×2160 H.264 High `4:2:2` 10-bit): requesting `x420` decodes at **263.0 fps** (**3.80 ms/frame**, **14.2% CPU**, `151.0 MB` RSS; VideoToolbox resamples chroma to `4:2:0` 10-bit); requesting native `x422` avoids the chroma resample and decodes at **413.4 fps** (**2.42 ms/frame**, **19.0% CPU**, `155.3 MB` RSS). `S5II_1080p_10bit_422.MOV` (`x422`) decodes at **1286.9 fps** (**0.78 ms/frame**).
  - Live `AVPlayerItemVideoOutput` stays on `x420` as the reliable 10-bit display output while `NuruMetalVideoCompositor` supports both `x420` and `x422` source pixel buffers directly in Metal.
- **V2+ Auto-Proxy Fallback (`V2AutoProxyManager`):** When stacked video layers reach the threshold (`>= 2` simultaneous video layers and source width `>= 1920 px`) in `Creator` or `Cinema Pro`, `V2+` clips (`trackIndex > 0`) can fall back to an aspect-preserving `1280 px` VideoToolbox H.264 proxy under `~/Library/Application Support/Nuru/ProxyCache/` (atomic `.part` write, FNV-64 + size + mtime key, zero source-folder writes). `V1` stays native 10-bit, **Export always uses full-res originals**, and **`Essential` stays untouched** (V1 only, zero proxy or compositor overhead).
- **Phase 12 Gate Verification:** V1 fast-path vs `NuruMetalVideoCompositor` parity max diff **`0.00392`** (`< 0.01`, zero grade and LUT + grade); 100-frame 4K `cancelAllPendingVideoCompositionRequests()` soak **`9.50 ms` avg**, `CompositorTexturePool` **`2 -> 0`** after `purgeCompositorPool()`, RSS delta **`-18.0 MB`** (`190.7 MB` peak); packaged `Nuru.app` **`0.0%` idle CPU** (`171.7 MB` RSS), **`6.00%` median `Essential` 4K playback CPU** (`174.3 MB` max RSS, `0` dropped frames), and **`2.11×` realtime** 4K export.
