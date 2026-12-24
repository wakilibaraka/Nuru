// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.1: player screen — open/drop a Lumix clip, play it through the
// zero-copy 10-bit Metal pipeline, and show live format / frame stats.

import AppKit
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

struct PlayerScreen: View {
    @StateObject private var engine = VideoPlaybackEngine()
    @State private var dropTargeted = false

    var body: some View {
        VStack(spacing: 0) {
            ZStack {
                Color.black
                if engine.loadedURL != nil, engine.renderer != nil {
                    PlayerSurface(engine: engine)
                } else {
                    emptyState
                }
                if dropTargeted {
                    RoundedRectangle(cornerRadius: 10)
                        .strokeBorder(Color.orange, lineWidth: 3)
                        .padding(12)
                }
            }
            .frame(minWidth: 960, minHeight: 560)
            controls
        }
        .background(Color.black)
        .onDrop(of: [.fileURL], isTargeted: $dropTargeted) { _ in false }
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first else { return false }
            open(url)
            return true
        }
        .task {
            if let argument = CommandLine.arguments.dropFirst().first {
                let url = URL(fileURLWithPath: argument)
                if FileManager.default.fileExists(atPath: url.path) {
                    open(url)
                }
            }
        }
        .task {
            while !Task.isCancelled {
                try? await Task.sleep(nanoseconds: 100_000_000)
                engine.syncClock()
                engine.refreshDroppedFrames()
            }
        }
    }

    private var emptyState: some View {
        VStack(spacing: 14) {
            Image(systemName: "sun.max.fill")
                .font(.system(size: 46, weight: .semibold))
                .foregroundStyle(Color(red: 0.91, green: 0.64, blue: 0.24))
            Text("Nuru")
                .font(.title)
                .foregroundStyle(.white)
            Text("Open or drop a Lumix S5II clip (.MOV / .MP4)")
                .foregroundStyle(.secondary)
            if let rendererError = engine.rendererError {
                Text(rendererError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let errorMessage = engine.errorMessage {
                Text(errorMessage)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            Button("Open Clip…", action: chooseFile)
                .keyboardShortcut("o", modifiers: [.command])
        }
        .padding(40)
    }

    private var controls: some View {
        VStack(spacing: 6) {
            HStack(spacing: 12) {
                Button(action: chooseFile) {
                    Label("Open…", systemImage: "folder")
                }
                Button(action: { engine.togglePlay() }) {
                    Label(engine.isPlaying ? "Pause" : "Play",
                          systemImage: engine.isPlaying ? "pause.fill" : "play.fill")
                }
                .keyboardShortcut(.space, modifiers: [])
                .disabled(engine.loadedURL == nil)

                Slider(
                    value: Binding(
                        get: { engine.currentTime },
                        set: { engine.seek(to: $0) }
                    ),
                    in: 0...max(engine.duration, 0.01)
                )
                .frame(maxWidth: 340)
                .disabled(engine.loadedURL == nil)

                Text("\(VideoPlaybackEngine.format(seconds: engine.currentTime)) / \(VideoPlaybackEngine.format(seconds: engine.duration))")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)

                Spacer()
            }
            HStack(spacing: 12) {
                Text(statsLine)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Spacer()
                if let message = engine.errorMessage {
                    Text(message)
                        .font(.caption)
                        .foregroundStyle(.red)
                        .lineLimit(1)
                }
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(Color(white: 0.08))
    }

    private var statsLine: String {
        let s = engine.stats
        guard engine.loadedURL != nil else { return "No clip loaded" }
        let tenBit = s.isTenBit ? "10-bit" : "8-bit"
        return "\(s.videoWidth)×\(s.videoHeight) · \(s.pixelFormatName) (\(tenBit)) · "
            + "\(String(format: "%.1f", s.averageRenderMs)) ms/frame · "
            + "frames \(s.framesRendered) · dropped \(s.droppedFrames)"
    }

    private func chooseFile() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.movie, .video, .mpeg4Movie, .quickTimeMovie, .audiovisualContent]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        if panel.runModal() == .OK, let url = panel.url {
            open(url)
        }
    }

    private func open(_ url: URL) {
        Task {
            do {
                try await engine.load(url: url)
            } catch {
                engine.setError(error.localizedDescription)
            }
        }
    }
}

struct PlayerSurface: NSViewRepresentable {
    let engine: VideoPlaybackEngine

    func makeNSView(context: Context) -> PlayerRenderView {
        let view = PlayerRenderView(frame: .zero, device: engine.renderer?.device)
        view.engine = engine
        view.renderer = engine.renderer
        return view
    }

    func updateNSView(_ nsView: PlayerRenderView, context: Context) {
        nsView.engine = engine
        nsView.renderer = engine.renderer
    }
}
