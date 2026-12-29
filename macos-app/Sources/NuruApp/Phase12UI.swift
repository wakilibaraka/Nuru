// SPDX-License-Identifier: GPL-3.0-or-later
// Slice 12.3a: Creator/Cinema Pro bookmarks, capture frame, live reverse,
// viewer layer stage overlay and keyframe editor. Essential never shows these.

import SwiftUI
import NuruCore
import NuruPlayer

/// Core control-plane tick grid (`120,000` ticks per second).
let nuruTicksPerSecond = 120_000.0

struct LayerTransform: Equatable {
    var posX: Double, posY: Double, scaleX: Double, scaleY: Double, rotation: Double
}

extension PlayerScreen {
    var projectBookmarks: [BookmarkInfo] { project?.bookmarks() ?? [] }

    func addBookmarkAtPlayhead() {
        guard let project, engine.hasMedia else { return }
        let t = engine.currentTime
        do {
            _ = try project.addBookmark(
                timeTicks: Int64((t * nuruTicksPerSecond).rounded()),
                label: "P\(projectBookmarks.count + 1)", color: 0xFFB000FF)
            reloadTimeline(seekTo: t)
            statusMessage = "Pin at \(VideoPlaybackEngine.format(seconds: t, fps: timelineFPS))"
            scheduleAutosave()
        } catch { statusMessage = "Pin: \(error.localizedDescription)" }
    }

    func removeBookmark(_ id: UInt64) {
        guard let project else { return }
        _ = try? project.removeBookmark(id: id)
        reloadTimeline(seekTo: engine.currentTime)
        scheduleAutosave()
    }

    /// Save the composited frame as PNG in App Support and drop it on V2 for 2 s.
    func captureFrameAtPlayhead() {
        guard engine.hasMedia else { return }
        let playhead = engine.currentTime
        let url = appSupportCaptureFolder.appendingPathComponent("capture-\(Int((playhead * 1000).rounded())).png")
        do {
            let size = try engine.captureCurrentFramePNG(to: url)
            _ = try ensureProject().addOverlayImage(
                path: url.path, overlayIndex: 0, at: playhead, duration: 2.0,
                srcWidth: UInt32(size.width), srcHeight: UInt32(size.height))
            reloadTimeline(seekTo: playhead)
            statusMessage = "Captured frame → \(url.lastPathComponent) (V2)"
            scheduleAutosave()
        } catch {
            statusMessage = "Capture Frame failed: \(error.localizedDescription)"
        }
    }

    private var appSupportCaptureFolder: URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let dir = base.appendingPathComponent("Nuru/Captures", isDirectory: true)
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    /// Live (compositor, no re-encode) reverse of the selected video clip.
    func toggleLiveReverse() {
        guard let project, let clip = selectedVideoClip else {
            statusMessage = "Select a video clip to reverse"
            return
        }
        engine.pause()
        do {
            try project.setClipReversed(id: clip.id, reversed: !clip.reversed)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = clip.reversed ? "Reverse off" : "Reverse on (live)"
            scheduleAutosave()
        } catch { statusMessage = "Reverse: \(error.localizedDescription)" }
    }

    /// Selected overlay clip's transform. Evaluated mid-clip, not per frame, so
    /// playback never invalidates the viewer overlay.
    var selectedOverlayLayer: VisualLayerInfo? {
        guard let project, let id = selectedClipID,
              let clip = timeline?.clips.first(where: { $0.id == id }),
              case .overlay = clip.track else { return nil }
        let mid = Int64(((clip.start + clip.duration / 2) * nuruTicksPerSecond).rounded())
        return project.evaluateFrame(timeTicks: mid).visualLayers.first { $0.clipId == id }
    }

    /// One drag = one undo step.
    func commitLayerTransform(_ id: UInt64, _ t: LayerTransform) {
        guard let project, let layer = selectedOverlayLayer else { return }
        project.beginUndoGroup()
        defer { _ = project.endUndoGroup() }
        do {
            try project.setLayerTransform(
                id: id, posX: t.posX, posY: t.posY, scaleX: t.scaleX, scaleY: t.scaleY,
                rotationDeg: t.rotation, opacity: layer.opacity)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        } catch { statusMessage = "Layer: \(error.localizedDescription)" }
    }

