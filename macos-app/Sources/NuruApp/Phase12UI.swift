// SPDX-License-Identifier: GPL-3.0-or-later
// Slice 12.3a: Creator/Cinema Pro bookmarks, capture frame, live reverse,
// viewer layer stage overlay and keyframe editor. Essential never shows these.

import SwiftUI
import UniformTypeIdentifiers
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
                .foregroundStyle(isVO ? palette.accentCyanText : palette.accentText)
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

// MARK: - Slice 12.3b: Local Asset Library, Handwriting Canvas & Sticker Picker

extension PlayerScreen {
    func insertSticker(_ item: LocalAssetItem, tintARGB: UInt32? = nil, duration: Double = 2.5) {
        let project = ensureProject()
        let at = max(0, engine.currentTime)
        let assetID = item.url?.path ?? item.id
        let tint = tintARGB ?? item.defaultTintARGB
        do {
            let id = try project.addSticker(
                assetId: assetID, tint: tint, at: at, duration: max(0.3, duration),
                track: .overlay(index: 0)
            )
            selectedClipID = id
            selectedClipIDs = [id]
            reloadTimeline(seekTo: at)
            statusMessage = "Added sticker \(item.name) on V2"
            scheduleAutosave()
        } catch {
            statusMessage = "Sticker: \(error.localizedDescription)"
        }
    }

    func insertHandwriting(
        strokes: [HandwritingStroke],
        drawInSeconds: Double,
        eraseOutSeconds: Double,
        duration: Double = 3.0
    ) {
        guard !strokes.isEmpty else { return }
        let project = ensureProject()
        let at = max(0, engine.currentTime)
        let spec = HandwritingOverlaySpec(
            strokes: strokes, drawInSeconds: drawInSeconds, eraseOutSeconds: eraseOutSeconds
        )
        do {
            let id = try project.addHandwriting(
                strokesJson: spec.encodeStrokesJSON(),
                drawInS: drawInSeconds,
                eraseOutS: eraseOutSeconds,
                at: at,
                duration: max(0.4, duration),
                track: .overlay(index: 1)
            )
            selectedClipID = id
            selectedClipIDs = [id]
            reloadTimeline(seekTo: at)
            statusMessage = "Added handwriting overlay (\(strokes.count) stroke\(strokes.count == 1 ? "" : "s")) on V3"
            scheduleAutosave()
        } catch {
            statusMessage = "Handwriting: \(error.localizedDescription)"
        }
    }

    func applyAssetItem(_ item: LocalAssetItem) {
        switch item.category {
        case .luts:
            if let url = item.url { loadLUTFile(url) }
        case .transitions:
            guard let project, let target = selectedVideoClip ?? clipAtPlayhead,
                  let kind = item.transitionKind else {
                statusMessage = "Select a video clip on V1 to apply \(item.name)"
                return
            }
            do {
                _ = try project.setClipTransition(id: target.id, kind: kind.rawValue, seconds: item.defaultDuration)
                reloadTimeline(seekTo: engine.currentTime)
                statusMessage = "Applied \(item.name) transition to \(target.name)"
                scheduleAutosave()
            } catch {
                statusMessage = "Transition: \(error.localizedDescription)"
            }
        case .fonts:
            if let url = item.url { LocalAssetLibrary.registerDropInFont(at: url) }
            let family = item.fontFamily ?? item.name
            titleFontFamily = family
            kineticCaptionStyle.fontFamily = family
            if !captions.isEmpty {
                engine.setOverlays(overlayItems + captionOverlayItems())
            }
            statusMessage = "Font selected: \(family)"
        case .stickers:
            insertSticker(item, duration: item.defaultDuration)
        case .sfx:
            do {
                let wavURL: URL?
                if item.source == .bundled {
                    wavURL = try LocalAssetLibrary.ensureBuiltInSFXFile(id: item.id)
                } else {
                    wavURL = item.url
                }
                guard let url = wavURL else { return }
                addAudioFile(url, trackIndex: 1, narration: false, at: engine.currentTime, inpoint: 0, exact: false)
            } catch {
                statusMessage = "SFX: \(error.localizedDescription)"
            }
        case .motionPresets:
            guard let preset = item.motionPreset else { return }
            guard let clip = selectedVideoClip ?? timeline?.clips.first(where: { $0.id == selectedClipID }),
                  case .overlay = clip.track else {
                statusMessage = "Select an overlay clip on V2+ to apply \(preset.name)"
                return
            }
            overlayMotionPresets[clip.id] = preset
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Applied motion preset \(preset.name) to \(clip.name)"
        }
    }

    func revealAssetPacksFolder() {
        let dir = LocalAssetLibrary.ensureAssetPackDirectories()
        NSWorkspace.shared.activateFileViewerSelecting([dir])
        statusMessage = "Opened AssetPacks folder"
    }
}

struct LocalAssetBrowserView: View {
    let palette: NuruPalette
    @Binding var selectedCategory: LocalAssetCategory
    @Binding var searchText: String
    let items: [LocalAssetItem]
    let onApply: (LocalAssetItem) -> Void
    let onRefresh: () -> Void
    let onRevealFolder: () -> Void

