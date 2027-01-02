// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: Help → Nuru Quick Guide window, and the About Nuru GPL credits panel.
// Slice 11.1: quick guide synced with the Kioo-matched Living User Manual v2.2.

import NuruPlayer
import SwiftUI

struct QuickGuideView: View {
    private let chapters: [(String, String)] = [
        ("1 · Quick-Start", "What Nuru is, tiers, build and test, first steps."),
        ("2 · Unified Shell", "One Video | Photo shell with every tool on demand: filmstrips, scopes, desqueeze, audio, markers, stabilization."),
        ("3 · Timeline & Tracks", "Compact icon bar, collapsing empty tracks and V1–V6 + A1–A8, titles, effects, groups and Media Pool organizer."),
        ("4 · Themes & Surfaces", "Six Studio v2 surfaces (Graphite, Carbon, Slate, Paper, Alabaster, Stone) with Rounded or Boxy corners."),
        ("5 · Feature Reference", "Player, grade/LUT, export, Kioo workflow, Local AI, Photo Studio, editing core."),
        ("6 · Scenario Recipes", "Eight step-by-step lessons from fast cuts to 249-photo delivery."),
        ("7 · Shortcuts & Cheat Sheets", "Five keyboard presets, universal commands, S5II body sheet, command bus."),
        ("8 · Troubleshooting & Glossary", "Fixes, terms, known limits, manual build and screenshot automation."),
    ]

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 12) {
                Text(NuruL10n.t("Nuru Quick Guide"))
                    .font(.title2.bold())
                Text("Nuru is a native macOS video and photo editor for Lumix S5II / S5IIX footage and stills. Manual v2.2 covers Phases 1–13: 10-bit Metal player, multi-layer Metal compositor, keyframes, LUT Library and grade, Voice Studio + DeepFilterNet, Vision 2-Pass Stab / MetalFX 2× / Magic Mask, Director Mode, 26-language l10n, one unified Video | Photo shell, 6 Studio v2 themes, Kioo handoff, Local AI, Photo Studio and the 0600 command bus.")
                    .foregroundStyle(.secondary)

                Divider()

                Group {
                    Text("Start here").font(.headline)
                    Text("1. Click Import Clips… (⌘O) or drag .MOV / .MP4 files onto the window. Drop on a timeline lane to choose the track and start frame. The clip must fit on that lane without overlap.")
                    Text("2. Press Space to play. ← / → step one frame; Home / End jump to the start or end. Drag the ruler, playhead cap or an empty lane to seek to the nearest frame.")
                    Text("3. Cut: Split (S / ⌘B), Trim In (Q), Trim Out (W), Delete (⌫). Drag clip edges to trim; drag a clip bar to move it (it snaps to edges, never overlaps). Copy / Paste with ⌘C / ⌘V; Undo / Redo with ⌘Z / ⇧⌘Z.")
                    Text("4. Grade in Color (WB, exposure, shadows, highlights, contrast, saturation), pick a look in LUTs (run scripts/fetch-luts.sh for 133 LUTs), press B for the A/B split line (raw left, graded right; drag the centre line), G for guides, and pick crop chips or a workspace. Scroll the wheel over any scrubber, the viewer or the timeline to adjust, zoom or scrub; pinch on the trackpad to zoom.")
                    Text("5. Export with the amber Export ▾ button or ⌘E. Export bakes grade, LUT, desqueeze, crop, effects, titles, PiP and captions through the same Metal graph as the viewer.")
                    Text("6. For stills, click Photo in the top toolbar Video | Photo switch (or Workspace → Photo Studio…), choose a shoot folder, and cull, grade and deliver there.")
                }

                Divider()

                Group {
                    Text("One unified shell").font(.headline)
                    Text("Nuru uses one fast shell for both Video and Photo. Switch with the Video | Photo control in the centre of the unified top toolbar: project title left, Video | Photo centre, theme picker and one Export button right.")
                    Text("Every pro tool is available on demand: filmstrips, scopes, anamorphic desqueeze, audio polish, markers, stabilization, titles, PiP, effects, groups, Media Pool organizer, Clean Feed on Display 2, Kioo Session & LAN, Local AI and voiceover.")
                    Text("Aspect ratios (16:9, 9:16, 3:2 OG) live in the viewer corner badge menu. Legacy projects and preferences that saved Essential, Creator or Cinema Pro open cleanly in the unified shell with no clip loss.")
                    Text("Tactile scrubbers: drag or scroll the wheel to adjust (Shift coarse, Option fine), double-click to reset. Scroll the timeline to scrub; Shift/⌘/Control-scroll or pinch to zoom, horizontal scroll or drag to pan, and double-click the ruler to fit. Scroll the viewer to zoom or move an A/B split line. Toggle the left and right drawers with ⌥⌘[ and ⌥⌘]; Photo mode uses the same shortcut to collapse its inspector.")
                }

                Divider()

                Group {
                    Text("Themes, workspaces and shell").font(.headline)
                    Text("Themes: pick one of six Studio v2 surfaces (Graphite, Carbon, Slate, Paper, Alabaster, Stone) and Rounded or Boxy corners from the theme picker in the top toolbar or View → Theme. The viewer stage stays Film Black in every theme and no blur is drawn over video.")
                    Text("Aspects: 16:9 YouTube, 9:16 Social and 3:2 Open Gate live in the viewer corner badge menu and set canvas, crop and guides in one click.")
                    Text("Two vertical rails frame collapsible, resizable sidebars (left: Media Pool, Audio, Titles; right: LUTs, Anam., Color, Effects, Crop, Export). Preview: Full / 1/2 / 1/4 scales the viewer only — export always renders full quality.")
                }

                Divider()

                Group {
                    Text("Photo Studio — cull, grade, deliver").font(.headline)
                    Text("Choose Folder… scans JPG, HEIC, PNG, TIFF and RAW recursively. APFS dual views (same name + size) are skipped, keeping By_Time; _Outtakes start as Outtake. P Pick/Circle, K Keep, X Reject/NG, U Unrated, ← / → browse. Compare shows the selected photo beside the next one; Filter shows All, Picks, Unrated, Rejected, Outtakes.")
                    Text("Edit: LUT, Temperature, Tint, Exposure, Shadows, Highlights, Contrast, Saturation (scrubbers accept the scroll wheel: Shift coarse, Option fine); Framing crop chips Original / 3:2 / 4:5 / 1:1 / 9:16, rotate, Straighten ±15°, Paper border. A/B or \\ shows a raw | graded line in the middle; drag it or scroll over the preview to move it, double-click to centre. In normal preview, scroll to zoom, pinch to zoom, drag to pan, double-click to reset. Copy Look (C) / Paste Look (V); Apply to Picks paints the look on all Circle/Keep photos.")
                    Text("Scopes: Waveform, RGB Parade, Vectorscope (skin-tone I-line), Histogram, EL Zone 3.0, Dual Zebras (legend below the canvas), Clipping Map, plus Pre-LUT source. Shot & EXIF card shows camera, lens, focal, aperture, shutter, ISO and WB; Audit EXIF flags stuck WB, slow shutter, high ISO stopped down and non-3:2; Auto WB solves Gray-World gains. Double Exposure blends in linear light.")
                    Text("Deliver: Batch JPEG / HEIF / PNG, Carousels 4:5·1:1·9:16·3:2, Paper border / EXIF frame, Export .cube (#LUMIXPHOTOSTYLE NAT), Clone Album (APFS) and Kioo Export / Import for photo_culls and look_recipes.")
                }

                Divider()

                Group {
                    Text("Kioo handoff, Local AI and the command bus").font(.headline)
                    Text("Kioo: drop a kioo_session_v1.json or KIOO_takes_*.json onto the window, or open Tools → Kioo Session & LAN Handoff…. Build Rough Cut places CIRCLE takes in order; Relink Proxies → S5II Originals keeps timeline timing; LAN Receiver (_nuru._tcp, port 49200, 6-digit token) is off by default.")
                    Text("Tools → Local AI… writes captions (whisper.cpp / faster-whisper), runs a local GGUF assistant (llama.cpp) whose edits are applied as one undo step, and switches the local command bus on. The bus listens on ~/Library/Application Support/Nuru/nuru.sock (0600, no TCP port) for nuru --cmd '{\"cmd\":\"status\"}'.")
                }

                Divider()

                Group {
                    Text("Keys — 5 selectable presets").font(.headline)
                    Text("Press ? (Help → Keyboard Shortcuts…) for the searchable cheat sheet and DaVinci Resolve (default), Final Cut Pro, Premiere Pro, CapCut and Custom presets. Click a keycap to record a custom override.")
                    Text("Universal: ⌘C/⌘X/⌘V copy/cut/paste, ⌘D duplicate, ⌘A select all, ⌥⌘C/⌥⌘V copy/paste grade, ⇧⌘L detach audio, ⇧⌫ ripple delete, ⌘=/⌘-/⌘0 zoom, ⌘S save .pfilm, ⌘E export. Text fields always keep native editing.")
                    Text("Photo Studio keys: P / K / X / U, ← / →, B, \\, C / V, Esc.")
                }

                Divider()

                Group {
                    Text("Living User Manual v2.2").font(.headline)
                    ForEach(chapters, id: \.0) { chapter in
                        Text("\(chapter.0) — \(chapter.1)")
                    }
                    Text("Full manual: docs/manual/ in the repository (Help → Nuru User Manual on GitHub). Rebuild it with python3 docs/manual/scripts/build_manual.py and recapture screenshots with python3 docs/manual/scripts/capture_screenshots.py.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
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
            Text("Version 0.5.1 · Manual v2.2 · baraka.nuru.id")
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
