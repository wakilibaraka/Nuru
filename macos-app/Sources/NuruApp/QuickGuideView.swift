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
                Text("Nuru is a native macOS video editor for Lumix S5II / S5IIX footage. Version 0.3 (Slice 3.1: 10-bit playback, 3D LUT grade, anamorphic desqueeze, native timeline).")
                    .foregroundStyle(.secondary)

                Divider()

                Group {
                    Text("Add clips and play the timeline").font(.headline)
                    Text("1. Click Add Clip… (⌘O) or drag one or more .MOV / .MP4 files onto the window. Clips land on the timeline in order.")
                    Text("2. Click Play or press Space. Click or drag on the timeline strip to move the playhead and scrub.")
                    Text("3. Split at Playhead (S) cuts the video clip under the playhead. Undo (⌘Z) and Redo (⇧⌘Z) restore edits.")
                    Text("4. Read the line below the player: resolution, pixel format, 10-bit / 8-bit, frame time, frames, dropped frames.")
                }

                Divider()

                Group {
                    Text("LUT and colour grade").font(.headline)
                    Text("Load LUT…: pick a .cube or .lut file (e.g. Panasonic VLog_to_V709_forV35_ver100.cube).")
                    Text("Sliders: White Balance (temp, tint), Exposure in EV, Shadows, Highlights, Contrast, Saturation, LUT Mix.")
                    Text("A/B Bypass (B): show the raw picture. Reset Grade: back to neutral, keeps the loaded LUT.")
                }

                Divider()

                Group {
                    Text("Anamorphic desqueeze").font(.headline)
                    Text("Desqueeze row: pick a preset (Sirui lenses and 1.25×–2.00× quick factors) or drag the 1.00×–3.00× slider.")
                    Text("D toggles 1.6× (Sirui Venus) on and off. The viewer widens the picture with a Metal viewport/UV transform; pixels are not re-encoded.")
                }

                Divider()

                Group {
                    Text("Status in this build").font(.headline)
                    Text("Works: zero-copy 10-bit playback, real-time 33³ 3D .cube LUT and grade in Metal, A/B bypass, anamorphic desqueeze 1.01×–3.00×, multi-clip timeline playback, playhead scrub, Split, Undo / Redo.")
                    Text("Planned: trim / drag / delete, autosave, export, Kioo import (Phases 3–7).")
                }

                Divider()

                Group {
                    Text("Keys").font(.headline)
                    Text("⌘O  Add clip(s)")
                    Text("Space  Play / Pause")
                    Text("S  Split at playhead")
                    Text("⌘Z  Undo    ⇧⌘Z  Redo")
                    Text("B  A/B bypass (graded vs raw)")
                    Text("D  Desqueeze 1.6× / Off")
                    Text("⌘?  Nuru Quick Guide")
                }

                Divider()

                Text("Full manual: docs/manual/ in the repository. Help → Nuru User Manual on GitHub opens it.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(22)
            .frame(width: 520, alignment: .leading)
        }
        .frame(height: 520)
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
            Text("Version 0.3 (Slice 3.1) · baraka.nuru.id")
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
