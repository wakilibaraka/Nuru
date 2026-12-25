// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: Help → Nuru Quick Guide window, and the About Nuru GPL credits panel.

import SwiftUI

struct QuickGuideView: View {
    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text("Nuru Quick Guide")
                    .font(.title2.bold())
                Text("Nuru is a native macOS video editor for Lumix S5II / S5IIX footage. Version 0.8 (Phases 1–8: Contact-Sheet themes, Clipchamp-inspired modular shell, 4 workspaces, 3 experience modes, Quick Export dropdown, 5 keyboard shortcut presets, Kioo handoff, Metal export, Local AI).")
                    .foregroundStyle(.secondary)

                Divider()

                Group {
                    Text("Add clips and play the timeline").font(.headline)
                    Text("1. Click Add Clip… (⌘O) or drag one or more .MOV / .MP4 files onto the window. Clips land on the timeline in order.")
                    Text("2. Click Play or press Space. Audio plays in sync; M mutes. At the end playback pauses and moves the playhead back to the start.")
                    Text("3. Click a clip bar to select it. Double-click or Rename… gives it a new name.")
                    Text("4. Cut: Split (S), Trim In (Q), Trim Out (W), Delete (⌫). Drag the white handles at a selected clip's edges to trim the head or tail. Drag a clip bar sideways to move it; it snaps to edges, never overlaps and reorders past a neighbour.")
                    Text("5. Copy (⌘C) copies the selected clip; Paste (⌘V) places it at the playhead and pushes later clips right. Undo (⌘Z) and Redo (⇧⌘Z) restore edits.")
                    Text("6. ← / → step one frame; Home / End jump to start / end.")
                    Text("7. Shift-drag on the timeline selects an orange range. Range buttons copy, cut, ripple-delete, slow (0.5×) or fast (2.0×) the selection. Clip bars show cached thumbnails and speed badges.")
                }

                Divider()

                Group {
                    Text("Session safety and files").font(.headline)
                    Text("Nuru autosaves with the core crash-safe session (locked copy in ~/Library/Application Support/Nuru/recovery) plus a viewer snapshot (grade, LUT, desqueeze, crop, playhead) 0.7 s after changes and on quit. After a force-quit the next launch recovers the exact .pfilm state and shows “Restored last session”. A normal quit removes the core copy.")
                    Text("File menu: New Project (⌘N), Open Project… (⇧⌘O), Save (⌘S), Save As… (⇧⌘S) for .pfilm files.")
                }

                Divider()

                Group {
                    Text("LUT Library and grade").font(.headline)
                    Text("LUT Library lists free LUTs in ~/Library/Application Support/Nuru/luts, grouped by category (LUMIX V-Log, LUMIX Photo Styles, Cinematic, Film stocks, …). Run scripts/fetch-luts.sh once to install 133 LUTs. Load LUT… opens any .cube or .lut file.")
                    Text("Sliders: White Balance (temp, tint), Exposure in EV, Shadows, Highlights, Contrast, Saturation, LUT Mix. A/B Bypass (B) shows the raw picture. Reset Grade returns to neutral and keeps the LUT.")
                }

                Divider()

                Group {
                    Text("Crop, aspect info and guides").font(.headline)
                    Text("Crop menu: Off, 16:9 (YouTube/TV), 9:16 (Reels/Shorts/TikTok), 1:1 (square post), 4:5 (portrait post), 4:3 (classic), 2.39:1 (scope), 2.76:1 (ultra). The grade bar shows the crop and output size, e.g. 9:16 · Reels · Shorts · TikTok · 1440×2560.")
                    Text("Guides (G): Off → Thirds → Social safe (dashed 90 % safe area). Guides follow crop, desqueeze and window size.")
                }

                Divider()

                Group {
                    Text("Anamorphic desqueeze").font(.headline)
                    Text("Desqueeze row: pick a preset (Sirui lenses and 1.25×–2.00× quick factors) or drag the 1.00×–3.00× slider. D toggles 1.6× (Sirui Venus). No pixels are re-encoded; desqueeze is applied before crop.")
                }

                Divider()

