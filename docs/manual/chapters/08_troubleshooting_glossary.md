# 8 · Troubleshooting & Glossary

## 8.1 Troubleshooting

| Problem | Fix |
| --- | --- |
| App does not build or open | Use macOS on Apple Silicon with Xcode 16+ and Rust 1.92+. Run `./scripts/build-rust-macos.sh`, then `./scripts/package-app.sh`. The app is ad-hoc signed, not notarised; if Gatekeeper blocks it, right-click the app and choose **Open**. |
| Playback stutters or drops frames | Lower **Preview** to 1/2 or 1/4, switch to **Creator** or **Essential**, hide unused overlay tracks, close **Clean Feed**, or turn off **Scopes**. The bottom Details bar shows dropped frames and frame time. |
| Essential switch is refused | The message `This project exceeds the Essential limit. Use Creator or Cinema Pro.` means the project has more than 2 picture clips or more than 2 separate audio clips. Do not cut the project: use a new project or delete clips until it fits. |
| The viewer stays black in Warm Paper Light | By design. The Viewer stage is always **Film Black** so exposure and colour judgement stay accurate; only the interface turns paper-light. |
| LUT Library is empty | Run `./scripts/fetch-luts.sh`, then click **Reload Library** in **LUTs**. LUMIX Lab Top 10 is not bundled (Panasonic publishes no files). Use **Load LUT…** for any `.cube` or `.lut` you own. |
| Export fails or has no sound | Exports write a `.part` file first and rename only on success, so a failed export never leaves a broken final file. Check disk space, close other heavy apps, and check that no audio voice is muted — if every voice is muted, export is silent by design. AVI, MKV, GIF, FLAC, Opus and Reverse Clip need `ffmpeg` on PATH (`brew install ffmpeg`). |
| Media files are offline | When a project opens with missing files, use **Relink Missing Media… → Relink Folder…** and pick the folder that holds them (subfolders are searched by name). **Save Copy with Media…** gathers project and media in one place. |
| Kioo session does not load | Use `kioo_session_v1.json` or `KIOO_takes_*.json`, drop the folder or JSON onto the window, or open **Tools → Kioo Session & LAN Handoff…**. For LAN, switch on **Enable LAN Receiver (`_nuru._tcp`)** (off by default), keep Kioo and the Mac on the same network, and use the shown IP, port `49200` and 6-digit token. |
| Clean Feed does not open | Clean Feed needs a second display. Connect an external monitor, TV or iPad Sidecar, then click **Clean Feed**. If Display 2 is unplugged, Clean Feed closes by design. |
| Voiceover has no sound or will not record | Allow microphone access for Nuru in **System Settings → Privacy & Security → Microphone**. Connect headphones to hear monitoring; Nuru mutes the speaker monitor when it does not detect headphones. Check the peak/RMS bar and the red **CLIP** warning. |
| Photo Studio shows fewer files than Finder | APFS dual views (`By_Time` + `By_Person_and_Group`) share the same name and size; Nuru keeps the `By_Time` copy and skips the clone. The footer shows both counts, for example `Scanned 249 unique photos · 484 files on disk · 235 APFS clones skipped`. Original files are never changed. |
| Photo Studio exports are large or slow | Full-resolution PNG is the largest (about 23 MB for a 6000×4000 photo); HEIF is about 2.6 MB. Carousels cap the long edge at 1440 px. Double exposure blends on the CPU at up to 3000 px; previews with straighten or crop can be slightly smaller than the 1200 px working edge. |
| `--cmd` says Nuru is not running | Switch on **Tools → Local AI… → Let local tools control Nuru** first. The socket is `~/Library/Application Support/Nuru/nuru.sock` with permissions `0600`, local only. An app started with a different `CFFIXED_USER_HOME` uses that home's socket. |
| Manual HTML/PDF build fails | Install Google Chrome (or Chromium/Edge) for the PDF step and run `python3 docs/manual/scripts/build_manual.py`. Missing screenshots fail the build; run the capture script first. `--html-only` skips the PDF. |
| Screenshot script fails | Build the app first (`./scripts/package-app.sh`), grant **Screen Recording** permission to your terminal in **System Settings → Privacy & Security → Screen Recording**, and keep the Nuru window frontmost. Use `--only <shot>` to recapture one shot. Your Nuru preferences are exported before the run and restored at the end. |
| Interface font looks like the system font | Archivo, JetBrains Mono and Permanent Marker are optional fonts. Install them in Font Book to match the Contact-Sheet look; Nuru falls back to system fonts when they are missing. |
| A mode tool is missing | Check the tier. Essential hides desqueeze, effects, scopes, wipe, Clean Feed, organizer and audio polish; Creator adds effects, titles, groups, organizer and audio polish but no desqueeze or pro monitoring; Cinema Pro shows every tool. Effects and the reference wipe active before a switch to Essential stay saved and return in Creator or Cinema Pro. |

## 8.2 Glossary

