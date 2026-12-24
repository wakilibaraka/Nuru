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
                Text("Nuru is a native macOS video editor for Lumix S5II / S5IIX footage. Version 0.2 (Slice 2.1: 10-bit zero-copy playback).")
                    .foregroundStyle(.secondary)

                Divider()

                Group {
                    Text("Play a clip").font(.headline)
                    Text("1. Click Open… (⌘O) or drag a .MOV / .MP4 file onto the window.")
                    Text("2. Click Play or press Space. Drag the slider to scrub.")
                    Text("3. Read the line below the player: resolution, pixel format, 10-bit / 8-bit, frame time, frames, dropped frames.")
                }

                Divider()

                Group {
                    Text("Status in this build").font(.headline)
                    Text("Works: zero-copy VideoToolbox → CVMetalTextureCache → Metal playback of 10-bit Lumix clips, 0 dropped frames in the benchmark.")
                    Text("Planned: 3D LUT and color grade (Slice 2.2), anamorphic desqueeze (Slice 2.3), timeline, export, Kioo import.")
                }

                Divider()

                Group {
                    Text("Keys").font(.headline)
                    Text("⌘O  Open clip")
                    Text("Space  Play / Pause")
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
            Text("Version 0.2 (Slice 2.1) · baraka.nuru.id")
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
