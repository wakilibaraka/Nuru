# 6 · Scenario Recipes

Eight step-by-step recipes for real shoots. Each recipe uses the features of one
tier or one workflow and ends with a finished file you can share. Every
screenshot in this chapter comes from the built app on the real S5II corpus
(`/Users/baraka/Pictures/Lumix S5II/2026-12-19`) through
`docs/manual/scripts/capture_screenshots.py`.

## Recipe 1 — Fast cut, grade and export in Essential

![Essential mode with one S5II clip and the limited right rail](../images/02-essential-mode.jpg)

1. Open Nuru and click **Essential** in the top header. The right rail shows
   **Color**, **LUTs**, **Crop** and **Export** only.
2. Click **Import Clips…** in the Media Pool (or press `⌘O`). Choose up to two
   picture clips. They land on V1 in order. If you try to add a third picture
   clip, Nuru keeps the first two and shows the Essential limit message in the
   status line.
3. Click **Audio** on the left rail. Click **Audio 1…** to add a music file, or
   **Add Narration…** to add a voice file. You can add two separate audio clips
   in total. Camera audio from the two video clips plays with the picture.
4. Make the cut. Drag a clip body to move it. Drag a clip edge to trim it. Click
   the **Blade** tool and click the timeline to split, or put the playhead in
   place and click **Split**. Select a clip and press `⌫` to ripple delete.
   Press `⌘Z` to undo.
5. Click **Color** on the right rail. Drag Exposure, Contrast, Saturation, or the
   white balance sliders (or scroll the wheel over them; Shift coarse, Option fine). Click **A/B Split Line** or press `B` to show raw on the left and graded on the right; drag the centre line to compare. Click **LUTs** to apply a LUT and set LUT Mix (scroll the wheel over the LUT list to cycle looks). Click **Crop** to
   pick 16:9, 9:16, 4:5, 1:1 or another frame. Colour grading and crop work at
   full strength in Essential.
6. Press `Space` to play. The viewer stays at 1/4 preview size to keep the load
   low. The bottom bar shows `preview 1/4`. Press `Space` again to pause.
7. Click the amber **Export ▾** button at top right. Pick **1080p**, **720p** or
   **480p**. Choose a file name and save. Export uses the full picture quality
   and includes your grade, LUT, crop and audio. For a 4K, GIF or 10-bit Master
   export, open **Advanced Export…** or switch to Creator or Cinema Pro.
8. The footer shows `2 picture · 2 audio max` on the timeline and
   `Lightest preview · 2 picture + 2 audio clips · no desqueeze` in the bottom
   bar. It stays visible as a reminder of the Essential budget.

## Recipe 2 — Multi-clip social edit with effects in Creator

![Creator mode with the Social 9:16 workspace, 9:16 crop, Social-safe guides and the Media Pool organizer](../images/03-creator-mode.jpg)

1. Open your project and click **Creator** in the top header. The right rail now
   adds **Effects**. The left rail adds **Titles**.
2. Add your clips and audio. Creator has no 2-clip limit. Use **Import Clips…**
   for video and **Audio** on the left rail for Audio 1–8 or Narration. Click
   **+ Video** or **+ Audio** at the bottom of the timeline to show more lanes.
   To find media in a large shoot folder, click **Scan Folder…** in the
   Media Pool, pick a **Group by** dimension (session, type, rating, lens/aspect,
   color tag or Smart Bin), and click a file name to add it to the timeline.
3. Pick a workspace: **Social 9:16·4:5** sets a 9:16 canvas, a 9:16 crop and
   Social-safe guides. Trim, split, move and delete clips as in Essential.
   Select one clip and click a clip edge or use **Close Gaps** to tidy the
   timeline.
4. To group clips, select two or more clips on the timeline and click **Group**
   in the timeline toolbar. A group chip such as `Group 1 [▶2 · 🖼0 · ↻0]`
   appears. Click the chip to select the group. Click **Ungroup** to remove the
   group. Group and Ungroup are each one undo step.
5. Add titles and pictures. Click **Titles** on the left rail, then click **Add
   Custom Title…**, a title template, **PiP 1…**, or **PiP 2…**. The title or
   picture lands on an overlay track at the playhead.
6. Open **Effects** on the right rail. Change B&W, Grain, Vignette, Blur or
   Chroma key. For shaky handheld footage pick **Stabilization → Standard**
   (or **Strong**); the live preview shows the crop and export bakes the same
   correction. Open **Color** or **LUTs** to grade the picture.
7. Check the **Preview** menu. Creator starts at **1/2** preview. Pick **Full**
   for more detail or **1/4** for a faster edit.
8. Export with the amber **Export ▾** menu. Creator shows all quick targets:
   480p, 720p, 1080p, 4K UHD, GIF and 10-bit Master.
9. Performance warning: more clips, titles, overlays and effects add work. If
   playback stutters, set **Preview to 1/4**, hide overlays you do not need, or
   make the cut in Essential and finish in Creator.

## Recipe 3 — Anamorphic finish and review in Cinema Pro

