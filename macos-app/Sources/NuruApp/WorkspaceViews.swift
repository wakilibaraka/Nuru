// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Workspace panels shown over the viewer and as sheets: scopes, before/after
// wipe, relink/collect, recovery snapshots and diagnostics.

import AppKit
import NuruPlayer
import SwiftUI

enum ScopeMode: String, CaseIterable, Identifiable {
    case waveform = "Waveform"
    case parade = "RGB Parade"
    case vectorscope = "Vectorscope"
    case histogram = "Histogram"
    case elZone = "EL Zone 3.0"
    case zebras = "Dual Zebras"
    case clipping = "Clipping Map"
    var id: String { rawValue }
}

struct ScopesPanel: View {
    let data: ScopeData?
    @Binding var mode: ScopeMode
    var onClose: (() -> Void)? = nil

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
                .frame(width: 144)
                Spacer()
                if let onClose {
                    Button("Close", action: onClose)
                        .buttonStyle(.borderless)
                        .controlSize(.mini)
                        .foregroundStyle(.white.opacity(0.8))
                }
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
                    // Skin-tone I-line (approx. 123° from +Cb) and its reference box.
                    let dir = CGPoint(x: -0.545, y: 0.839)
                    var skinLine = Path()
                    skinLine.move(to: CGPoint(x: cx, y: cy))
                    skinLine.addLine(to: CGPoint(x: cx + dir.x * radius, y: cy - dir.y * radius))
                    context.stroke(skinLine, with: .color(Color(red: 1.0, green: 0.72, blue: 0.55).opacity(0.65)), lineWidth: 1)
                    let boxCenter = CGPoint(x: cx + dir.x * radius * 0.45, y: cy - dir.y * radius * 0.45)
                    let box = CGRect(x: boxCenter.x - 8, y: boxCenter.y - 5, width: 16, height: 10)
                    context.stroke(Path(box), with: .color(Color(red: 1.0, green: 0.72, blue: 0.55).opacity(0.7)), lineWidth: 1)
                    context.fill(path, with: .color(Color(red: 0.45, green: 1, blue: 0.55).opacity(0.55)))
                    context.draw(
                        Text("SKIN").font(.system(size: 8, weight: .bold)).foregroundStyle(.white.opacity(0.6)),
                        at: CGPoint(x: cx + dir.x * radius * 0.82 + 10, y: cy - dir.y * radius * 0.82)
                    )
                case .histogram:
                    drawGrid(context, size: size, columns: 4, rows: 3)
                    let bins = min(256, data.histogram.count)
                    var bars = Path()
                    for i in 0..<bins {
                        let h = CGFloat(data.histogram[i]) * (size.height - 2)
                        let x = size.width * CGFloat(i) / 256
                        bars.addRect(CGRect(x: x, y: size.height - h, width: max(1, size.width / 256 - 0.5), height: h))
                    }
                    context.fill(bars, with: .color(Color(red: 0.86, green: 0.89, blue: 0.94).opacity(0.9)))
                    for quarter in [0.25, 0.5, 0.75] {
                        var line = Path()
                        let x = size.width * CGFloat(quarter)
                        line.move(to: CGPoint(x: x, y: 0)); line.addLine(to: CGPoint(x: x, y: size.height))
                        context.stroke(line, with: .color(.white.opacity(0.16)), lineWidth: 1)
                    }
                case .elZone:
                    let count = data.elZones.count
                    let maxZone = max(data.elZones.max() ?? 0.001, 0.0001)
                    let colors: [Color] = [
                        Color(red: 0.85, green: 0.18, blue: 0.20), Color(red: 0.90, green: 0.28, blue: 0.18),
                        Color(red: 0.93, green: 0.42, blue: 0.18), Color(red: 0.92, green: 0.62, blue: 0.22),
                        Color(red: 0.88, green: 0.80, blue: 0.30), Color(red: 0.55, green: 0.78, blue: 0.45),
                        Color(red: 0.36, green: 0.72, blue: 0.58), Color(red: 0.32, green: 0.68, blue: 0.78),
                        Color(red: 0.34, green: 0.58, blue: 0.88), Color(red: 0.38, green: 0.48, blue: 0.88),
                        Color(red: 0.48, green: 0.38, blue: 0.82), Color(red: 0.62, green: 0.30, blue: 0.72),
                        Color(red: 0.80, green: 0.24, blue: 0.58),
                    ]
                    guard count > 0 else { break }
                    let slot = size.width / CGFloat(count)
                    for i in 0..<count {
                        let value = CGFloat(data.elZones[i] / maxZone)
                        let h = max(1, value * (size.height - 16))
                        let rect = CGRect(x: CGFloat(i) * slot + 1, y: size.height - 12 - h, width: max(1, slot - 2), height: h)
                        context.fill(Path(rect), with: .color(colors[min(i, colors.count - 1)].opacity(0.9)))
                    }
                    var zero = Path()
                    let zeroX = slot * CGFloat(count / 2)
                    zero.move(to: CGPoint(x: zeroX, y: 0)); zero.addLine(to: CGPoint(x: zeroX, y: size.height))
                    context.stroke(zero, with: .color(.white.opacity(0.35)), lineWidth: 1)
                    let font = Font.system(size: 8, weight: .semibold)
                    context.draw(Text("-6").font(font).foregroundStyle(.white.opacity(0.65)), at: CGPoint(x: slot * 0.5, y: size.height - 5))
                    context.draw(Text("0").font(font).foregroundStyle(.white.opacity(0.8)), at: CGPoint(x: zeroX, y: size.height - 5))
                    context.draw(Text("+6").font(font).foregroundStyle(.white.opacity(0.65)), at: CGPoint(x: size.width - slot * 0.5, y: size.height - 5))
                case .zebras:
                    drawZebra(context, size: size, data: data, striped: true)
                case .clipping:
                    drawZebra(context, size: size, data: data, striped: false)
                }
            }
            .frame(height: 132)
            .clipShape(RoundedRectangle(cornerRadius: 6))
            if mode == .zebras || mode == .clipping, let data, !data.luma.isEmpty {
                HStack(spacing: 4) {
                    Circle().fill(Color(red: 0.25, green: 0.65, blue: 1.0)).frame(width: 6, height: 6)
                    Text("Shadows <5%: \(String(format: "%.1f", data.shadowCoverage * 100))%")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color(red: 0.55, green: 0.78, blue: 1.0))
                    Spacer(minLength: 4)
                    Circle().fill(Color(red: 1.0, green: 0.24, blue: 0.20)).frame(width: 6, height: 6)
                    Text("High >95%: \(String(format: "%.1f", data.highlightCoverage * 100))%")
                        .font(.system(size: 8, weight: .semibold, design: .monospaced))
                        .foregroundStyle(Color(red: 1.0, green: 0.45, blue: 0.40))
                }
                .padding(.horizontal, 2)
            }
        }
        .padding(8)
        .frame(maxWidth: 300)
        .background(Color.black.opacity(0.72))
        .clipShape(RoundedRectangle(cornerRadius: 8))
        .overlay(RoundedRectangle(cornerRadius: 8).strokeBorder(.white.opacity(0.15)))
    }

    private func Ring(_ value: Double) -> CGFloat { CGFloat(value) }

    private func drawZebra(_ context: GraphicsContext, size: CGSize, data: ScopeData, striped: Bool) {
        let cols = FrameAnalysis.scopeColumns
        let rows = FrameAnalysis.scopeRows
        guard data.clipShadow.count >= cols * rows, data.clipHighlight.count >= cols * rows else { return }
        context.fill(Path(CGRect(origin: .zero, size: size)), with: .color(Color(red: 0.16, green: 0.17, blue: 0.19)))
        let cw = size.width / CGFloat(cols)
        let ch = size.height / CGFloat(rows)
        var shadowPath = Path()
        var highlightPath = Path()
        for r in 0..<rows {
            for c in 0..<cols {
                let idx = r * cols + c
                let rect = CGRect(x: CGFloat(c) * cw, y: CGFloat(r) * ch, width: cw + 0.5, height: ch + 0.5)
                if data.clipShadow[idx] > 0.12 { shadowPath.addRect(rect) }
                if data.clipHighlight[idx] > 0.12 { highlightPath.addRect(rect) }
            }
        }
        context.fill(shadowPath, with: .color(Color(red: 0.25, green: 0.65, blue: 1.0).opacity(0.9)))
        context.fill(highlightPath, with: .color(Color(red: 1.0, green: 0.24, blue: 0.20).opacity(0.92)))
        if striped {
            // Diagonal zebra ticks mark the dual-zebra view.
            var ticks = Path()
            let step: CGFloat = 9
            var x = -size.height
            while x < size.width {
                ticks.move(to: CGPoint(x: x, y: size.height))
                ticks.addLine(to: CGPoint(x: x + size.height, y: 0))
                x += step
            }
            context.stroke(ticks, with: .color(.white.opacity(0.10)), lineWidth: 1)
        }
    }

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

