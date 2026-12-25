# 6. Experience modes and step-by-step tutorials

Nuru has three experience modes: **Essential**, **Creator**, and **Cinema Pro**.
They change the tools you see and the load on your Mac. They do not delete your
project. Switch modes in the top header, next to the workspace buttons.

## Which mode should I use?

| Mode | Best for | Picture tools | Audio, titles and extras | Default preview | Performance warning |
|---|---|---|---|---|---|
| **Essential** | Fast cuts, colour grades, LUTs, crop and export on any Mac | Colour grade, LUT Library, crop and guides; **no desqueeze** | Up to **2 picture clips** and **2 separate audio clips**; basic cut tools; export 1080p, 720p or 480p | **1/4** (fixed) | Lightest mode. Fewer tools and a small preview keep editing fast. Export still renders full quality and can take longer for long or 4K films. |
| **Creator** | YouTube, social videos and multi-clip edits | Colour grade, LUTs, Effects, crop and guides; **no desqueeze** | More clips and tracks, titles, PiP, templates, group/ungroup, audio tracks, voiceover, FFmpeg formats | **1/2** (you can change it) | Balanced. More clips, overlays and effects use more CPU and GPU. Long projects and 4K effects can slow playback and export. |
| **Cinema Pro** | Anamorphic footage, finishing and review on a second display | Everything in Creator plus **Anam. desqueeze**, scopes, before/after wipe and reference wipe | Clean Feed, Kioo Session and LAN, Local AI, Clap Sync and every track and export tool | **Full** (you can change it) | Most complete and most demanding. Full preview, scopes, Clean Feed, 4K overlays and heavy effects can lower frame rate and lengthen export. Lower Preview or switch mode if playback stutters. |

Hover the pointer over a mode button to read its performance warning. The same
warning stays in the bottom Details bar, so you always know the cost of the mode
you use.

## What Essential changes

- **Two picture clips maximum.** Video clips, still images and titles on the
  picture lanes count toward the limit of 2. A third picture clip is refused.
- **Two separate audio clips maximum.** Audio 1–4 and Narration clips count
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
- **Quick Export is shorter.** The top-right Export menu shows 1080p, 720p and
  480p first. Advanced Export… still opens the full export sheet.

## Switch modes safely

1. Click **Essential**, **Creator**, or **Cinema Pro** in the top header.
2. Read the status line. It reports `Mode: Creator` (or the mode you picked).
3. If you pick Essential while the project has more than 2 picture clips or more
   than 2 separate audio clips, Nuru **does not** cut the project. It refuses
   the switch, stays in the current mode, and shows: `This project exceeds the
   Essential limit. Use Creator or Cinema Pro.`
4. To work in Essential, use a new project or first delete clips until the
   project has at most 2 picture clips and 2 separate audio clips.
5. Nuru remembers the mode with the workspace layout. A saved session with a
   large project also falls back to Creator when Essential cannot hold it.

## Tutorial 1 — Fast cut, grade and export in Essential

![Essential mode with two video clips, music and narration on the timeline](../images/01-essential-mode.png)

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
   white balance sliders. Click **A/B Bypass** or press `B` to compare with the
   raw picture. Click **LUTs** to apply a LUT and set LUT Mix. Click **Crop** to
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

## Tutorial 2 — Multi-clip edit with effects in Creator

![Creator mode with three video clips, music and narration on the timeline](../images/02-creator-mode.png)

1. Open your project and click **Creator** in the top header. The right rail
   now adds **Effects**. The left rail adds **Templates**.
2. Add your clips and audio. Creator has no 2-clip limit. Use **Import Clips…**
   for video and **Audio** on the left rail for Audio 1–4 or Narration. Click
   **+ Video** or **+ Audio** at the bottom of the timeline to show more lanes.
   To find media in a large shoot folder, click **Scan Shoot Folder…** in the
   Media Pool, pick a **Group by** dimension (session, type, rating, lens/aspect,
   color tag or Smart Bin), and click a file name to add it to the timeline.
3. Trim, split, move and delete clips as in Essential. Select one clip and click
   a clip edge or use **Close Gaps** to tidy the timeline.
4. To group clips, select two or more clips on the timeline and click **Group**
   in the timeline toolbar. A group chip such as `Group 1 [▶2 · 🖼0 · ↻0]` appears.
   Click the chip to select the group. Click **Ungroup** to remove the group.
   Group and Ungroup are each one undo step.
5. Add titles and pictures. Click **Templates** on the left rail, then click
   **Add Custom Title…**, a title template, **PiP 1…**, or **PiP 2…**. The title
   or picture lands on an overlay track at the playhead.
6. Open **Effects** on the right rail. Change B&W, Grain, Vignette or Blur.
   Open **Color** or **LUTs** to grade the picture.
7. Check the **Preview** menu. Creator starts at **1/2** preview. Pick **Full**
   for more detail or **1/4** for a faster edit.