![Cinema Pro on the 3:2 open-gate workspace with the desqueeze inspector, Clean Feed and Tools](../images/04-cinema-pro-mode.jpg)

1. Open your project and click **Cinema Pro** in the top header. The right rail
   shows **LUTs**, **Anam.**, **Color**, **Effects**, **Crop** and **Export**.
   The top of the Media Pool adds **Kioo Ingest & LAN…**. The timeline toolbar
   adds **Clean Feed** and **Tools**.
2. Pick the **Open Gate 3:2** workspace for full-sensor framing. Shoot or import
   anamorphic footage. Click **Anam.** on the right rail, pick a lens preset, or
   press `D` to toggle 1.6× desqueeze. Change the factor slider for a custom
   stretch. Desqueeze is live and baked into export.
3. Open **Tools** and turn on **Scopes** or **Before/After Wipe**. Pick Histogram,
   EL Zone 3.0, Dual Zebras or Clipping Map from the scope selector. Load a
   reference still with **Reference Wipe → Load Reference Still…** to compare a
   shot.
4. Connect a second display for review. Click **Clean Feed** in the timeline
   toolbar. Nuru opens a borderless full-screen 10-bit Metal picture on Display 2.
   Click **Clean Feed** again to close it. If you unplug Display 2, Clean Feed
   closes and the picture returns to the main window. Open the **Color**
   inspector to click **Detach Scopes Window** or **Detach Media Pool Window**
   when you want either panel in its own window.
5. Record a voiceover. Click **Audio** on the left rail. Click **Record VO
   (3-2-1)**. After the 3-2-1 countdown, speak into your microphone. Watch the
   level bar; the red **CLIP** label warns when the input is too hot. Click
   **Stop VO**. The take lands on Narration at the playhead. Keep headphones
   connected to hear monitoring; Nuru mutes the monitor when it does not detect
   headphones.
6. Finish the cut with the **Tools** menu: **Freeze Frame at Playhead** puts a
   2 s still on V2, **Reverse Clip** reverses only the selected clip's trimmed
   range in place with ffmpeg,
   **Speed Ramp** applies 0.5× → 1× → 2× to the selected video clip, and
   **Auto-Duck Music Under Narration** lowers Audio 1–8 under speech. Select an
   audio clip in the **Audio** sidebar to adjust **Low / Mid / High** EQ and
   **Voice Isolation**. Turn on **Normalize to −14 LUFS** in the **Export**
   inspector for loudness-matched export.
7. Open **Kioo Ingest & LAN…** to load a Kioo session or receive one over the
   local network. Use **Local AI…** in the right-rail gear menu for captions,
   the assistant and the command bus.
8. Check the **Preview** menu. Cinema Pro starts at **Full** quality. For a
   smoother edit on 4K or 6K footage, pick **1/2** or **1/4**. Export still
   renders full quality.
9. Export from **Export ▾**. Use **10-bit Master** for HEVC 10-bit MOV, or
   **Advanced Export…** for ProRes 422, H.264, GIF and other formats.

## Recipe 4 — Kioo shoot-to-edit handoff

1. **On set:** mark good takes `CIRCLE`, rejects `NG`, grab a clean-feed still
   and record backup audio in Kioo.
2. **Ingest:** drop the Kioo session folder or JSON (`kioo_session_v1.json` or
   `KIOO_takes_*.json`) onto the Nuru window, or open **Tools → Kioo Session &
   LAN Handoff…**. Check `CIRCLE`/`KEEP`/`NG` badges, lens squeeze, LUT names and
   photo cull counts.
3. **Rough cut:** click **Build Rough Cut**. `CIRCLE` takes land in chronological
   order as one undoable edit with LUT opacity, canvas and desqueeze applied.
   `NG` takes stay out. Include `KEEP` takes or B-Cam when the sheet offers it.
4. **Finish:** grade with the Metal LUT, check anamorphic desqueeze, sync the
   backup WAV with **Clap Sync with Audio…**, and trim or split.
5. **Relink:** click **Relink Proxies → S5II Originals…**, choose the originals
   folder, and confirm the paths. Timeline positions, trims, speed, look and
   desqueeze stay unchanged.
6. **Export:** use **10-bit Master** or **Advanced Export…**. The grade,
   desqueeze, titles and audio mix are baked into the file.
7. **Wireless drop:** open **LAN Handoff**, enable **LAN Receiver (`_nuru._tcp`)**
   (off by default), and pair Kioo with the shown IP, port `49200` and 6-digit
   token. Kioo can then post a session, list LUTs and pull a clean graded
   reference PNG.

## Recipe 5 — 249-photo cull, grade and carousel delivery

![Photo Studio on the real 249-photo folder with wipe split, 4:5 crop, Dual Zebras, EXIF card and delivery buttons](../images/05-photo-studio.jpg)

1. Open **Photo Studio** from the workspace switcher (`Photo`) or **Workspace →
   Photo Studio…**. Click **Choose Folder…** and pick the shoot's `Photos`
   folder. Nuru skips APFS dual-view clones and starts `_Outtakes` as Outtake.
