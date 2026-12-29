# 3 · Creator Tier

**Creator** is the balanced mode for YouTube videos, social media edits and
multi-clip projects. It keeps the light path fast while adding tracks, titles,
effects, the Media Pool organizer and audio polish. Creator is the default mode.

![Creator mode with the Social 9:16 workspace: real S5II clip cropped 9:16 with Social-safe guides, Crop inspector, and the Media Pool organizer showing 551 items and 23 sessions](../images/03-creator-mode.jpg)

Switch to Creator in the top header, or with **Experience Mode → Creator**.

## What Creator adds

- **No 2-clip limit.** Add as many video, still, audio and overlay clips as the
  project needs.
- **Multi-track stacking:** video rows **V2…V6** (overlays) stack above **V1**;
  audio rows **A1…A8** plus **Narration** sit below. Use **+ Video** / **+ Audio**
  to show more rows.
- **Track headers:** video tracks have **Eye** (hide/show — hidden tracks are
  skipped in playback) and **Lock**. Audio tracks have **M** (mute), **S**
  (solo), **Lock**, and a **dB gain** pill (−24…+12 dB: drag vertically,
  double-click to reset to `0.0`). All track states persist in the `.pfilm`.
- **Clip cards:** video clips show filmstrip thumbnails, a `Graded` badge when a
  look is attached, diagonal transition hatches, and corner **fade-in / fade-out
  handles**. Audio clips show dense waveforms with draggable fade dots and an
  inline dB readout. **Blade** (scissors) splits a clip exactly where you click;
  `Esc` returns to Select.
- **Group and Ungroup:** select two or more clips and click **Group**. The clips
  get a 2 pt color border and a chip such as `Group 1 [▶1 · 🖼1 · ↻1]` shows in
  the toolbar. Click the chip to select the group. **Ungroup** removes it. Group
  and Ungroup are each one undo step and save in `.pfilm`.
- **Titles, Stickers, Handwriting & Asset Library (12.3b):** **Templates**
  adds CoreText titles, PiP images, offline procedural/drop-in **Stickers…**,
  progressive **Draw…** handwriting overlays (configurable draw-in and
  erase-out durations with cached Metal textures), and the **Local Asset
  Library** browser covering **LUTs**, **Transitions**, **Fonts**, **Stickers**,
  synthesized **SFX**, and **Motion Presets** (plus user drop-in packs under
  `~/Library/Application Support/Nuru/AssetPacks/`). **Effects** sets B&W,
  Grain, Vignette, Blur, Chroma key, **Stabilization** (`Off / Light /
  Standard / Strong`), **2-Pass Vision Stab** (runs Apple Vision registration at
  `~640×360` with zero-phase Gaussian smoothing, auto-zoom border clamp, and
  source-time caching under `~/Library/Application Support/Nuru/StabilizationCache/`
  so splits and slips reuse the analysis without writing sidecars to media
  folders), and **Super Resolution** (`Off`, **Fast Spatial 2× (MetalFX)**, or
  optional local **CoreML 2× (`.mlpackage`)**), plus **Magic Mask & Remover**
  (tracks a selected ROI across frames with Vision `VNTrackObjectRequest` →
  `VNGenerateForegroundInstanceMaskRequest` and 3-frame temporal alpha
  smoothing, caches full-range luma `.mp4` masks under
  `~/Library/Application Support/Nuru/MagicMaskCache/` indexed by source media
  time so splits and slips reuse them, supports **Magic Mask** subject cutout
  or **Magic Remover** neighborhood inpaint fill with **Feather** & **Invert**,
  and includes an optional local `.mlpackage` import slot under
  `engines/magicmask/`). **Essential** stays untouched with zero stabilization,
  upscale, or AI mask overhead.
- **Kinetic Captions:** speech captions from `whisper-cli -ojf -ml 1 -sow` or
  `faster-whisper` include per-word timings; enable **Kinetic Word Highlight**
  (Highlight Pill, Underline Bar, or Color Pop + optional **Scale Pop**) in the
  **Templates** sidebar or **Local AI** sheet. **Essential** keeps captions as
  lightweight static overlays and skips the asset library entirely.
- **Media Pool organizer:** scan a whole shoot folder, group by Time Session,
  Media Type, Kioo Rating, Lens/Aspect, Color Tag or Smart Bins, and export
  zero-copy APFS clones.