8. Export with the amber **Export ▾** menu. Creator shows all quick targets:
   480p, 720p, 1080p, 4K UHD, GIF and 10-bit Master.
9. Performance warning: more clips, titles, overlays and effects add work. If
   playback stutters, set **Preview to 1/4**, hide overlays you do not need, or
   make the cut in Essential and finish in Creator.

## Tutorial 3 — Anamorphic finish and review in Cinema Pro

![Cinema Pro mode with all tools, Anam. desqueeze and Clean Feed visible](../images/03-cinema-pro-mode.png)

1. Open your project and click **Cinema Pro** in the top header. The right rail
   shows **LUTs**, **Anam.**, **Color**, **Effects**, **Crop** and **Export**.
   The top of the Media Pool adds **Kioo Ingest & LAN…**. The timeline toolbar
   adds **Clean Feed**.
2. Shoot or import anamorphic footage. Click **Anam.** on the right rail, pick a
   lens preset, or press `D` to toggle 1.6× desqueeze. Change the factor slider
   for a custom stretch. Desqueeze is live and is baked into export.
3. For scopes and wipe tools, select a clip, open the **Tools** menu in the
   Effect row, and turn on **Scopes** or **Before/After Wipe**. Load a reference
   still with **Reference Wipe → Load Reference Still…** to compare a shot.
4. Connect a second display for review. Click **Clean Feed** in the timeline
   toolbar. Nuru opens a borderless full-screen 10-bit Metal picture on Display 2.
   Click **Clean Feed** again to close it. If you unplug Display 2, Clean Feed
   closes and the picture returns to the main window. Open the **Color**
   inspector to click **Detach Scopes Window** or **Detach Media Pool Window**
   when you want either panel in its own window.
5. Record a voiceover. Click **Audio** on the left rail. Click
   **Record VO (3-2-1)**. After the 3-2-1 countdown, speak into your microphone.
   Watch the level bar; the red **CLIP** label warns when the input is too hot.
   Click **Stop VO**. The take lands on Narration at the playhead. Keep
   headphones connected to hear monitoring; Nuru mutes the monitor when it does
   not detect headphones.
5a. Finish the cut with the **Tools** menu: **Freeze Frame at Playhead** puts a
   2 s still on V2, **Reverse Clip** makes a reversed source file with ffmpeg,
   **Speed Ramp** applies 0.5× → 1× → 2× to the selected video clip, and
   **Auto-Duck Music Under Narration** lowers Audio 1–4 under speech. Select an
   audio clip in the **Audio** sidebar to adjust **Low / Mid / High** EQ and
   **Voice Isolation**. Turn on **Normalize to −14 LUFS** in the **Export**
   inspector for loudness-matched export.
6. Open **Kioo Ingest & LAN…** to load a Kioo session or receive one over the
   local network. Use **Local AI…** in the right-rail gear menu for captions,
   the assistant and the command bus.
7. Check the **Preview** menu. Cinema Pro starts at **Full** quality. For a
   smoother edit on 4K or 6K footage, pick **1/2** or **1/4**. Export still
   renders full quality.
8. Export from the amber **Export ▾** menu. Use **10-bit Master** for HEVC
   10-bit MOV, or **Advanced Export…** for ProRes 422, H.264, GIF and other
   formats.
9. Performance warning: Cinema Pro shows every tool and starts at full preview.
   Full preview, scopes, Reference Wipe, Clean Feed on a second display, many
   overlays and 4K effects use the most CPU, GPU and memory. If playback drops
   frames, lower **Preview**, turn off Scopes or Clean Feed, or switch to Creator
   for the rough cut and return to Cinema Pro for the final grade and export.

## Quick mode checklist

| I want to… | Use |
|---|---|
| Cut 1–2 clips, grade, add a LUT, crop and export 1080p fast | **Essential** |
| Make a multi-clip social or YouTube video with effects and titles | **Creator** |
| Desqueeze anamorphic footage, check scopes, detach Scopes/Media Pool windows, use Clean Feed, record a voiceover, export 10-bit Master | **Cinema Pro** |
| Sort a shoot folder by session/rating/tags, rename, clone by group | **Media Pool organizer** (sidebar in Creator/Cinema Pro; detached window in Cinema Pro) |
| Edit on a busy Mac or keep the fan quiet | **Essential** with 2 picture and 2 audio clips |
| Get more detail in the viewer | Switch to **Creator** or **Cinema Pro** and set Preview to Full |

## Measured check

On a short 960×540 test project with 2 video clips, 1 music clip and 1 narration
clip, the rebuilt app used about **16 % CPU in Essential** and about **40 % CPU in
Creator** while playing, with about **135 MB memory** and **0 dropped frames**.
The exact numbers depend on your Mac, footage resolution and frame rate. Use
these numbers as a relative guide: the Essential fast path lowers playback load,
and 4K media still needs a faster Mac or a lower preview size.