    func timecodeString(_ seconds: Double) -> String {
        timecodeMilliseconds
            ? String(format: "%.0f ms", max(0, seconds) * 1000)
            : VideoPlaybackEngine.format(seconds: seconds, fps: timelineFPS)
    }

    /// Unique keyframe positions as 0...1 fractions of a clip's duration, across transform/opacity channels.
    func clipKeyframeFractions(clipId: UInt64, duration: Double) -> [Double] {
        guard let project, duration > 0 else { return [] }
        let channels = ["pos_x", "pos_y", "scale_x", "scale_y", "rotation_deg", "opacity"]
        var uniqueTicks = Set<Int64>()
        for channel in channels {
            if let keys = try? project.keyframes(id: clipId, channel: channel) {
                for key in keys { uniqueTicks.insert(key.timeTicks) }
            }
        }
        return uniqueTicks.sorted().map { ticks in
            min(max((Double(ticks) / nuruTicksPerSecond) / duration, 0), 1)
        }
    }
}

struct RulerBookmarks: View {
    let bookmarks: [BookmarkInfo]
    let total: Double
    let contentW: CGFloat
    let palette: NuruPalette
    let onSeek: (Double) -> Void
    let onRemove: (UInt64) -> Void

    var body: some View {
        ForEach(bookmarks, id: \.id) { b in
            let secs = Double(b.timeTicks) / nuruTicksPerSecond
            let x = CGFloat(min(max(secs / max(total, 0.01), 0), 1)) * contentW
            let isVO = VoiceRecorder.isVoiceoverBookmarkLabel(b.label)
            Image(systemName: isVO ? "mic.fill" : "bookmark.fill")
                .font(.system(size: 8))
                .foregroundStyle(isVO ? .cyan : palette.accentAmber)
                .offset(x: x - 4, y: 1)
                .help(b.label)
                .onTapGesture { onSeek(secs) }
                .contextMenu { Button("Remove \(b.label)") { onRemove(b.id) } }
        }
    }
}

/// On-viewer move / scale / rotate for the selected overlay layer, in
/// center-origin normalized coordinates with center/edge snapping.
struct ViewerLayerStageOverlay: View {
    let layer: VisualLayerInfo
    let aspect: Double
    let onCommit: (LayerTransform) -> Void
    @State private var live: LayerTransform?
    @State private var snapX = false
    @State private var snapY = false
    private let snap = 0.015

    private var base: LayerTransform {
        LayerTransform(posX: layer.posX, posY: layer.posY, scaleX: layer.scaleX, scaleY: layer.scaleY, rotation: layer.rotationDeg)
    }

    var body: some View {
        GeometryReader { geo in
            let stage = fit(geo.size)
            let t = live ?? base
            // shortcut: layer box assumed half the stage at scale 1 (no per-clip natural size over FFI), refine with source size.
            let box = CGSize(width: stage.width * 0.5 * t.scaleX, height: stage.height * 0.5 * t.scaleY)
            let center = CGPoint(x: geo.size.width / 2 + t.posX * stage.width, y: geo.size.height / 2 + t.posY * stage.height)
            ZStack {
                if snapX { Rectangle().fill(.cyan.opacity(0.8)).frame(width: 1, height: stage.height).position(x: geo.size.width / 2, y: geo.size.height / 2) }
                if snapY { Rectangle().fill(.cyan.opacity(0.8)).frame(width: stage.width, height: 1).position(x: geo.size.width / 2, y: geo.size.height / 2) }
                Rectangle()
                    .strokeBorder(Color.accentColor, lineWidth: 1.5)
                    .background(Color.white.opacity(0.001))
                    .frame(width: box.width, height: box.height)
                    .rotationEffect(.degrees(t.rotation))
                    .position(center)
                    .gesture(DragGesture()
                        .onChanged { v in
                            var n = base
                            n.posX = base.posX + Double(v.translation.width / stage.width)
                            n.posY = base.posY + Double(v.translation.height / stage.height)
                            snapX = abs(n.posX) < snap; snapY = abs(n.posY) < snap
                            if snapX { n.posX = 0 }
                            if snapY { n.posY = 0 }
                            n = edgeSnapped(n)
                            live = n
                        }
                        .onEnded { _ in finish() })
                Circle().fill(Color.accentColor).frame(width: 10, height: 10)
                    .position(x: center.x + box.width / 2, y: center.y + box.height / 2)
                    .gesture(DragGesture(coordinateSpace: .local)
                        .onChanged { v in
                            let dx = v.location.x - center.x, dy = v.location.y - center.y
                            let startDist = hypot(box.width, box.height) / 2 / max(t.scaleX, 0.01)
                            let ratio = max(0.05, hypot(dx, dy) / max(startDist, 1))
                            var n = base
                            n.scaleX = min(ratio, 8); n.scaleY = n.scaleX
                            n.rotation = (atan2(dy, dx) - atan2(box.height, box.width)) * 180 / .pi
                            if abs(n.rotation) < 2 { n.rotation = 0 }
                            live = n
                        }
                        .onEnded { _ in finish() })
            }
            .frame(width: geo.size.width, height: geo.size.height)
        }
    }