| Term | Meaning |
| --- | --- |
| **A/B Split Line** | Shows the raw decoded picture on the left and the graded picture on the right, with a draggable centre line (`B` / `⌥B`). Double-click the line to centre it. |
| **APFS clone** | A zero-copy file copy via `clonefile(2)` on APFS. It takes almost no extra disk space; Nuru uses it for album and Dual Views export. |
| **Circle / Keep / NG / Outtake** | Kioo ratings: Circle = pick, Keep = good alternate, NG = reject, Outtake = unwanted take. Nuru stores the same ratings on photos and videos. |
| **Clap Sync** | Finds the offset between camera audio and a backup recording by cross-correlating 8 kHz mono audio, then places the backup on Audio 1. |
| **Clean Feed** | Borderless full-screen 10-bit Metal output on Display 2, with UI hidden. |
| **Clipping Map** | Per-cell overlay of clipped shadow (blue) and highlight (red) areas. |
| **Command bus** | Opt-in local Unix socket (`0600`) that accepts one JSON command per line; also used by `nuru --cmd` and the capture script. |
| **Contact-Sheet design tokens** | Shared `docs/design/design-tokens.json` colours, type and spacing used by Nuru and Kioo. |
| **`.cube`** | Standard 3D LUT file (Nuru uses 33³ LUTs; `#LUMIXPHOTOSTYLE NAT` export bakes a grade into one). |
| **Dual Zebras** | Two clipping checks at once: shadow (<5 %) and highlight (>95 %) coverage plus a cell map and legend. |
| **EL Zone 3.0** | Stop-based exposure display: 13 zones from −6 to +6 stops around 18 % grey. |
| **Film-Black stage** | Fixed dark viewer background (`#11100F`) used in both themes. |
| **Gray-World Auto-WB** | White-balance estimate that assumes the average scene colour is neutral grey and solves WB gains from channel means. |
| **HEVC Main 10** | 10-bit H.265 video, Nuru's default 10-bit Master export via VideoToolbox. |
| **Kioo** | The Android field monitor for the S5II (`wakilibaraka/kioo-lumix-monitor`). Nuru exchanges data files only with Kioo. |
| **LUFS** | Loudness Units relative to Full Scale. Nuru can normalise export to −14 LUFS (ITU-R BS.1770-style gated measure). |
| **LUT Mix** | Strength of the loaded LUT (0…1). |
| **`.pfilm`** | Nuru's plain-JSON project file (tracks, clips, grades, looks, groups, captions). |
| **Paper border** | Warm paper mat with a caption line (file, camera, lens, exposure) around a Photo Studio export. |
| **Pencil Points Rule** | Grease-Pencil Red is reserved for errors, alerts, REC and the active pointer. |
| **`.RW2` / RAW preview** | RAW files show their embedded JPEG through `core-rs/src/stills.rs`; the original is never changed. |
| **Pre/Post-LUT** | Scope reads the ungraded raw frame (Pre) or the graded/LUT frame (Post). |
| **ProRes 422** | Apple 10-bit 4:2:2 editing codec; Nuru exports it with 32-bit float PCM audio. |
| **RGB Parade** | Red, green and blue traces side by side for channel balance. |
| **Skin-tone I-line** | Yellow reference line on the Vectorscope for skin-tone hue, with a reference box. |
| **Sticky Edges** | Clip drag snapping that holds an edge until the drag passes a small threshold. |
| **V-Log** | Panasonic log Photo Style that needs a conversion LUT for normal viewing. |
| **Vectorscope** | Colour hue/saturation cloud display for grade and skin-tone checks. |
| **Waveform** | Signal-level trace per image column for exposure checks. |
| **x420 10-bit** | 10-bit 4:2:0 biplanar Y'CbCr pixel format requested from AVFoundation. |
| **16:9 / 9:16 / 4:5** | Delivery framing presets set by workspaces and crop chips. |
| **Outtake** | Auto-rating for files under a `_Outtakes` folder, or a manual `O` rating. |

## 8.3 Known limits (honest notes)

- Nuru is ad-hoc signed for local use, not notarised.
- On Apple M3, the 15-minute 4K S5II soak in Essential kept playback at
  **4.95–6.90 % CPU** (median **5.94 %**) with **0 dropped frames** and
  **214.6 MB** peak memory; idle CPU was **0.0 %** and 4K export ran at
  **2.23× realtime**. An earlier run with the window frontmost recorded
  4.94–6.93 % in 14 of 15 samples and one **10.85 %** sample while macOS
  compiled in the background (`ANECompilerService`). Short spikes can occur at
  look switches, during autosave at pause, or under external system load.
- Photo Studio double-exposure blends on the CPU and caps the working image at
  3000 px on the long edge. Move it to Metal if 24 MP double-exposure exports are
  needed.
- Photo Studio **Compare** shows raw previews only and compares with the next
  photo in the active filter; use the A/B split line for raw vs graded. Preview zoom/pan is inspection only and does not affect export.
- Paper border adds a mat, so a framed export's outer aspect differs slightly
  from the crop chip. Keep the border off for exact carousel aspects.
- Kioo cull rows carry `file` and `rating`; colour tags are reserved in the
  schema but not written by Nuru yet.
- The EXIF audit rules are covered by synthetic tests; on the 2026-12-19 corpus
  only `slow_shutter` triggered (9 files).