- **Audio polish:** 3-band clip EQ, Voice Isolation, Auto-Duck under narration,
  −14 LUFS export normalisation and live track VU meters. Right-click a clip for
  **Freeze Frame**, **Reverse Clip** and **Speed Ramp**.
- **Preview 1/2 by default** (you can change it), and the top-right **Export ▾**
  menu shows all quick targets: 480p, 720p, 1080p, 4K UHD, GIF and 10-bit Master.
- **No desqueeze or pro monitoring.** Anamorphic desqueeze, Scopes, Reference
  Wipe, Clean Feed, detached utility windows, Kioo tools and Local AI need
  Cinema Pro.

## Start here

1. Click **Creator** in the top header. The right rail shows **LUTs**, **Color**,
   **Effects**, **Crop**, **Export**. The left rail shows **Media**, **Audio**,
   **Titles**.
2. Click **Import Clips…** in the Media Pool (`⌘O`), or click **Scan Shoot
   Folder…** and pick a shoot folder to fill the organizer.
3. Add audio from the **Audio** sidebar, and use **+ Video** / **+ Audio** at the
   bottom of the timeline to show more lanes.
4. Trim, split, move and delete clips as in [Essential](02_essential.md).
5. Add titles, pictures and effects from **Templates** and **Effects**.
6. Check **Preview**. Creator starts at **1/2**. Pick **Full** for detail or
   **1/4** for a faster edit.
7. Export with **Export ▾**. For ProRes, multi-size batch or loudness
   normalisation, open **Advanced Export…**.

## Multi-track timeline reference

- **Stacked playback:** when more than one video track is active (or a clip has
  fades), Nuru builds an `AVMutableVideoComposition` with top-down layers and
  opaque occlusion culling; single-track projects keep the fast path. Layers are
  aspect-fitted to the V1 canvas, and the same composition drives **Export**.
- **Sticky Edges:** dragging a clip snaps to clip edges, the playhead and 0 s
  within 0.25 s. Once snapped, the clip stays on that edge until you drag more
  than 0.45 s past it. Turn **Snap** off for free placement.
- **Hover Gap Removal:** move the pointer over a gap between clips. A small red
  trash button appears. Click it to close gaps on that track.
- **Freeze Frame:** put the playhead over a video clip and choose **Tools →
  Freeze Frame at Playhead** (or right-click the clip → **Freeze Frame**). Nuru
  saves a PNG still and places it on **V2** for 2 seconds at the playhead.
- **Reverse Clip:** choose **Tools → Reverse Selected Clip** (or right-click →
  **Reverse Clip**). Nuru reverses only the clip's own trimmed source range in
  place with local `ffmpeg` and points the clip at the new file. The clip keeps
  its timeline spot, source in-point, trim, speed and grade.
- **Speed Ramps:** right-click a video clip → **Speed → Ramp 0.5× → 1× → 2×**
  (or the reverse) or use **Tools → Speed Ramp**. Nuru splits the clip into three
  equal parts. A clip must be at least 0.6 s long.

## Media Pool organizer

1. In the **Media Pool** sidebar, click **Scan Shoot Folder…** and pick a shoot
   folder (for example `Pictures/Lumix S5II/2026-12-19`). Nuru scans video,
   photo, audio and Kioo proxy files without moving them.
2. Pick a **Group by** dimension: **Time Session**, **Media Type**, **Kioo
   Rating** (`Circle`/`Keep`/`NG`/`Outtake`/`Unrated`), **Lens / Aspect**,
   **Color Tag** (8 tags) or **Smart Bins**. Each group shows its item count.
   Switch between **List** and **Gallery** grid mode from the organizer header,
   then pinch-to-zoom or drag the density slider (`2..6` columns) to resize
   tiles. Click a group to show its files, click a file/tile to add it to the
   timeline, or click/right-click to set one of the 8 color tags.
3. **Smart Bins:** right-click a session, type, rating or color-tag group and
   choose **Save as Smart Bin…**. Give it a name. The bin updates as you tag or
   rate files. Open **Group by → Smart Bins** to see its matches; click the trash
   icon or right-click the bin to delete it.
4. **Batch rename:** type a pattern in the **Rename pattern** field. Tokens are
   `{name}`, `{session}`, `{type}`, `{rating}`, `{date}`, `{n}` and padded
   `{n:03}`. Open the **⋯** menu → **Apply Rename Pattern…**. Nuru shows a
   confirmation with an example before it renames any file.
