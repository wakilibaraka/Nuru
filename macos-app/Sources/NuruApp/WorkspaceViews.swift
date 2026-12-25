// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Workspace panels shown over the viewer and as sheets: scopes, before/after
// wipe, relink/collect, recovery snapshots and diagnostics.

import NuruPlayer
import SwiftUI

enum ScopeMode: String, CaseIterable, Identifiable {
    case waveform = "Waveform"
    case parade = "RGB Parade"
    case vectorscope = "Vectorscope"
    var id: String { rawValue }
}

struct ScopesPanel: View {
    let data: ScopeData?
    @Binding var mode: ScopeMode
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(spacing: 6) {
                Picker("Scope", selection: $mode) {
                    ForEach(ScopeMode.allCases) { item in
                        Text(item.rawValue).tag(item)
                    }
                }
                .labelsHidden()
                .controlSize(.mini)
                .frame(width: 120)
                Spacer()
                Button("Close", action: onClose)
                    .buttonStyle(.borderless)
                    .controlSize(.mini)
                    .foregroundStyle(.white.opacity(0.8))
            }
            Canvas { context, size in
                guard let data, !data.luma.isEmpty else { return }
                context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color.black.opacity(0.82)))
                let columns = FrameAnalysis.scopeColumns
                let rows = FrameAnalysis.scopeRows
                let cw = size.width / CGFloat(columns)
                let rh = size.height / CGFloat(rows)
                switch mode {
                case .waveform:
                    drawGrid(context, size: size, columns: 4, rows: 3)
                    drawPlate(context, data: data.luma, columns: columns, rows: rows, cw: cw, rh: rh,
                              originX: 0, width: size.width, color: Color(red: 0.45, green: 1, blue: 0.55))
                case .parade:
                    drawGrid(context, size: size, columns: 4, rows: 3)
                    let third = size.width / 3
                    let colors: [Color] = [.red, .green, .blue]
                    let maps = [data.red, data.green, data.blue]
                    for i in 0..<3 {
                        drawPlate(context, data: maps[i], columns: columns, rows: rows, cw: cw, rh: rh,
                                  originX: CGFloat(i) * third, width: third, color: colors[i].opacity(0.85))
                    }
                case .vectorscope:
                    let cx = size.width / 2
                    let cy = size.height / 2
                    let radius = min(size.width, size.height) * 0.46
                    for ring in [0.5, 1.0] {
                        let rect = CGRect(x: cx - radius * Ring(ring), y: cy - radius * Ring(ring),
                                          width: radius * 2 * Ring(ring), height: radius * 2 * Ring(ring))
                        context.stroke(Path(ellipseIn: rect), with: .color(.white.opacity(0.18)), lineWidth: 1)
                    }
                    var path = Path()
                    for point in data.vectors {
                        let x = cx + CGFloat(point.x) * radius
                        let y = cy - CGFloat(point.y) * radius
                        guard abs(point.x) <= 1, abs(point.y) <= 1 else { continue }
                        path.addEllipse(in: CGRect(x: x - 1, y: y - 1, width: 2.2, height: 2.2))
                    }
                    context.fill(path, with: .color(Color(red: 0.45, green: 1, blue: 0.55).opacity(0.55)))
                }
            }
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: 6))
        }
        .padding(8)
        .frame(width: 300)
        .background(Color.black.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.15)))
    }

    private func Ring(_ value: Double) -> CGFloat { CGFloat(value) }

    private func drawGrid(_ context: GraphicsContext, size: CGSize, columns: Int, rows: Int) {
        var path = Path()
        for i in 0...columns {
            let x = size.width * CGFloat(i) / CGFloat(columns)
            path.move(to: CGPoint(x: x, y: 0)); path.addLine(to: CGPoint(x: x, y: size.height))
        }
        for i in 1..<rows {
            let y = size.height * CGFloat(i) / CGFloat(rows)
            path.move(to: CGPoint(x: 0, y: y)); path.addLine(to: CGPoint(x: size.width, y: y))
        }
        context.stroke(path, with: .color(.white.opacity(0.12)), lineWidth: 1)
    }

    private func drawPlate(
        _ context: GraphicsContext, data: [Float], columns: Int, rows: Int,
        cw: CGFloat, rh: CGFloat, originX: CGFloat, width: CGFloat, color: Color
    ) {
        guard data.count >= columns * rows else { return }
        let cellW = width / CGFloat(columns)
        var path = Path()
        for c in 0..<columns {
            for r in 0..<rows {
                let value = CGFloat(data[r * columns + c])
                guard value > 0.02 else { continue }
                let side = max(1, min(cellW, rh) * 0.85)
                let x = originX + CGFloat(c) * cellW + (cellW - side) / 2
                let y = (1 - CGFloat(r) / CGFloat(rows - 1)) * (rh * CGFloat(rows) - side)
                path.addRect(CGRect(x: x, y: max(0, y), width: side, height: side))
            }
        }
        context.fill(path, with: .color(color.opacity(0.9)))
    }
}