    var body: some View {
        let filtered = LocalAssetLibrary.search(query: searchText, category: selectedCategory, in: items)
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                TextField("Search assets…", text: $searchText)
                    .textFieldStyle(.roundedBorder)
                    .controlSize(.small)
                Button(action: onRefresh) {
                    Image(systemName: "arrow.clockwise").font(.system(size: 10))
                }
                .buttonStyle(.borderless)
                .help("Rescan local AssetPacks folders")
                Button(action: onRevealFolder) {
                    Image(systemName: "folder").font(.system(size: 10))
                }
                .buttonStyle(.borderless)
                .help("Reveal ~/Library/Application Support/Nuru/AssetPacks")
            }

            LazyVGrid(columns: [GridItem(.adaptive(minimum: 72), spacing: 4)], spacing: 4) {
                ForEach(LocalAssetCategory.allCases) { cat in
                    let active = selectedCategory == cat
                    Button {
                        selectedCategory = cat
                    } label: {
                        HStack(spacing: 3) {
                            Image(systemName: cat.systemImage).font(.system(size: 9))
                            Text(cat.displayName)
                                .font(NuruTypography.ui(size: 9.5, weight: active ? .bold : .medium))
                                .lineLimit(1)
                        }
                        .padding(.horizontal, 6)
                        .padding(.vertical, 3)
                        .frame(maxWidth: .infinity)
                        .foregroundStyle(active ? palette.accentOnAmber : palette.textSecondary)
                        .background(active ? palette.accentAmber : palette.surfaceElevated)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                    }
                    .buttonStyle(.plain)
                }
            }

            if filtered.isEmpty {
                Text("No \(selectedCategory.displayName) found. Drop files into AssetPacks/\(selectedCategory.rawValue).")
                    .font(NuruTypography.ui(size: 10))
                    .foregroundStyle(palette.textMuted)
                    .padding(.vertical, 6)
            } else {
                ScrollView {
                    LazyVStack(spacing: 4) {
                        ForEach(filtered.prefix(60)) { item in
                            HStack(spacing: 6) {
                                Image(systemName: item.systemSymbol ?? selectedCategory.systemImage)
                                    .font(.system(size: 11))
                                    .foregroundStyle(palette.accentText)
                                    .frame(width: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text(item.name)
                                        .font(NuruTypography.ui(size: 10.5, weight: .semibold))
                                        .foregroundStyle(palette.textPrimary)
                                        .lineLimit(1)
                                    Text(item.subtitle)
                                        .font(NuruTypography.mono(size: 8.5))
                                        .foregroundStyle(palette.textMuted)
                                        .lineLimit(1)
                                }
                                Spacer(minLength: 4)
                                Button(actionLabel(for: item.category)) {
                                    onApply(item)
                                }
                                .controlSize(.mini)
                                .buttonStyle(.bordered)
                            }
                            .padding(.horizontal, 6)
                            .padding(.vertical, 4)
                            .background(palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 5))
                        }
                    }
                }
                .frame(maxHeight: 220)
            }
        }
    }

    private func actionLabel(for category: LocalAssetCategory) -> String {
        switch category {
        case .luts, .transitions, .fonts, .motionPresets: return "Apply"
        case .stickers, .sfx: return "Add"
        }
    }
}

struct HandwritingCanvasSheet: View {
    let palette: NuruPalette
    let onInsert: (_ strokes: [HandwritingStroke], _ drawIn: Double, _ eraseOut: Double, _ duration: Double) -> Void
    let onClose: () -> Void

    @State private var strokes: [HandwritingStroke] = []
    @State private var activePoints: [HandwritingPoint] = []
    @State private var selectedColorARGB: UInt32 = 0xFFFF_D60A
    @State private var lineWidth: Double = 7.0
    @State private var drawInSeconds: Double = 0.8
    @State private var eraseOutSeconds: Double = 0.4
    @State private var duration: Double = 3.0