/// Interactive divider and mode pill for GPU Metal Reference Wipe (Slice 7.3).
/// The reference texture is composited directly on the GPU in `MetalFrameRenderer`.
struct ReferenceWipeOverlay: View {
    let aspect: Double
    let mode: ReferenceWipeMode
    @Binding var fraction: Float
    let label: String?
    var onModeChange: (ReferenceWipeMode) -> Void
    var onClear: () -> Void

    var body: some View {
        GeometryReader { geo in
            let rect = fittedRect(in: geo.size)
            ZStack {
                if mode == .splitLR {
                    let x = rect.minX + rect.width * CGFloat(min(max(fraction, 0), 1))
                    Rectangle()
                        .fill(Color(red: 0.90, green: 0.65, blue: 0.25))
                        .frame(width: 2, height: rect.height)
                        .position(x: x, y: rect.midY)
                } else if mode == .splitTB {
                    let y = rect.minY + rect.height * CGFloat(min(max(fraction, 0), 1))
                    Rectangle()
                        .fill(Color(red: 0.90, green: 0.65, blue: 0.25))
                        .frame(width: rect.width, height: 2)
                        .position(x: rect.midX, y: y)
                }

                VStack {
                    HStack(spacing: 6) {
                        if mode == .diff {
                            badge("DIFF ×2")
                        } else {
                            badge("REF")
                        }
                        if let label, !label.isEmpty {
                            badge(label)
                        }
                        Spacer()
                        HStack(spacing: 4) {
                            ForEach([ReferenceWipeMode.splitLR, .splitTB, .diff], id: \.rawValue) { item in
                                Button(item.displayName) { onModeChange(item) }
                                    .buttonStyle(.borderless)
                                    .font(.system(size: 10, weight: .bold))
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 3)
                                    .background(mode == item ? Color(red: 0.90, green: 0.65, blue: 0.25) : Color.black.opacity(0.65))
                                    .foregroundStyle(mode == item ? Color.black : Color.white)
                                    .clipShape(RoundedRectangle(cornerRadius: 4))
                            }
                            Button("Clear", action: onClear)
                                .buttonStyle(.borderless)
                                .font(.system(size: 10, weight: .bold))
                                .padding(.horizontal, 6)
                                .padding(.vertical, 3)
                                .background(Color.black.opacity(0.65))
                                .foregroundStyle(Color(red: 1.0, green: 0.35, blue: 0.30))
                                .clipShape(RoundedRectangle(cornerRadius: 4))
                        }
                    }
                    .padding(10)
                    Spacer()
                }
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        guard mode == .splitLR || mode == .splitTB else { return }
                        if mode == .splitLR {
                            let norm = (value.location.x - rect.minX) / max(rect.width, 1)
                            fraction = Float(min(max(norm, 0), 1))
                        } else {
                            let norm = (value.location.y - rect.minY) / max(rect.height, 1)
                            fraction = Float(min(max(norm, 0), 1))
                        }
                    }
            )
        }
        .allowsHitTesting(true)
    }

    private func badge(_ text: String) -> some View {
        Text(text)
            .font(.system(size: 10, weight: .bold, design: .monospaced))
            .padding(.horizontal, 6)
            .padding(.vertical, 3)
            .background(Color.black.opacity(0.68))
            .foregroundStyle(.white)
            .clipShape(RoundedRectangle(cornerRadius: 4))
    }

    private func fittedRect(in size: CGSize) -> CGRect {
        guard aspect > 0, size.width > 0, size.height > 0 else { return .zero }
        let containerAspect = size.width / size.height
        let width: CGFloat
        let height: CGFloat
        if containerAspect > CGFloat(aspect) {
            height = size.height
            width = height * CGFloat(aspect)
        } else {
            width = size.width
            height = width / CGFloat(aspect)
        }
        return CGRect(x: (size.width - width) / 2, y: (size.height - height) / 2, width: width, height: height)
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
                let splitX = geo.size.width * CGFloat(min(max(fraction, 0), 1))
                Rectangle()
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 2, height: geo.size.height)
                    .offset(x: splitX)
                Circle()
                    .fill(Color.white)
                    .frame(width: 24, height: 24)
                    .overlay(
                        Circle().strokeBorder(Color.black.opacity(0.55), lineWidth: 1.5)
                    )
                    .overlay(
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.black.opacity(0.8))
                    )
                    .position(x: min(max(splitX, 12), max(geo.size.width - 12, 12)), y: geo.size.height / 2)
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
            .simultaneousGesture(TapGesture(count: 2).onEnded { fraction = 0.5 })
        }
        .allowsHitTesting(true)
    }
}