                Group {
                    Text("Audio tracks, speed and Clap Sync").font(.headline)
                    Text("Audio menu: add a backup recording or Kioo audio to Audio 1–4, or a voice-over to Narration, at the playhead. Blue lanes show audio tracks; the purple lane is narration. Right-click an audio lane for volume (50/100/150 %), speed and Remove. The waveform meter next to Mute shows narration level.")
                    Text("Playback goes through AVAudioEngine and AVAudioUnitTimePitch: speed 10 %–800 % preserves pitch. Set speed from a clip's right-click Speed menu or with Slow 0.5× / Fast 2.0× on a timeline range.")
                    Text("Clap Sync: right-click a video clip → Clap Sync with Audio… and choose the backup/Kioo file. Nuru decodes camera and backup to 8 kHz mono, finds the clap offset with nuru-core audiosync, and places the backup on Audio 1 at the aligned time. The status line shows offset in ms and confidence.")
                }

                Divider()

                Group {
                    Text("Titles, PiP, aspect presets and GPU affects").font(.headline)
                    Text("Add Title… opens a CoreText title builder (templates from nuru-core titles.rs, size, bold, box, title card) and places the title on Overlay 1 or 2 at the playhead. Add PiP Image puts a picture on Overlay 1 (bottom-right) or Overlay 2 (top-right). Yellow T and teal PiP bars show overlay clips; right-click one to remove or rename.")
                    Text("Aspect row: one-click 16:9, 9:16 Short, 4:5, 1:1 and Scope 2.39 framing. FX row: B&W, Chroma key, Grain, Vignette and Blur run in the Metal shader. All overlays and effects are visible live and in export.")
                }

                Divider()

                Group {
                    Text("Tools and review").font(.headline)
                    Text("Effect row → Tools: Before/After Wipe and Scopes (waveform, RGB parade, vectorscope) work on the paused frame; Auto-Reframe Subject; Save/Restore Current Look for the selected clip; Project Canvas; Timeline zoom; Recovery Snapshots; Relink Missing Media and Save Copy with Media; Diagnostics; Local AI.")
                    Text("Select a clip to show M (mute) and S (solo) next to volume. Mute and solo are saved in the .pfilm, survive reopen and save, and undo/redo with ⌘Z / ⇧⌘Z.")
                    Text("Relink Missing Media opens automatically when a project has offline files. Choose the folder that holds them (subfolders are searched by name) or save a portable copy with its Media folder.")
                }

                Divider()

                Group {
                    Text("Fast preview").font(.headline)
                    Text("Preview menu: Full / 1/2 / 1/4 scales the viewer drawable only. Export always renders full quality. While paused the viewer stops redrawing after the frame settles, so idle CPU stays low (about 4 % instead of 40 %).")
                }

                Divider()

                Group {
                    Text("Export").font(.headline)
                    Text("Export… (⌘E) saves the timeline through the shared Metal graph: grade, per-clip LUT looks, desqueeze, crop, GPU effects, titles, PiP and captions are baked in. Clips of different sizes fit inside the project canvas with black bars; they are not stretched. nuru-core's export.rs planner picks width/height, bitrate and estimate; tick 1080p/720p/480p for a multi-size batch.")
                    Text("Presets update the format, plan and estimate. If you pick another format by hand, the Preset menu follows it (Custom — … for ffmpeg-only formats, which hide multi-size batch).")
                    Text("Native VideoToolbox formats: MOV · HEVC 10-bit, MP4 · H.264, MOV · ProRes 422 with PCM audio. Exports write to an atomic .part file first. Optional ffmpeg fallback (auto-detected on PATH): AVI, MKV, GIF (480 px, max 20 s), FLAC and Opus audio.")
                }

                Divider()

                Group {
                    Text("Status in this build").font(.headline)
                    Text("Works: zero-copy 10-bit playback, timeline audio with saved per-clip mute/solo, end-of-play rewind, 133-LUT library, 3D LUT/grade, A/B bypass, desqueeze, crop with aspect + social info, guides, multi-clip timeline with trim handles, drag move/reorder, copy/paste, split/trim/delete/rename, undo/redo, autosave/recovery, .pfilm New/Open/Save/Save As, scopes, before/after wipe, relink sheet, per-clip looks in playback and export, preview Full/1/2/1/4, hardware HEVC 10-bit MOV / H.264 MP4 / ProRes 422 + PCM export with audio, atomic .part writes, multi-size batch, optional ffmpeg fallback (AVI/MKV/GIF/FLAC/Opus), Nuru .icns app icon, and Local AI (captions with whisper.cpp / faster-whisper, GGUF assistant with llama.cpp, opt-in 0600 command bus).")
                    Text("Planned: transitions, side panels (left media/projects, right inspector), freehand crop, Kioo import (Phase 7).")
                }