- Export skips empty timeline gaps rather than padding them with black. Clips of
  different sizes are letterboxed or pillarboxed inside the project canvas.
- Crop is a centred aspect crop (presets). Freehand crop edges and move/zoom
  inside the crop come later.
- The player requests `x420` (10-bit 4:2:0 biplanar). VideoToolbox resamples
  4:2:2 chroma to 4:2:0 instead of keeping 4:2:2; the data stays 10-bit.
- Desqueeze uses Full Frame coverage, Stretch Width and no extra vignette crop or
  delivery-aspect crop in the viewer.
- Nuru does not bundle speech or chat models. Local AI needs whisper.cpp and/or
  llama.cpp installed by you; the assistant has no frame vision.
- If every audio voice is muted, export is silent instead of falling back to
  camera audio.
- S5II Wi-Fi live view (Kioo) is video only with no embedded audio.
- The capture script and manual build need macOS, the built app, real media for
  screenshots, and Screen Recording permission for the terminal. Measured
  numbers in this manual were taken on an Apple M3 with the 2026-12-19 S5II
  corpus; your times depend on your Mac and media.
- A live second-display review, anamorphic lens profiles and human taste checks
  need your hardware and eyes.

## 8.4 Manual build and screenshot automation

The manual follows the Living-doc rule: every user-facing slice updates its
chapter and rebuilds the book in the same commit. The in-app **Help → Nuru Quick
Guide** mirrors the quick-start material and this version (v2.2).

### Rebuild the book

Needs Python 3 and Google Chrome (or Chromium / Edge) for the PDF step:

```bash
python3 docs/manual/scripts/build_manual.py
python3 docs/manual/scripts/build_manual.py --html-only   # skip the PDF
```

Output:

- `docs/manual/build/Nuru-User-Manual-v2.html` — single-file HTML edition with all
  seven screenshots embedded as data URIs.
- `docs/manual/build/Nuru-User-Manual-v2.pdf` — printable Contact-Sheet A4 PDF,
  stamped with version v2.2, source commit and build date.

The builder merges `docs/manual/chapters/*.md` in filename order, turns `.md`
links into chapter anchors, fails on missing images, and renders the PDF with
headless Chrome. Chapter titles follow Kioo's 8-chapter order.

### Recapture screenshots

Needs the built app (`./scripts/package-app.sh`) and the real S5II shoot folder
(default `/Users/baraka/Pictures/Lumix S5II/2026-12-19`):

```bash
python3 docs/manual/scripts/capture_screenshots.py
python3 docs/manual/scripts/capture_screenshots.py --only 05-photo-studio,07-photo-studio-warm-paper
python3 docs/manual/scripts/capture_screenshots.py --media "/path/to/Shoot"
```

What the script does:

1. Exports your `baraka.nuru.id` preferences and imports them back at the end, so
   your theme, workspace, mode and keymap are not changed.
2. Starts `Nuru.app` in a short `/tmp/nuru-manual-home/...` home with the local
   command bus on, so the app writes its session, LUT and photo store files only
   there. Real media is opened read-only.
3. Drives the app through `--cmd` (`ui.state`, `theme.set`, `workspace.set`,
   `mode.set`, `organizer.scan`, `photo.*`) and captures seven JPEGs into
   `docs/manual/images/`:

| File | Shows |
| --- | --- |
| `01-quickstart-darkroom.jpg` | Main window, YouTube 16:9, Creator, Darkroom Film, Media Pool organizer, real S5II clip |
| `02-essential-mode.jpg` | Essential mode with limited right rail and 2 + 2 budget |
| `03-creator-mode.jpg` | Creator mode, Social 9:16 workspace, 9:16 crop and Social-safe guides |
| `04-cinema-pro-mode.jpg` | Cinema Pro, Open Gate 3:2, desqueeze inspector, Clean Feed and Tools |
| `05-photo-studio.jpg` | Photo Studio sheet on 249 real photos, wipe, 4:5 crop, Dual Zebras |
| `06-warm-paper-light.jpg` | The main window in Warm Paper Light |
| `07-photo-studio-warm-paper.jpg` | Photo Studio in Warm Paper Light |

Useful flags: `--app`, `--media`, `--video`, `--photos`, `--photo`, `--out`,
`--only`. The script captures the Nuru window with `screencapture -l`, converts
it to a 1600 px JPEG with `sips`, and stops the app. macOS asks for **Screen
Recording** permission for your terminal the first time; the capture fails with a
clear message if permission is missing. The first time the app starts in the
isolated home it needs no user data; its photo store is empty, so Photo Studio
scans the real folder fresh.

## 8.5 Licence and credits

Nuru is free software under **GPL-3.0-or-later**. It is based on **Phosphor
Film** by **Dennis Walter Godowsky (The-Cate-Tech)**; original copyright © 2026
Dennis Walter Godowsky. Nuru is an independent macOS port and is not affiliated
with or endorsed by Cate-Tech. Kioo is a separate clean-room project; Nuru and
Kioo exchange data files only and share no GPL code with Kioo. The Help → About
Nuru panel shows the same credits.