/// Draggable centre line for photo A/B (Original left, Graded right).
struct SplitDividerOverlay: View {
    @Binding var fraction: Double

    var body: some View {
        GeometryReader { geo in
            let x = geo.size.width * CGFloat(min(max(fraction, 0), 1))
            ZStack {
                Rectangle()
                    .fill(Color.white.opacity(0.95))
                    .frame(width: 2, height: geo.size.height)
                    .position(x: x, y: geo.size.height / 2)
                Circle()
                    .fill(Color.white)
                    .frame(width: 24, height: 24)
                    .overlay(Circle().strokeBorder(Color.black.opacity(0.55), lineWidth: 1.5))
                    .overlay(
                        Image(systemName: "arrow.left.and.right")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(.black.opacity(0.8))
                    )
                    .position(
                        x: min(max(x, 12), max(geo.size.width - 12, 12)),
                        y: geo.size.height / 2
                    )
            }
            .contentShape(Rectangle())
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { value in
                        fraction = min(max(Double(value.location.x / max(geo.size.width, 1)), 0), 1)
                    }
            )
            .simultaneousGesture(TapGesture(count: 2).onEnded { fraction = 0.5 })
        }
        .allowsHitTesting(true)
    }
}

struct DiagnosticsSheet: View {
    let text: String
    var onCopy: () -> Void
    var onClose: () -> Void
    @State private var crashLog = NuruCrashReporter.export()
    @State private var crashStatus = ""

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
            .accessibilityLabel("Diagnostics log")
            Divider()
            HStack(spacing: 8) {
                Text("Crash log").font(.subheadline.weight(.semibold))
                Text(crashLog.isEmpty ? "No crashes recorded." : "\(crashLog.count) bytes recorded in ~/Library/Logs/Nuru/crash.log")
                    .font(.caption).foregroundStyle(.secondary)
                Spacer()
                Button("Export crash log…") { exportCrashLog() }
                    .disabled(crashLog.isEmpty)
                    .accessibilityLabel("Export crash log")
                Button("Clear crash log") {
                    NuruCrashReporter.clear()
                    crashLog = NuruCrashReporter.export()
                    crashStatus = "Crash log cleared"
                }
                .disabled(crashLog.isEmpty)
                .accessibilityLabel("Clear crash log")
            }
            if !crashStatus.isEmpty {
                Text(crashStatus).font(.caption).foregroundStyle(.secondary)
            }
            HStack {
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
                Button("Copy diagnostics", action: onCopy).keyboardShortcut(.defaultAction)
            }
        }
        .padding(18)
        .frame(width: 620)
        .onAppear { crashLog = NuruCrashReporter.export() }
    }

    private func exportCrashLog() {
        let panel = NSSavePanel()
        panel.nameFieldStringValue = "Nuru-crash.log"
        panel.prompt = "Export"
        panel.message = "Save a copy of the Nuru crash log"
        guard panel.runModal() == .OK, let url = panel.url else { return }
        do {
            try NuruCrashReporter.export().write(to: url, atomically: true, encoding: .utf8)
            crashStatus = "Exported to \(url.lastPathComponent)"
        } catch {
            crashStatus = "Export failed: \(error.localizedDescription)"
        }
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