    private let paletteSwatches: [(String, UInt32)] = [
        ("Amber", 0xFFFF_D60A),
        ("White", 0xFFFF_FFFF),
        ("Coral", 0xFFFF_5A4C),
        ("Cyan", 0xFF5A_C8FA),
        ("Green", 0xFF34_C759),
    ]

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Handwriting Overlay")
                    .font(NuruTypography.heading(size: 15, weight: .bold))
                Spacer()
                Text("Draws progressively on V3 at the playhead")
                    .font(NuruTypography.ui(size: 11))
                    .foregroundStyle(.secondary)
            }

            HStack(spacing: 10) {
                HStack(spacing: 5) {
                    ForEach(paletteSwatches, id: \.1) { name, argb in
                        Button {
                            selectedColorARGB = argb
                        } label: {
                            Circle()
                                .fill(Color(argb: argb))
                                .frame(width: 18, height: 18)
                                .overlay(
                                    Circle().strokeBorder(Color.white, lineWidth: selectedColorARGB == argb ? 2 : 0)
                                )
                        }
                        .buttonStyle(.plain)
                        .help(name)
                    }
                }
                Divider().frame(height: 16)
                Text("Width").font(.caption)
                Slider(value: $lineWidth, in: 2...22, step: 1).frame(width: 90)
                Text("\(Int(lineWidth)) px").font(NuruTypography.mono(size: 10))
                Spacer()
                Button("Undo Stroke") {
                    if !strokes.isEmpty { strokes.removeLast() }
                }
                .disabled(strokes.isEmpty)
                Button("Erase All") {
                    strokes.removeAll()
                    activePoints.removeAll()
                }
                .disabled(strokes.isEmpty && activePoints.isEmpty)
            }
            .controlSize(.small)

            GeometryReader { geo in
                ZStack {
                    RoundedRectangle(cornerRadius: 8)
                        .fill(Color(nuruHex: "#11100F"))
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .strokeBorder(palette.borderHairline, lineWidth: 1)
                        )
                    Canvas { ctx, size in
                        let all = strokes + (activePoints.isEmpty ? [] : [HandwritingStroke(points: activePoints, colorARGB: selectedColorARGB, lineWidth: lineWidth)])
                        for s in all where !s.points.isEmpty {
                            var path = Path()
                            let first = CGPoint(x: s.points[0].x * size.width, y: s.points[0].y * size.height)
                            path.move(to: first)
                            for pt in s.points.dropFirst() {
                                path.addLine(to: CGPoint(x: pt.x * size.width, y: pt.y * size.height))
                            }
                            ctx.stroke(
                                path,
                                with: .color(Color(argb: s.colorARGB)),
                                style: StrokeStyle(lineWidth: CGFloat(s.lineWidth * (size.height / 540.0)), lineCap: .round, lineJoin: .round)
                            )
                        }
                    }
                }
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            let nx = min(max(value.location.x / max(geo.size.width, 1), 0), 1)
                            let ny = min(max(value.location.y / max(geo.size.height, 1), 0), 1)
                            activePoints.append(HandwritingPoint(x: nx, y: ny))
                        }
                        .onEnded { _ in
                            if !activePoints.isEmpty {
                                strokes.append(HandwritingStroke(
                                    points: activePoints,
                                    colorARGB: selectedColorARGB,
                                    lineWidth: lineWidth
                                ))
                                activePoints.removeAll()
                            }
                        }
                )
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .frame(maxWidth: .infinity)

            HStack(spacing: 14) {
                HStack(spacing: 4) {
                    Text("Draw-in").font(.caption)
                    Slider(value: $drawInSeconds, in: 0...2.5, step: 0.1).frame(width: 90)
                    Text(String(format: "%.1fs", drawInSeconds)).font(NuruTypography.mono(size: 10))
                }
                HStack(spacing: 4) {
                    Text("Erase-out").font(.caption)
                    Slider(value: $eraseOutSeconds, in: 0...2.0, step: 0.1).frame(width: 90)
                    Text(String(format: "%.1fs", eraseOutSeconds)).font(NuruTypography.mono(size: 10))
                }
                HStack(spacing: 4) {
                    Text("Duration").font(.caption)
                    Slider(value: $duration, in: 1...10, step: 0.5).frame(width: 90)
                    Text(String(format: "%.1fs", duration)).font(NuruTypography.mono(size: 10))
                }
            }
            .controlSize(.small)

            HStack {
                Spacer()
                Button("Cancel", action: onClose).keyboardShortcut(.cancelAction)
                Button("Insert Overlay") {
                    onInsert(strokes, drawInSeconds, eraseOutSeconds, duration)
                    onClose()
                }
                .buttonStyle(.borderedProminent)
                .disabled(strokes.isEmpty)
            }
        }
        .padding(18)
        .frame(width: 640)
    }
}

struct StickerPickerSheet: View {
    let palette: NuruPalette
    let stickers: [LocalAssetItem]
    let onInsert: (_ item: LocalAssetItem, _ tintARGB: UInt32, _ duration: Double) -> Void
    let onRevealFolder: () -> Void
    let onClose: () -> Void

    @State private var query = ""
    @State private var tintARGB: UInt32 = 0
    @State private var duration: Double = 2.5

    private let tints: [(String, UInt32)] = [
        ("Auto", 0),
        ("Amber", 0xFFE6_A740),
        ("White", 0xFFFF_FFFF),
        ("Red", 0xFFFF_3B30),
        ("Cyan", 0xFF5A_C8FA),
        ("Green", 0xFF34_C759),
    ]

    var body: some View {
        let filtered = LocalAssetLibrary.search(query: query, category: .stickers, in: stickers)
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Offline Stickers")
                    .font(NuruTypography.heading(size: 15, weight: .bold))
                Spacer()
                Button("Open Drop-In Folder…", action: onRevealFolder).controlSize(.small)
            }
            HStack(spacing: 8) {
                TextField("Filter stickers…", text: $query)
                    .textFieldStyle(.roundedBorder)
                Picker("Tint", selection: $tintARGB) {
                    ForEach(tints, id: \.1) { name, code in
                        Text(name).tag(code)
                    }
                }
                .frame(width: 130)
                Text("Dur").font(.caption)
                Slider(value: $duration, in: 0.5...8.0, step: 0.5).frame(width: 90)
                Text(String(format: "%.1fs", duration)).font(NuruTypography.mono(size: 10))
            }
            .controlSize(.small)

