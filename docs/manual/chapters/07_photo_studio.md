# 7. Photo Studio — field-to-delivery (Phase 10)

**Available** (Slices 10.1, 10.2 and the 249-photo gate). Open it from the
**Photo Studio** workspace preset or **Workspace → Photo Studio…**. The sheet reuses
the same `MetalFrameRenderer`, LUT library, grade math and `stills.rs` embedded-JPEG
preview as the video editor, so photos and video share one colour pipeline.

## 7.1 Scan and cull

1. Click **Choose Folder…** and pick a shoot folder. Nuru scans JPG, HEIC, PNG, TIFF
   and RAW files recursively. RAW files show their embedded JPEG through
   `stills.rs`; the original file is never changed.
2. APFS-cloned dual views (for example `By_Time` + `By_Person_and_Group`) share a
   file name and byte size. Nuru keeps the `By_Time` copy and skips the clone.
   Files under `_Outtakes` start with the **Outtake** rating.
3. Click a thumbnail or use `←` / `→` to move. Use the **Filter** menu for
   `All`, `Picks`, `Unrated`, `Rejected` and `Outtakes`.
4. Rate with the buttons, the context menu, or the keyboard:

| Key | Rating | Badge |
|---|---|---|
| `P` | Pick / Circle | amber `P` |
| `K` | Keep | green `K` |
| `X` | Reject / NG | red `X` |
| `U` | Unrated | none |
| `O` (context menu) | Outtake | violet `O` |

Ratings and edits save to `~/Library/Application Support/Nuru/photo-studio.json`,
keyed by file name. **Compare** (also `photo.compare` on the command bus) shows the
selected photo beside the next photo in the current filter, side by side, raw.

**Gate measurement (2026-12-19 Photos):** 484 files on disk → 235 APFS clones
skipped → **249 unique photos** (235 unrated + 14 outtakes) in **0.974 s**, including
preview start.

## 7.2 Edit

Select a photo and use the right inspector:

- **Look & Grade:** LUT picker, LUT strength, Temperature, Tint, Exposure, Shadows,
  Highlights, Contrast, Saturation, **Reset grade**.
- **Framing:** crop chips `Original`, `3:2`, `4:5`, `1:1`, `9:16`; rotate left/right;
  Straighten ±15°; **Paper border**. A crop is applied in the Metal vertex shader.
- **Before/After:** turn on **Before/After** (or press `B`). Drag over the preview
  for a raw | graded split with `RAW · BEFORE` and `GRADE + LUT · AFTER` labels.
- **Copy / Paste look:** **Copy Look** (`C`) copies the grade and LUT; **Paste Look**
  (`V`) applies it to the selected photo or names, and **Apply to Picks** paints the
  current look onto every Circle/Keep photo. Crop, straighten and border stay
  per-photo.
- **Auto WB:** one click solves Gray-World channel means through the grade's WB gains
  and writes Temperature/Tint.
- **Double Exposure:** choose an overlay photo and set Opacity. The blend runs in
  linear light (`1 − (1 − base) × (1 − overlay × opacity)`). Live preview shows the
  result; clear it with **Clear**.

Rotate and straighten run before the Metal crop, so the preview may be slightly
smaller than the 1200 px long edge when straighten is non-zero. Paper border is
previewed and applied on export; because the mat adds pixels around the image, a
framed export's outer aspect differs slightly from the crop chip.

## 7.3 Scopes and monitoring

The **Scopes** section in Photo Studio (and the video Scopes panel) offers:

| Scope | What it shows |
|---|---|
| Waveform / RGB Parade / Vectorscope | existing trace scopes, now with a vectorscope **skin-tone I-line** and reference box |
| **Histogram** | 256-bin luma histogram |
| **EL Zone 3.0** | 13 exposure zones from −6 to +6 stops around 18 % grey |
| **Dual Zebras** | shadow (<5 %) and highlight (>95 %) coverage plus cell map |
| **Clipping Map** | per-cell clipped areas in blue (shadow) and red (highlight) |

Photo Studio adds a **Pre-LUT source** switch: the scope reads the ungraded raw
frame or the post-grade/post-LUT frame. Scope data keeps 64×32 luma/RGB plates and
128×72 half-sampled vectors, plus the new histogram, EL zones and clipping cells.

## 7.4 EXIF Health Audit and Camera/Rig card