                Divider()

                Group {
                    Text("Themes, modular shell, workspaces & modes (Phase 8)").font(.headline)
                    Text("Themes: Darkroom Film (default) and Warm Paper Light toggle in the top header (or View → Theme). The Viewer stage stays Film Black in both themes so exposure and color judgment stay accurate.")
                    Text("Modular shell: Dual vertical icon rails drive collapsible, resizable Media Pool / Audio / Templates (left) and LUTs / Desqueeze / Color / Effects / Crop / Export (right) sidebars. Drag the hairline dividers to resize; layout persists across launches.")
                    Text("Workspaces: Switch YouTube 16:9, Social 9:16·4:5, Open Gate 3:2, or Photo Studio in one click.")
                    Text("Essential — fastest preview (1/4), basic edits, colour grade and LUTs, crop, and export. Up to 2 picture clips and 2 separate audio clips. No desqueeze, effects, scopes, wipe or Clean Feed. Performance: lightest; best for quick cuts and exports on any Mac.")
                    Text("Creator — balanced preview (1/2, can be changed), more clips and tracks, titles, templates, effects, grouping, grade, crop and export. No desqueeze or pro monitoring. Performance: more tracks and effects can slow playback and export.")
                    Text("Cinema Pro — full preview. All tools: Anam. desqueeze, effects, scopes, wipe, Clean Feed, Kioo, Local AI and voiceover. Performance: full preview and all tools use the most power; lower Preview if playback stutters.")
                    Text("Switching modes never deletes clips. If a project has more than 2 picture or 2 audio clips, Essential refuses the switch and stays in the current mode. Hover a mode button to see its performance warning.")
                    Text("Export Dropdown: Top-right amber Export ▾ menu gives instant 480p, 720p, 1080p, 4K UHD, GIF, and 10-bit Master targets plus Advanced Export…. Essential lists 1080p, 720p and 480p first. The floating corner pill on the Viewer switches framing, Open-Gate, desqueeze, guides, and preview quality (Essential locks framing to crop and guides and preview to 1/4).")
                }

                Divider()

                Group {
                    Text("Keys — 5 selectable presets").font(.headline)
                    Text("Press ? (or Help → Keyboard Shortcuts…) to open the searchable cheat sheet, switch between DaVinci Resolve (default), Final Cut Pro, Premiere Pro, CapCut, and Custom, or click any keycap to assign a custom override.")
                    Text("DaVinci Resolve defaults: Space Play/Pause · J/K/L Shuttle · ←/→ Frame step · ⇧←/⇧→ ±5 s · I/O Mark In/Out · ⌘B/B Split · ⌫ Ripple Delete · ⌥⌘G Group · M Marker · ⇧M Mute · ⌥B A/B Bypass · D Desqueeze 1.6× · ⇧⌘E/⌘E Export.")
                    Text("Tools → Local AI…  Captions, assistant, command bus (off by default)")
                }

                Divider()

                Text("Full manual: docs/manual/ in the repository. Help → Nuru User Manual on GitHub opens it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(22)
            .frame(width: 540, alignment: .leading)
        }
        .frame(height: 560)
    }
}

struct AboutView: View {
    var body: some View {
        VStack(spacing: 12) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 52, weight: .semibold))
                .foregroundStyle(Color(red: 0.91, green: 0.64, blue: 0.24))
            Text("Nuru")
                .font(.largeTitle.bold())
            Text("Version 0.5 (Slices 3.3–5.1 + Phase 6) · baraka.nuru.id")
                .font(.caption)
                .foregroundStyle(.secondary)

            Divider().frame(width: 380)

            Text("""
            A native macOS video editor for Panasonic Lumix S5II / S5IIX footage, \
            based on Phosphor Film by Dennis Walter Godowsky (The-Cate-Tech).

            Copyright © 2026 Dennis Walter Godowsky.
            Nuru is free software under the GNU General Public License v3.0 or later. \
            It comes with NO WARRANTY. Nuru is an independent macOS port and is not \
            affiliated with or endorsed by Cate-Tech.
            """)
            .font(.callout)
            .multilineTextAlignment(.center)
            .frame(width: 420)

            Link("github.com/wakilibaraka/Nuru",
                 destination: URL(string: "https://github.com/wakilibaraka/Nuru")!)
                .font(.callout)
        }
        .padding(28)
        .frame(width: 460)
    }
}