/// Raw source frame clipped to `fraction` over the graded viewer.
struct WipeOverlay: View {
    let rawImage: CGImage?
    @Binding var fraction: Double

    var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                if let rawImage {
                    Image(decorative: rawImage, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .frame(width: geo.size.width, height: geo.size.height)
                        .frame(maxWidth: geo.size.width * CGFloat(fraction), alignment: .leading)
                        .clipped()
                }
                Rectangle()
                    .fill(Color.white.opacity(0.9))
                    .frame(width: 2, height: geo.size.height)
                    .offset(x: geo.size.width * CGFloat(fraction))
                HStack(spacing: 8) {
                    Text("BEFORE").font(.caption2.bold()).padding(4)
                        .background(Color.black.opacity(0.55))
                    Spacer()
                    Text("AFTER").font(.caption2.bold()).padding(4)
                        .background(Color.black.opacity(0.55))
                }
                .padding(8)
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        fraction = min(max(Double(value.location.x / max(geo.size.width, 1)), 0), 1)
                    }
            )
        }
        .allowsHitTesting(true)
    }
}

struct DiagnosticsSheet: View {
    let text: String
    var onCopy: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Diagnostics").font(.headline)
            Text("Recent app events and system details. Attach this when you report a problem.")
                .font(.caption).foregroundStyle(.secondary)
            ScrollView {
                Text(text)
                    .font(.system(.caption2, design: .monospaced))
                    .textSelection(.enabled)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(8)
            }
            .frame(height: 300)
            .background(Color.black.opacity(0.25))
            .clipShape(RoundedRectangle(cornerRadius: 6))
            HStack {
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
                Button("Copy diagnostics", action: onCopy).keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 620)
    }
}

struct SnapshotsSheet: View {
    let snapshots: [(stamp: Int, url: URL)]
    var onSave: () -> Void
    var onRestore: (URL) -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Recovery Snapshots").font(.headline)
            Text("Nuru keeps timestamped copies of the project in Application Support. Restore one if an edit went wrong.")
                .font(.caption).foregroundStyle(.secondary)
            if snapshots.isEmpty {
                Text("No snapshots yet. Save one now or keep editing; Nuru adds one every minute.")
                    .font(.caption).foregroundStyle(.secondary).padding(.vertical, 12)
            } else {
                List(Array(snapshots.enumerated()), id: \.offset) { _, item in
                    HStack {
                        Text(Date(timeIntervalSince1970: TimeInterval(item.stamp)).formatted(date: .abbreviated, time: .standard))
                            .font(.system(.caption, design: .monospaced))
                        Spacer()
                        Button("Restore") { onRestore(item.url) }
                            .controlSize(.small)
                    }
                }
                .frame(height: 260)
            }
            HStack {
                Button("Save Snapshot Now", action: onSave)
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(width: 520)
    }
}

struct RelinkSheet: View {
    let missing: [String]
    let projectAvailable: Bool
    var onRelink: () -> Void
    var onCollect: () -> Void
    var onClose: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Relink & Portable Project").font(.headline)
            if missing.isEmpty {
                Text("All media files are online.")
                    .font(.caption).foregroundStyle(.green)
            } else {
                Text("\(missing.count) media file\(missing.count == 1 ? " is" : "s are") missing. Choose a folder that contains \(missing.count == 1 ? "it" : "them") (subfolders are searched by file name).")
                    .font(.caption).foregroundStyle(.secondary)
                ScrollView {
                    VStack(alignment: .leading, spacing: 3) {
                        ForEach(missing, id: \.self) { path in
                            Text(URL(fileURLWithPath: path).lastPathComponent)
                                .font(.system(.caption2, design: .monospaced))
                            Text(path).font(.system(size: 9)).foregroundStyle(.secondary).lineLimit(1)
                        }
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                }
                .frame(height: 150)
            }
            HStack {
                Button("Relink Folder…", action: onRelink)
                    .disabled(!projectAvailable)
                Button("Save Copy with Media…", action: onCollect)
                    .disabled(!projectAvailable)
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(width: 540)
    }
}