            ScrollView {
                LazyVGrid(columns: [GridItem(.adaptive(minimum: 112), spacing: 8)], spacing: 8) {
                    ForEach(filtered) { item in
                        let effectiveTint = tintARGB == 0 ? item.defaultTintARGB : tintARGB
                        Button {
                            onInsert(item, effectiveTint, duration)
                            onClose()
                        } label: {
                            VStack(spacing: 6) {
                                if let cg = LocalAssetLibrary.renderStickerCGImage(
                                    assetID: item.url?.path ?? item.id,
                                    tintARGB: effectiveTint,
                                    size: 128
                                ) {
                                    Image(decorative: cg, scale: 2)
                                        .resizable()
                                        .scaledToFit()
                                        .frame(width: 64, height: 44)
                                } else {
                                    Image(systemName: item.systemSymbol ?? "star.fill")
                                        .font(.system(size: 24))
                                        .frame(width: 64, height: 44)
                                }
                                Text(item.name)
                                    .font(NuruTypography.ui(size: 10.5, weight: .semibold))
                                    .foregroundStyle(palette.textPrimary)
                                    .lineLimit(1)
                                Text(item.subtitle)
                                    .font(NuruTypography.mono(size: 8.5))
                                    .foregroundStyle(palette.textMuted)
                                    .lineLimit(1)
                            }
                            .padding(8)
                            .frame(maxWidth: .infinity)
                            .background(palette.surfaceElevated)
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                            .overlay(RoundedRectangle(cornerRadius: 6).strokeBorder(palette.borderHairline, lineWidth: 1))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
            .frame(height: 300)

            HStack {
                Spacer()
                Button("Close", action: onClose).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(width: 560)
    }
}

private extension Color {
    init(argb: UInt32) {
        let a = Double((argb >> 24) & 0xFF) / 255.0
        let r = Double((argb >> 16) & 0xFF) / 255.0
        let g = Double((argb >> 8) & 0xFF) / 255.0
        let b = Double(argb & 0xFF) / 255.0
        self.init(.sRGB, red: r, green: g, blue: b, opacity: a)
    }
}

// MARK: - Slice 12.5: 2-Pass Vision Stabilization & Hybrid Super Resolution UI

extension PlayerScreen {
    var activeVideoClipForFX: ClipInfo? {
        if let sel = selectedVideoClip, sel.kind == "media" { return sel }
        if let playhead = clipAtPlayhead, playhead.kind == "media" { return playhead }
        return videoClips.first(where: { $0.kind == "media" })
    }

    var active2PassCacheData: StabilizationCacheData? {
        guard let key = activeVideoClipForFX?.stabilizationCacheKey else { return nil }
        return StabilizationCacheStore.shared.load(cacheKey: key)
    }

    var activeUpscaleMode: UpscaleMode {
        if let clip = activeVideoClipForFX {
            return UpscaleMode(coreName: clip.upscaleMode)
        }
        return engine.renderParameters.upscaleMode
    }

    func analyze2PassVisionStabilization() {
        guard shellLayout.experienceMode != .essential else { return }
        guard !visionStabAnalyzing else { return }
        guard let clip = activeVideoClipForFX, let path = clip.path else {
            statusMessage = "Select a video clip for 2-Pass Vision stabilization"
            return
        }
        let url = URL(fileURLWithPath: path)
        let cancel = SpeechCancel()
        visionStabCancel = cancel
        visionStabAnalyzing = true
        visionStabProgress = 0
        visionStabStatus = "Analyzing ~640×360 Vision path…"
        let smoothing = visionStabSmoothing
        let clipID = clip.id
        let playhead = engine.currentTime

        visionStabTask = Task {
            do {
                let data = try await VisionStabilizer2Pass.analyze(
                    url: url,
                    smoothingStrength: smoothing,
                    cancelFlag: cancel,
                    progress: { frac in
                        Task { @MainActor in
                            self.visionStabProgress = frac
                        }
                    }
                )
                await MainActor.run {
                    visionStabAnalyzing = false
                    visionStabCancel = nil
                    visionStabProgress = 1.0
                    if let project {
                        try? project.setClipStabilizationCache(id: clipID, cacheKey: data.cacheKey)
                        reloadTimeline(seekTo: playhead)
                        scheduleAutosave()
                    }
                    let zoomText = String(format: "%.2f×", data.requiredZoom)
                    let cropText = String(format: "%.1f%%", data.cropPercent)
                    visionStabStatus = "Cached · Zoom \(zoomText) (crop \(cropText)/side)"
                    statusMessage = "2-Pass Vision Stab ready · zoom \(zoomText)"
                }
            } catch {
                await MainActor.run {
                    visionStabAnalyzing = false
                    visionStabCancel = nil
                    visionStabProgress = 0
                    if error is VisionStabilizerError, (error as? VisionStabilizerError) == .cancelled {
                        visionStabStatus = "Cancelled"
                        statusMessage = "2-Pass Vision Stab cancelled"
                    } else {
                        visionStabStatus = "Failed: \(error.localizedDescription)"
                        statusMessage = "2-Pass Vision Stab failed: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    func cancel2PassVisionStabilization() {
        visionStabCancel?.cancel()
        visionStabTask?.cancel()
        visionStabAnalyzing = false
        visionStabStatus = "Cancelled"
    }

    func resmooth2PassVisionStabilization(_ strength: Double) {
        visionStabSmoothing = strength
        guard let clip = activeVideoClipForFX,
              let key = clip.stabilizationCacheKey,
              let existing = StabilizationCacheStore.shared.load(cacheKey: key) else { return }
        let updated = VisionStabilizer2Pass.resmooth(data: existing, smoothingStrength: strength)
        try? StabilizationCacheStore.shared.save(updated)
        reloadTimeline(seekTo: engine.currentTime)
        visionStabStatus = String(
            format: "Cached · Zoom %.2f× (crop %.1f%%/side)",
            updated.requiredZoom, updated.cropPercent
        )
        scheduleAutosave()
    }

    func clear2PassVisionStabilization() {
        if let clip = activeVideoClipForFX {
            if let key = clip.stabilizationCacheKey {
                StabilizationCacheStore.shared.remove(cacheKey: key)
            }
            try? project?.setClipStabilizationCache(id: clip.id, cacheKey: nil)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        }
        visionStabStatus = "Cleared"
        statusMessage = "2-Pass stabilization cache cleared"
    }

    func clearAll2PassStabilizationCaches() {
        StabilizationCacheStore.shared.clearAll()
        if let clips = timeline?.clips, let project {
            for c in clips where c.stabilizationCacheKey != nil {
                try? project.setClipStabilizationCache(id: c.id, cacheKey: nil)
            }
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        }
        visionStabStatus = "All caches cleared"
        statusMessage = "Cleared StabilizationCache"
    }

    func setActiveClipUpscaleMode(_ mode: UpscaleMode) {
        guard shellLayout.experienceMode != .essential else { return }
        engine.renderParameters.upscaleMode = mode
        if let clip = activeVideoClipForFX, let project {
            try? project.setClipUpscaleMode(id: clip.id, mode: mode.rawValue)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        }
        coreMLUpscaleStatus = SuperResolutionUpscaler.coreMLStatus()
        if mode == .coreMl2x && !coreMLUpscaleStatus.isReady {
            statusMessage = "Super Resolution: CoreML 2× selected (no .mlpackage installed; using Fast Spatial 2× fallback)"
        } else {
            statusMessage = "Super Resolution: \(mode.displayName)"
        }
    }

    func importCoreMLUpscaleModel() {
        let panel = NSOpenPanel()
        panel.title = "Import CoreML 2× Upscale Model (.mlpackage / .mlmodelc)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let types = ["mlpackage", "mlmodelc"].compactMap { UTType(filenameExtension: $0) }
        if !types.isEmpty { panel.allowedContentTypes = types }
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        do {
            let dest = try SuperResolutionUpscaler.importCoreMLModel(from: url)
            coreMLUpscaleStatus = SuperResolutionUpscaler.coreMLStatus()
            statusMessage = "Imported CoreML upscaler: \(dest.lastPathComponent)"
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    var visionStabAndUpscaleInspectorSection: some View {
        let cached = active2PassCacheData
        let cacheCount = StabilizationCacheStore.shared.cachedFileCount()
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("2-PASS VISION STAB")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                if let cached {
                    Text(String(format: "Zoom %.2f× · %.1f%%", cached.requiredZoom, cached.cropPercent))
                        .font(NuruTypography.mono(size: 9, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                } else {
                    Text("Cache: \(cacheCount)")
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                }
            }

            HStack {
                Text("Smooth")
                    .font(NuruTypography.ui(size: 10, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                Slider(
                    value: Binding(
                        get: { visionStabSmoothing },
                        set: { resmooth2PassVisionStabilization($0) }
                    ),
                    in: 0.1...1.0,
                    step: 0.05
                )
                .controlSize(.mini)
                .tint(palette.accentAmber)
                Text("\(Int((visionStabSmoothing * 100).rounded()))%")
                    .font(NuruTypography.mono(size: 9.5, weight: .medium))
                    .foregroundStyle(palette.textPrimary)
                    .frame(width: 32, alignment: .trailing)
            }

            if visionStabAnalyzing {
                HStack(spacing: 6) {
                    ProgressView(value: visionStabProgress)
                        .controlSize(.small)
                    Button("Cancel") { cancel2PassVisionStabilization() }
                        .controlSize(.mini)
                }
            } else {
                HStack(spacing: 6) {
                    Button(cached == nil ? "Analyze 2-Pass" : "Re-Analyze") {
                        analyze2PassVisionStabilization()
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .disabled(activeVideoClipForFX == nil)

                    Button("Clear") {
                        clear2PassVisionStabilization()
                    }
                    .controlSize(.small)
                    .disabled(cached == nil)
                }
            }

            if let status = visionStabStatus {
                Text(status)
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            } else if cacheCount > 0 {
                Button("Clear All Cache (\(cacheCount))") {
                    clearAll2PassStabilizationCaches()
                }
                .font(NuruTypography.ui(size: 9.5))
                .buttonStyle(.borderless)
            }
        }

        NuruHairline(palette: palette)

        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("SUPER RESOLUTION")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Text(SuperResolutionUpscaler.isMetalFXSupported ? "MetalFX" : "Bicubic")
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textMuted)
            }

            Picker("Super Resolution", selection: Binding(
                get: { activeUpscaleMode },
                set: { setActiveClipUpscaleMode($0) }
            )) {
                Text("Off").tag(UpscaleMode.off)
                Text("Fast Spatial 2× (MetalFX)").tag(UpscaleMode.metalFx2x)
                Text("CoreML 2× (Local .mlpackage)").tag(UpscaleMode.coreMl2x)
            }
            .labelsHidden()
            .controlSize(.small)

            if activeUpscaleMode == .coreMl2x {
                HStack(spacing: 6) {
                    Text(coreMLUpscaleStatus.summary)
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(coreMLUpscaleStatus.isReady ? palette.accentOkText : palette.textMuted)
                        .lineLimit(2)
                    Spacer(minLength: 4)
                    Button("Import .mlpackage…") {
                        importCoreMLUpscaleModel()
                    }
                    .controlSize(.mini)
                }
            }
        }
    }
}

// MARK: - Slice 12.6: On-Device Vision Magic Mask & Magic Remover UI

extension PlayerScreen {
    var activeClipAIMaskInfo: AiMaskInfo? {
        activeVideoClipForFX?.aiMask
    }

    var activeAIMaskMode: AiMaskModeKind {
        if let info = activeClipAIMaskInfo {
            return AiMaskModeKind(coreName: info.mode)
        }
        return magicMaskMode
    }

    var activeAIMaskFeather: Float {
        activeClipAIMaskInfo?.feather ?? magicMaskFeather
    }

    var activeAIMaskInvert: Bool {
        activeClipAIMaskInfo?.invert ?? magicMaskInvert
    }

    func setActiveClipAIMaskMode(_ mode: AiMaskModeKind) {
        guard shellLayout.experienceMode != .essential else { return }
        magicMaskMode = mode
        guard let clip = activeVideoClipForFX, let project else { return }
        if mode == .off {
            try? project.setClipAiMask(id: clip.id, mask: nil)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
            magicMaskStatus = "Off"
            return
        }
        let existingKey = clip.aiMask?.cacheKey
        let fallbackKey = clip.path.map { MagicMaskCacheStore.makeCacheKey(for: URL(fileURLWithPath: $0)) } ?? ""
        let cacheKey = (existingKey?.isEmpty == false ? existingKey! : fallbackKey)
        if !cacheKey.isEmpty && MagicMaskCacheStore.shared.exists(cacheKey: cacheKey) {
            let info = AiMaskInfo(
                mode: mode.rawValue,
                cacheKey: cacheKey,
                feather: activeAIMaskFeather,
                invert: activeAIMaskInvert,
                temporalSmoothing: UInt8(VisionMaskEngine.defaultTemporalWindow)
            )
            try? project.setClipAiMask(id: clip.id, mask: info)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
            magicMaskStatus = "\(mode.displayName) · Cached"
        } else {
            magicMaskStatus = "Select ROI & click Analyze Mask"
        }
    }

    func updateActiveAIMaskParams(feather: Float? = nil, invert: Bool? = nil) {
        guard shellLayout.experienceMode != .essential else { return }
        if let feather { magicMaskFeather = min(max(feather, 0), 1) }
        if let invert { magicMaskInvert = invert }
        guard let clip = activeVideoClipForFX,
              let current = clip.aiMask,
              let project else { return }
        let updated = AiMaskInfo(
            mode: current.mode,
            cacheKey: current.cacheKey,
            feather: feather ?? current.feather,
            invert: invert ?? current.invert,
            temporalSmoothing: current.temporalSmoothing
        )
        try? project.setClipAiMask(id: clip.id, mask: updated)
        reloadTimeline(seekTo: engine.currentTime)
        scheduleAutosave()
    }

    func analyzeMagicMask(forceReanalyze: Bool = true) {
        guard shellLayout.experienceMode != .essential else { return }
        guard !magicMaskAnalyzing else { return }
        guard let clip = activeVideoClipForFX, let path = clip.path else {
            statusMessage = "Select a video clip for Vision Magic Mask"
            return
        }
        let targetMode: AiMaskModeKind = activeAIMaskMode == .off ? .magicMask : activeAIMaskMode
        magicMaskMode = targetMode
        let url = URL(fileURLWithPath: path)
        let cancel = SpeechCancel()
        magicMaskCancel = cancel
        magicMaskAnalyzing = true
        magicMaskProgress = 0
        magicMaskStatus = "Tracking ROI & generating Vision mask…"
        let roi = magicMaskROI
        let feather = activeAIMaskFeather
        let invert = activeAIMaskInvert
        let clipID = clip.id
        let playhead = engine.currentTime

        magicMaskTask = Task {
            do {
                let result = try await VisionMaskEngine.analyze(
                    url: url,
                    roiNorm: roi,
                    temporalSmoothing: VisionMaskEngine.defaultTemporalWindow,
                    forceReanalyze: forceReanalyze,
                    cancelFlag: cancel,
                    progress: { frac in
                        Task { @MainActor in
                            self.magicMaskProgress = frac
                        }
                    }
                )
                await MainActor.run {
                    magicMaskAnalyzing = false
                    magicMaskCancel = nil
                    magicMaskProgress = 1.0
                    if let project {
                        let info = AiMaskInfo(
                            mode: targetMode.rawValue,
                            cacheKey: result.cacheKey,
                            feather: feather,
                            invert: invert,
                            temporalSmoothing: UInt8(VisionMaskEngine.defaultTemporalWindow)
                        )
                        try? project.setClipAiMask(id: clipID, mask: info)
                        reloadTimeline(seekTo: playhead)
                        scheduleAutosave()
                    }
                    let engineTag = result.usedCoreML ? "CoreML" : "Vision"
                    magicMaskStatus = "Cached · \(result.width)×\(result.height) (\(result.frameCount)f · \(engineTag))"
                    statusMessage = "\(targetMode.displayName) ready · \(result.frameCount) frames"
                }
            } catch {
                await MainActor.run {
                    magicMaskAnalyzing = false
                    magicMaskCancel = nil
                    magicMaskProgress = 0
                    if (error as? MagicMaskError) == .cancelled {
                        magicMaskStatus = "Cancelled"
                        statusMessage = "Magic Mask cancelled"
                    } else {
                        magicMaskStatus = "Failed: \(error.localizedDescription)"
                        statusMessage = "Magic Mask failed: \(error.localizedDescription)"
                    }
                }
            }
        }
    }

    func cancelMagicMaskAnalysis() {
        magicMaskCancel?.cancel()
        magicMaskTask?.cancel()
        magicMaskAnalyzing = false
        magicMaskStatus = "Cancelled"
    }

    func clearMagicMaskForClip() {
        if let clip = activeVideoClipForFX {
            if let key = clip.aiMask?.cacheKey {
                MagicMaskCacheStore.shared.remove(cacheKey: key)
            }
            try? project?.setClipAiMask(id: clip.id, mask: nil)
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        }
        magicMaskMode = .off
        magicMaskStatus = "Cleared"
        statusMessage = "Magic Mask cache cleared"
    }

    func clearAllMagicMaskCaches() {
        MagicMaskCacheStore.shared.clearAll()
        if let clips = timeline?.clips, let project {
            for c in clips where c.aiMask != nil {
                try? project.setClipAiMask(id: c.id, mask: nil)
            }
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        }
        magicMaskMode = .off
        magicMaskStatus = "All caches cleared"
        statusMessage = "Cleared MagicMaskCache"
    }

    func importCoreMLMagicMaskModel() {
        let panel = NSOpenPanel()
        panel.title = "Import CoreML Magic Mask Model (.mlpackage / .mlmodelc)"
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        let types = ["mlpackage", "mlmodelc"].compactMap { UTType(filenameExtension: $0) }
        if !types.isEmpty { panel.allowedContentTypes = types }
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        do {
            let dest = try VisionMaskEngine.importCoreMLModel(from: url)
            coreMLMagicMaskStatus = VisionMaskEngine.coreMLStatus()
            statusMessage = "Imported CoreML mask model: \(dest.lastPathComponent)"
        } catch {
            statusMessage = "Import failed: \(error.localizedDescription)"
        }
    }

    @ViewBuilder
    var magicMaskInspectorSection: some View {
        let clipMask = activeClipAIMaskInfo
        let hasCache = clipMask.map { MagicMaskCacheStore.shared.exists(cacheKey: $0.cacheKey) } ?? false
        let cacheCount = MagicMaskCacheStore.shared.cachedFileCount()
        VStack(alignment: .leading, spacing: 6) {
            HStack(spacing: 6) {
                Text("MAGIC MASK & REMOVER")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.textMuted)
                Spacer()
                Text(hasCache ? "Cached" : "Cache: \(cacheCount)")
                    .font(NuruTypography.mono(size: 9, weight: hasCache ? .semibold : .regular))
                    .foregroundStyle(hasCache ? palette.accentText : palette.textMuted)
            }

            Picker("Mask Mode", selection: Binding(
                get: { activeAIMaskMode },
                set: { setActiveClipAIMaskMode($0) }
            )) {
                ForEach(AiMaskModeKind.allCases, id: \.self) { m in
                    Text(m.displayName).tag(m)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .controlSize(.small)

            if activeAIMaskMode != .off || hasCache {
                HStack(spacing: 6) {
                    Text(String(
                        format: "ROI %.0f%%,%.0f%% %.0f×%.0f%%",
                        magicMaskROI.minX * 100, magicMaskROI.minY * 100,
                        magicMaskROI.width * 100, magicMaskROI.height * 100
                    ))
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textSecondary)
                    Spacer()
                    Button("Center") {
                        magicMaskROI = CGRect(x: 0.25, y: 0.20, width: 0.50, height: 0.60)
                    }
                    .controlSize(.mini)
                    Button("Full") {
                        magicMaskROI = CGRect(x: 0.05, y: 0.05, width: 0.90, height: 0.90)
                    }
                    .controlSize(.mini)
                }

                HStack(spacing: 6) {
                    Text("X")
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textMuted)
                    Slider(value: Binding(
                        get: { Double(magicMaskROI.minX) },
                        set: { v in
                            let x = min(max(v, 0), 0.9)
                            let w = min(magicMaskROI.width, 1.0 - x)
                            magicMaskROI = CGRect(x: x, y: magicMaskROI.minY, width: max(0.05, w), height: magicMaskROI.height)
                        }
                    ), in: 0...0.85, step: 0.02)
                    .controlSize(.mini)
                    Text("Y")
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textMuted)
                    Slider(value: Binding(
                        get: { Double(magicMaskROI.minY) },
                        set: { v in
                            let y = min(max(v, 0), 0.9)
                            let h = min(magicMaskROI.height, 1.0 - y)
                            magicMaskROI = CGRect(x: magicMaskROI.minX, y: y, width: magicMaskROI.width, height: max(0.05, h))
                        }
                    ), in: 0...0.85, step: 0.02)
                    .controlSize(.mini)
                }

                HStack(spacing: 6) {
                    Text("W")
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textMuted)
                    Slider(value: Binding(
                        get: { Double(magicMaskROI.width) },
                        set: { w in
                            magicMaskROI = CGRect(
                                x: magicMaskROI.minX, y: magicMaskROI.minY,
                                width: min(max(w, 0.08), 1.0 - magicMaskROI.minX),
                                height: magicMaskROI.height
                            )
                        }
                    ), in: 0.08...1.0, step: 0.02)
                    .controlSize(.mini)
                    Text("H")
                        .font(NuruTypography.mono(size: 8.5))
                        .foregroundStyle(palette.textMuted)
                    Slider(value: Binding(
                        get: { Double(magicMaskROI.height) },
                        set: { h in
                            magicMaskROI = CGRect(
                                x: magicMaskROI.minX, y: magicMaskROI.minY,
                                width: magicMaskROI.width,
                                height: min(max(h, 0.08), 1.0 - magicMaskROI.minY)
                            )
                        }
                    ), in: 0.08...1.0, step: 0.02)
                    .controlSize(.mini)
                }

                HStack {
                    Text("Feather")
                        .font(NuruTypography.ui(size: 10, weight: .medium))
                        .foregroundStyle(palette.textSecondary)
                    Slider(
                        value: Binding(
                            get: { Double(activeAIMaskFeather) },
                            set: { updateActiveAIMaskParams(feather: Float($0)) }
                        ),
                        in: 0...1.0,
                        step: 0.02
                    )
                    .controlSize(.mini)
                    .tint(palette.accentAmber)
                    Text("\(Int((activeAIMaskFeather * 100).rounded()))%")
                        .font(NuruTypography.mono(size: 9.5, weight: .medium))
                        .foregroundStyle(palette.textPrimary)
                        .frame(width: 32, alignment: .trailing)
                }

                Toggle("Invert Mask", isOn: Binding(
                    get: { activeAIMaskInvert },
                    set: { updateActiveAIMaskParams(invert: $0) }
                ))
                .controlSize(.mini)
                .font(NuruTypography.ui(size: 10))
            }

            if magicMaskAnalyzing {
                HStack(spacing: 6) {
                    ProgressView(value: magicMaskProgress)
                        .controlSize(.small)
                    Button("Cancel") { cancelMagicMaskAnalysis() }
                        .controlSize(.mini)
                }
            } else {
                HStack(spacing: 6) {
                    Button(hasCache ? "Re-Analyze Mask" : "Analyze Mask") {
                        analyzeMagicMask(forceReanalyze: true)
                    }
                    .controlSize(.small)
                    .frame(maxWidth: .infinity)
                    .disabled(activeVideoClipForFX == nil)

                    Button("Clear") {
                        clearMagicMaskForClip()
                    }
                    .controlSize(.small)
                    .disabled(!hasCache && clipMask == nil)
                }
            }

            HStack(spacing: 6) {
                Text(coreMLMagicMaskStatus.summary)
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(coreMLMagicMaskStatus.isReady ? palette.accentOkText : palette.textMuted)
                    .lineLimit(2)
                Spacer(minLength: 4)
                Button("Import .mlpackage…") {
                    importCoreMLMagicMaskModel()
                }
                .controlSize(.mini)
            }

            if let status = magicMaskStatus {
                Text(status)
                    .font(NuruTypography.mono(size: 8.5))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
            } else if cacheCount > 0 {
                Button("Clear All Masks (\(cacheCount))") {
                    clearAllMagicMaskCaches()
                }
                .font(NuruTypography.ui(size: 9.5))
                .buttonStyle(.borderless)
            }
        }
    }
}