2. Cull quickly: click a thumbnail and press `P` (Pick), `K` (Keep), `X`
   (Reject) or `U` (Unrated). Use `←` / `→` to move. Use **Compare** to see the
   selected photo beside the next one, or the **Filter** menu to show `Picks`,
   `Unrated`, `Rejected` or `Outtakes`.
3. Select a keeper. Adjust **Look & Grade**: Temperature, Tint, Exposure,
   Shadows, Highlights, Contrast, Saturation, LUT and LUT strength. Turn on
   **Before/After** (`B`) and drag the centre line, or scroll over the preview, to check the raw | graded split; double-click the line to centre it. Scroll normally to zoom the photo, pinch to zoom, drag to pan and double-click to reset.
   Use **Framing** for `3:2`, `4:5`, `1:1` or `9:16`, rotate, straighten, or add
   a **Paper border**.
4. Check the **Scopes**: Dual Zebras shows shadow and highlight coverage with a
   fixed legend; switch to Histogram, EL Zone 3.0, Clipping Map, Waveform, Parade
   or Vectorscope. Flip **Pre-LUT source** to see the ungraded frame.
5. Click **Audit EXIF** to flag stuck white balance, slow shutter, high ISO
   stopped down, or non-3:2 frames. Use **Auto WB** when a photo has a colour
   cast.
6. Click **Copy Look**, then **Apply to Picks** to paint the grade on every
   Circle/Keep photo. Crop, straighten and border stay per-photo.
7. In **Deliver**, choose the output folder, then click **Batch Export** (JPEG,
   HEIF or PNG), **Carousels 4:5·1:1·9:16·3:2** (one JPEG per aspect), **Export
   .cube** (`#LUMIXPHOTOSTYLE NAT`), or **Clone Album (APFS)** for a zero-copy
   rated album.
8. For Kioo, click **Kioo Export** to write `photo_culls` and `look_recipes` into
   `kioo_session_v1.json`. **Kioo Import…** on the other Mac brings ratings and
   recipes back.

## Recipe 6 — Vertical Reels / Shorts / TikTok cut

1. Click **Social 9:16·4:5** in the workspace switcher. Nuru sets a 1080×1920
   canvas, a 9:16 crop and Social-safe guides. Use Creator or Cinema Pro if you
   need more than 2 picture clips or effects.
2. Import your clips. They are fitted and cropped to the vertical frame; nothing
   is stretched.
3. Open **Crop** to check the readout `9:16 · Reels · Shorts · TikTok · …` and
   adjust framing with the crop chips. Press `G` to cycle guides: Off → Thirds →
   Social safe.
4. Add a title with **Templates → Add Custom Title…**, or a logo with **PiP 1…**.
5. Grade in **Color** or **LUTs**. Use **Effects** for grain, vignette or blur.
6. Play from start to end (`Space`) and check the safe area. Export with
   **Export ▾ → 1080p** for a quick H.264 MP4, or **Advanced Export…** for 4K
   UHD or 10-bit Master.

## Recipe 7 — Audio cleanup, voiceover and loudness

1. Open the **Audio** sidebar. Add music to **Audio 1…** and any backup audio
   with **Add Audio → Audio 2–8**.
2. Click **Record VO (3-2-1)**. Speak after the countdown. Watch the Peak/RMS bar
   and stop before the red **CLIP** warning. Click **Stop VO**; the take lands on
   **Narration** at the playhead. Keep headphones connected.
3. Select a voice clip and raise **High** slightly, or turn on **Voice
   Isolation** for a 90 Hz high-pass and +4 dB presence lift at 2.8 kHz.
4. Turn on **Auto-Duck Music Under Narration**. Music tracks drop by 8 dB while
   the narration speaks; camera audio stays unchanged.
5. Right-click a clip with a lip-sync clap and choose **Clap Sync with Audio…**.
   Nuru decodes both to 8 kHz mono, finds the offset with `nuru-core` and places
   the backup on Audio 1.
6. Turn on **Normalize to −14 LUFS** in the **Export** inspector, then export
   with **10-bit Master** or an MP4 preset.

## Recipe 8 — Second-display review with scopes

1. Connect an external display (or iPad Sidecar). In Cinema Pro, click **Clean
   Feed** in the timeline toolbar. The picture opens borderless on Display 2
   while the controls stay on the main display.
2. In **Color**, click **Detach Scopes Window** to move the scopes to their own
   window. Click **Detach Media Pool Window** to keep the organizer visible
   beside it.
3. Turn on **Scopes** and choose Histogram, EL Zone 3.0, Dual Zebras or Clipping
   Map. Use **Before/After Wipe** or **Reference Wipe** against a Kioo still.
4. Play, scrub and grade. Clean Feed, scopes and the Media Pool update live.
5. If Display 2 is unplugged, Clean Feed closes and the picture returns to the
   main window. Close utility windows from their own Close button.

For a quick mode checklist, use the table in [Quick-Start](01_quickstart.md).