    private func finish() {
        if let live, live != base { onCommit(live) }
        live = nil; snapX = false; snapY = false
    }

    /// Snap layer edges to stage edges (normalized, stage spans -0.5...0.5).
    private func edgeSnapped(_ n: LayerTransform) -> LayerTransform {
        var n = n
        let hw = 0.25 * n.scaleX, hh = 0.25 * n.scaleY
        if abs(n.posX - hw - (-0.5)) < snap { n.posX = -0.5 + hw } else if abs(n.posX + hw - 0.5) < snap { n.posX = 0.5 - hw }
        if abs(n.posY - hh - (-0.5)) < snap { n.posY = -0.5 + hh } else if abs(n.posY + hh - 0.5) < snap { n.posY = 0.5 - hh }
        return n
    }

    private func fit(_ s: CGSize) -> CGSize {
        let a = max(aspect, 0.01)
        return s.width / s.height > a ? CGSize(width: s.height * a, height: s.height) : CGSize(width: s.width, height: s.width / a)
    }
}

/// Playhead diamond toggle + easing popover for one clip channel.
struct KeyframeEditorView: View {
    let project: ProjectHandle
    let clipId: UInt64
    let clipLocalTicks: Int64
    let currentValue: (String) -> Double
    var onChange: () -> Void
    @State private var channel = "opacity"
    @State private var easing = "ease_in_out"
    @State private var showEasing = false
    private let channels = ["pos_x", "pos_y", "scale_x", "scale_y", "rotation_deg", "opacity"]
    private let easings = ["linear", "ease_in", "ease_out", "ease_in_out", "overshoot", "bounce", "hold"]
    private let tol: Int64 = 600 // 5 ms

    private var existing: KeyframeInfo? {
        ((try? project.keyframes(id: clipId, channel: channel)) ?? []).first { abs($0.timeTicks - clipLocalTicks) <= tol }
    }

    var body: some View {
        HStack(spacing: 6) {
            Picker("", selection: $channel) { ForEach(channels, id: \.self) { Text($0) } }
                .labelsHidden().frame(width: 110)
            Button { toggle() } label: {
                Image(systemName: existing == nil ? "diamond" : "diamond.fill")
            }
            .help("Toggle keyframe at playhead")
            Button("Ease") { showEasing = true }
                .popover(isPresented: $showEasing) {
                    Picker("Easing", selection: $easing) { ForEach(easings, id: \.self) { Text($0) } }
                        .pickerStyle(.radioGroup).padding(10)
                        .onChange(of: easing) { _, _ in if existing != nil { set() } }
                }
            Text(String(format: "%.3f", existing?.value ?? currentValue(channel)))
                .font(NuruTypography.mono(size: 10, weight: .medium))
        }
        .controlSize(.small)
    }

    private func set() {
        try? project.setKeyframe(id: clipId, channel: channel, timeTicks: clipLocalTicks, value: currentValue(channel),
                                 easing: easing, bezierX1: 0.25, bezierY1: 0.1, bezierX2: 0.25, bezierY2: 1.0)
        onChange()
    }

    private func toggle() {
        if let k = existing {
            _ = try? project.removeKeyframe(id: clipId, channel: channel, timeTicks: k.timeTicks, tolTicks: tol)
            onChange()
        } else { set() }
    }
}