5. **Zero-copy export:** the **⋯** menu offers **Export Grouped Clones…**
   (folders per group) and **Export Dual Views…** (`By_Time` and `By_Group`
   folders). On APFS these use `clonefile` so they take almost no extra disk
   space; on other volumes they fall back to a normal copy. Each clone uses the
   current rename pattern.
6. The organizer also opens in its own window from the **Color** inspector →
   **Detach Media Pool Window**, or **Tools → Detach Media Pool Window** (in
   Cinema Pro).

## Audio polish (Creator and Cinema Pro)

- **Live Track VU meters:** the bottom edge of every audio track header (`A1…A8`
  and `N`) shows a live green/amber/red level bar while audio plays. The Audio
  sidebar also shows the narration meter.
- **3-band clip EQ + Voice Isolation:** select an audio clip (or a video clip
  with camera audio) in the **Audio** sidebar. Use **Low**, **Mid** and **High**
  (−12…+12 dB). Turn on **Voice Isolation** for a 90 Hz high-pass and a +4 dB
  presence lift at 2.8 kHz. EQ applies to live playback and export, and saves in
  `.pfilm` as one undo step per change.
- **Auto-Duck Music Under Narration:** turn it on in the Audio sidebar, the
  **Tools** menu, or with the bus command `duck.set`. Audio 1–8 tracks drop by
  8 dB while a narration clip speaks; camera audio stays unchanged. Auto-Duck
  applies to live playback and export.
- **−14 LUFS export:** turn on **Normalize to −14 LUFS** in the **Export**
  inspector, the **Tools** menu or the Advanced Export sheet. Export measures the
  stereo mix with K-weighted loudness (ITU-R BS.1770-style gates), scales it to
  −14 LUFS, then applies the master limiter.
- **Voice Studio & Offline Speech Cleanup (12.4):** select any clip with audio
  in the **Audio** sidebar to access 1-tap studio presets (*Clean Voiceover*,
  *Deep Podcast*, *Warm Documentary*, *Radio Punch*, *Indoor Echo Fix*,
  *Telephone*, *Megaphone*, *Cinematic Reverb*), offline de-noise/de-reverb
  cached under `Application Support/Nuru/VoiceCleanup/` (using optional local
  DeepFilterNet or built-in pure-Rust `rustfft` STFT cleanup; never mutating
  originals), live `AUSoundIsolation` with PDC latency readout, keyframed
  volume/pan envelopes, Reverb presets, 3D Spatial Audio, and vocal separation.
  Kioo `kioo_session_v1.json` `voice_studio_preset` tags auto-apply on rough-cut
  import. Essential mode stays untouched with zero heavy DSP overhead.
- **Director Mode & VO Markers (13.1):** when a Kioo session includes
  `scene_plan_v1`, Nuru assembles takes in scene order (picking `CIRCLE`, or
  best `KEEP` fallback, per scene; honoring `Scene N - T1/T2/T3` labels) and
  places cyan `[VO_LATER]` voiceover placeholder markers on the ruler. Use
  **Prev VO** / **Next VO** in the **Audio** sidebar to jump straight to each
  marker, record onto **Narration**, and click **Enhance Voice (12.4)** in one
  tap. Export the assembled sequence via **Export FCPXML (1.10)…** (Final Cut
  Pro / DaVinci Resolve with scene + `[VO_LATER]` markers) or **CapCut Folder +
  .srt…** (`01_<Slug>_T02_CIRCLE.<ext>` zero-copy APFS clones + `<Project>_cues.srt`).

## Export in Creator

**Export…** (`⌘E`) saves the whole timeline through the same shared Metal shader
graph as the viewer: grade, 33³ LUT, crop, GPU effects, CoreText titles, PiP
overlays and captions are baked in. Native VideoToolbox formats are MOV · HEVC
10-bit, MP4 · H.264 and MOV · ProRes 422 with PCM audio. Exports write to an
atomic `.part` file first. Optional ffmpeg fallback adds AVI, MKV, GIF (480 px,
max 20 s), FLAC and Opus. Format and benchmark tables are in
[Feature Reference](05_feature_reference.md).

## Performance

More clips, titles, overlays and effects add work. If playback stutters, set
**Preview to 1/4**, hide overlays you do not need, or make the cut in Essential
and finish in Creator. Background thumbnails, waveforms and scrub pages pause
while playback runs.

For a full lesson, see [Scenario Recipes](06_scenario_recipes.md).