The **Shot & EXIF** card shows camera, lens, focal length, aperture, shutter, ISO,
pixel size, aspect, capture date and white-balance mode. **Audit EXIF** checks all
scanned photos and lists per-photo flags:

| Flag | Rule |
|---|---|
| `stuck_wb` | EXIF white balance is Manual |
| `slow_shutter` | shutter slower than 1/60 s |
| `high_iso_stopped_down` | ISO ≥ 3200 at f/8 or smaller |
| `non_3_2` | pixel aspect is not 3:2 (±0.03) |

On the 249 real S5II JPGs the audit took **0.142 s** and flagged **9 files**, all
`slow_shutter`; there were no manual-WB, high-ISO-stopped-down or non-3:2 frames.
The card identifies the rig as **Lumix S5II · DC-S5M2 · 3:2 open gate**.

## 7.5 Delivery

Choose an export folder in **Deliver** (default `~/Pictures/Nuru Photo Studio
Exports`). Exports use the full-resolution source unless noted:

- **Batch Export** — JPEG, HEIF or PNG in the per-format folders (`Batch`,
  `heif`, `png`). The selected photo can also be exported directly with **Export
  JPEG** / **HEIF**.
- **Carousels 4:5·1:1·9:16·3:2** — one JPEG per aspect into
  `Carousels/Carousel_<aspect>/` (long edge capped at 1440 px in the sheet).
- **Paper border / EXIF frame** — warm paper mat with a caption line (file, camera,
  lens) and a second line (focal, aperture, shutter, ISO, pixel size).
- **Export .cube** — bakes the current grade and LUT into a 33³
  `#LUMIXPHOTOSTYLE NAT` `.cube` with `TITLE`, `LUT_3D_SIZE 33` and domain lines.
- **Clone Album (APFS)** — clones Circle/Keep (or named/batch) originals into
  `Album_Circle/`, `Album_Keep/`, `Album_NG/`, `Album_Outtake/` with
  `clonefile(2)` and copies the bytes if APFS clone is unavailable.

**Gate measurement:** selected photo `094405_church_exterior.JPG` graded with
T +18, tint −4, exposure +0.35, shadows +8, highlights −12, contrast +10,
saturation +8, 4:5 crop, straighten +1.5°, then border on:

| Output | Result |
|---|---|
| Batch JPEG (4:5, no border) | `3325×4156`, 3.34 MB, 0.57 s |
| Batch HEIF | `3325×4156`, 2.61 MB, 0.55 s |
| Batch PNG | `3325×4156`, 23.49 MB, 1.02 s |
| Paper-border JPEG | `3557×4687`, 3.45 MB, 0.55 s |
| Carousels (4 picks × 4 aspects) | **16 JPEGs**, 0 errors, 1.06 s; samples `997×997`, `798×997`, `561×997`, `1440×960` |
| `.cube` | 35,942 lines, header `#LUMIXPHOTOSTYLE NAT` |
| APFS clone album | 4 originals cloned, byte-identical |

## 7.6 Kioo photo sync

**Kioo Export** merges `photo_culls` and `look_recipes` into a
`kioo_session_v1.json` without losing existing `takes` or `luts`; **Kioo Import…**
applies `photo_culls` ratings to matching file names and adds look recipes.
`look_recipes` carries the grade object plus an optional `cube_file`. Gate result:
19 culls (3 circle, 1 keep, 1 NG, 14 outtake), 5 look recipes written; an existing
`takes` row survived; importing into a store with one rating cleared restored the
NG rating and loaded 5 presets. LUT live check: after copying the baked `.cube` into
the app LUT folder and rescanning, the picker showed 1 LUT and preview rendered with
it (`094405.cube`, strength 0.80).

## 7.7 Limits and notes

- The sheet is mouse/keyboard driven; the same actions are available on the local
  command bus as `photo.*` (see `docs/COMMANDS.md`). `--cmd` checks were run against
  the built app in an isolated home.
- Double-exposure blend is CPU-based and caps the working image at 3000 px on the
  long edge; move it to Metal if 24 MP double-exposure exports are needed.
- Compare uses the next photo in the active filter and renders raw previews; it is
  not a second graded viewer.
- Scopes in Photo Studio are driven by the preview; video scopes still refresh from
  the paused/live frame path, with the new modes drawn by the same `ScopesPanel`.
- Kioo cull rows carry `file` and `rating`; colour tags are reserved in the schema
  but not written by Nuru yet.
