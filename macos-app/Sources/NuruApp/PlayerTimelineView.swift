// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 8.6: Editroom-inspired stacked multi-track video & audio timeline.
// Preserves effectRow, titleSheet, choosePiPImage, chooseAudio, addAudioFile,
// and setClipSpeed extensions expected by PlayerScreen & ModularShellViews.

import AppKit
import AVFoundation
import CoreGraphics
import ImageIO
import NuruCore
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

extension PlayerScreen {
    // MARK: - Editroom-style Stacked Track List

    /// Visible video tracks top-down (`Vn ... V2, V1`). Empty tracks collapse
    /// until needed; `showUnusedTracks` reveals them when adding a track.
    var visibleVideoTrackSlots: [TrackSlot] {
        let count = max(1, Int(timeline?.visibleVideoTracks ?? 2))
        var slots: [TrackSlot] = []
        if count > 1 {
            for idx in stride(from: count - 2, through: 0, by: -1) {
                slots.append(.overlay(index: UInt32(idx)))
            }
        }
        slots.append(.video)
        guard !showUnusedTracks else { return slots }
        let used = Set((timeline?.clips ?? []).map(\.track))
        return slots.filter { $0 == .video || used.contains($0) }
    }

    /// Visible audio tracks top-down (`A1, A2, ...`, plus `N` when narration has clips).
    var visibleAudioTrackSlots: [TrackSlot] {
        let count = max(1, Int(timeline?.visibleAudioTracks ?? 2))
        let all = (0..<count).map { TrackSlot.audio(index: UInt32($0)) }
        var slots: [TrackSlot]
        if showUnusedTracks {
            slots = all
        } else {
            let used = Set((timeline?.clips ?? []).map(\.track))
            let usedSlots = all.filter { used.contains($0) }
            slots = usedSlots.isEmpty ? [.audio(index: 0)] : usedSlots
        }
        let hasNarration = (timeline?.clips ?? []).contains { $0.track == .narration }
        if hasNarration {
            slots.append(.narration)
        }
        return slots
    }

    var allOrderedTrackSlots: [TrackSlot] {
        visibleVideoTrackSlots + visibleAudioTrackSlots
    }

    // MARK: - Timeline Container

    func timelineWheelHandler() -> (Double, Double, NSEvent.ModifierFlags) -> Bool {
        { dx, dy, flags in
            let delta = ScrollWheelMath.dominant(dx: dx, dy: dy)
            guard abs(delta) > 0.0001 else { return false }
            if flags.contains(.command) || flags.contains(.control) || flags.contains(.shift) {
                setTimelineZoom(ScrollWheelMath.zoom(value: timelineZoom, delta: delta, in: 1...20))
                statusMessage = String(format: "Timeline zoom %.1f×", timelineZoom)
                return true
            }
            if abs(dx) > abs(dy), timelineZoom > 1.01 {
                let span = 1.0 / timelineZoom
                timelineScrollFraction = min(max(timelineScrollFraction - dx * 0.01, 0), max(0, 1.0 - span))
                return true
            }
            guard engine.hasMedia || timeline != nil else { return false }
            let step = flags.contains(.option) ? 0.1 : 0.5
            scrubTimeline(to: engine.livePlaybackTime + delta * step)
            return true
        }
    }

    var timelineBar: some View {
        let videoSlots = visibleVideoTrackSlots
        let audioSlots = visibleAudioTrackSlots
        let videoRowH: CGFloat = timelineExpanded ? 54 : 42
        let audioRowH: CGFloat = timelineExpanded ? 44 : 34
        let rulerH: CGFloat = 16
        let footerH: CGFloat = 18
        let dividerH: CGFloat = 1
        let tracksH = CGFloat(videoSlots.count) * videoRowH + dividerH + CGFloat(audioSlots.count) * audioRowH
        let contentH = min(max(tracksH, 76), timelineExpanded ? 360 : 180)
        let total = max(timeline?.duration ?? 0, 0.01)
        let playheadFrac = timelinePlayheadFraction

        return VStack(spacing: 0) {
            timelineToolbar
            NuruHairline(palette: palette)

            if let range = rangeSelection {
                HStack(spacing: 8) {
                    Text(String(format: "Range %.2fs – %.2fs (%.2fs)", range.lowerBound, range.upperBound, range.upperBound - range.lowerBound))
                        .font(NuruTypography.mono(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                    Button("Copy Range", action: applyRangeCopy)
                    Button("Cut Range", action: applyRangeCut)
                    Button("Delete Range", action: applyRangeDelete)
                    Button("Slow 0.5×", action: { applyRangeSpeed(0.5) })
                    Button("Fast 2.0×", action: { applyRangeSpeed(2.0) })
                    Spacer()
                    Button("Clear") { rangeSelection = nil }
                }
                .controlSize(.small)
                .padding(.horizontal, 12)
                .padding(.vertical, 3)
                .background(palette.surfaceElevated)
                NuruHairline(palette: palette)
            }

            HStack(spacing: 0) {
                // Fixed Left Track Headers (matches Editroom proportions)
                VStack(spacing: 0) {
                    HStack {
                        Text(projectTitle)
                            .font(NuruTypography.mono(size: 9, weight: .semibold))
                            .foregroundStyle(palette.textMuted)
                            .lineLimit(1)
                        Spacer()
                    }
                    .padding(.horizontal, 8)
                    .frame(height: rulerH)
                    .background(palette.surfacePanel)
                    NuruHairline(palette: palette)

                    ScrollView(.vertical, showsIndicators: false) {
                        VStack(spacing: 0) {
                            ForEach(Array(videoSlots.enumerated()), id: \.offset) { _, slot in
                                videoTrackHeader(slot: slot)
                                    .frame(height: videoRowH)
                            }
                            Rectangle().fill(palette.borderHairline).frame(height: dividerH)
                            ForEach(Array(audioSlots.enumerated()), id: \.offset) { _, slot in
                                audioTrackHeader(slot: slot)
                                    .frame(height: audioRowH)
                            }
                        }
                    }
                    .frame(height: contentH)

                    NuruHairline(palette: palette)
                    HStack(spacing: 4) {
                        Button { showUnusedTracks = true; addVideoTrack() } label: {
                            Image(systemName: "plus.rectangle.on.rectangle")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(palette.textSecondary)
                        .nuruHoverLabel("Add Video Track", palette: palette)
                        .accessibilityLabel("Add video track")
                        Button { showUnusedTracks = true; addAudioTrack() } label: {
                            Image(systemName: "plus.waveform")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(palette.textSecondary)
                        .nuruHoverLabel("Add Audio Track", palette: palette)
                        .accessibilityLabel("Add audio track")
                        Spacer(minLength: 2)
                        Button { showUnusedTracks.toggle() } label: {
                            Image(systemName: showUnusedTracks ? "rectangle.compress.vertical" : "rectangle.expand.vertical")
                                .font(.system(size: 9, weight: .semibold))
                        }
                        .buttonStyle(.plain)
                        .foregroundStyle(showUnusedTracks ? palette.accentText : palette.textMuted)
                        .nuruHoverLabel(showUnusedTracks ? "Collapse Empty Tracks" : "Show Empty Tracks", palette: palette)
                        .accessibilityLabel(showUnusedTracks ? "Collapse empty tracks" : "Show empty tracks")
                    }
                    .padding(.horizontal, 6)
                    .frame(height: footerH)
                    .background(palette.surfacePanel)
                }
                .frame(width: 124)
                .background(palette.surfacePanel)

                NuruHairline(palette: palette, vertical: true)

                // Right: Ruler + Stacked Lanes + Bottom Range Bar
                VStack(spacing: 0) {
                    GeometryReader { geo in
                        let viewW = max(geo.size.width, 1)
                        let contentW = max(viewW * CGFloat(max(1.0, timelineZoom)), viewW)
                        let maxScrollX = max(0, contentW - viewW)
                        let scrollX = min(max(0, CGFloat(timelineScrollFraction) * contentW), maxScrollX)

                        VStack(spacing: 0) {
                            timelineRuler(contentW: contentW, total: total)
                                .offset(x: -scrollX)
                                .frame(width: viewW, height: rulerH, alignment: .leading)
                                .overlay(alignment: .topLeading) {
                                    TimelinePlayheadCap(
                                        engine: engine, contentW: contentW, scrollX: scrollX,
                                        viewW: viewW, rulerH: rulerH, total: total, palette: palette
                                    )
                                    .gesture(timelineScrubGesture(contentW: contentW, total: total, scrollX: scrollX))
                                }
                                .contentShape(Rectangle())
                                .gesture(timelineScrubGesture(contentW: contentW, total: total, scrollX: scrollX))
                                .simultaneousGesture(TapGesture(count: 2).onEnded { zoomTimelineToFit() })
                                .scrollWheelAdjust(timelineWheelHandler())
                                .clipped()
                                .coordinateSpace(name: "timelineRuler")
                            NuruHairline(palette: palette)

                            ScrollView(.vertical, showsIndicators: true) {
                                ZStack(alignment: .topLeading) {
                                    VStack(spacing: 0) {
                                        ForEach(Array(videoSlots.enumerated()), id: \.offset) { _, slot in
                                            trackLane(
                                                slot: slot,
                                                height: videoRowH,
                                                contentW: contentW,
                                                total: total,
                                                isVideo: true,
                                                videoSlots: videoSlots,
                                                audioSlots: audioSlots
                                            )
                                        }
                                        Rectangle().fill(palette.borderHairline).frame(height: dividerH)
                                        ForEach(Array(audioSlots.enumerated()), id: \.offset) { _, slot in
                                            trackLane(
                                                slot: slot,
                                                height: audioRowH,
                                                contentW: contentW,
                                                total: total,
                                                isVideo: false,
                                                videoSlots: videoSlots,
                                                audioSlots: audioSlots
                                            )
                                        }
                                    }

                                    if let range = rangeSelection {
                                        let rx = CGFloat(range.lowerBound / total) * contentW
                                        let rw = max(CGFloat((range.upperBound - range.lowerBound) / total) * contentW, 2)
                                        Rectangle()
                                            .fill(palette.accentAmber.opacity(0.22))
                                            .overlay(Rectangle().strokeBorder(palette.accentAmber, lineWidth: 1))
                                            .frame(width: rw, height: tracksH)
                                            .offset(x: rx, y: 0)
                                            .allowsHitTesting(false)
                                    }

                                    if let snapT = snapGuideTime {
                                        let sx = CGFloat(min(max(snapT / total, 0), 1)) * contentW
                                        Rectangle()
                                            .fill(palette.accentAmber)
                                            .frame(width: 1.5, height: tracksH)
                                            .offset(x: sx - 0.75, y: 0)
                                            .allowsHitTesting(false)
                                    }

                                    if let trim = trimDrag {
                                        let tx = CGFloat(min(max(trim.time / total, 0), 1)) * contentW
                                        Rectangle()
                                            .fill(Color.white.opacity(0.9))
                                            .frame(width: 2, height: tracksH)
                                            .offset(x: tx - 1, y: 0)
                                            .allowsHitTesting(false)
                                    }

                                    // Playhead stem (leaf timer keeps it moving
                                    // without recomputing the player body).
                                    TimelinePlayheadStem(
                                        engine: engine, contentW: contentW,
                                        total: total, height: tracksH, palette: palette
                                    )
                                }
                                .frame(width: contentW, height: tracksH, alignment: .topLeading)
                                .offset(x: -scrollX)
                                .frame(width: viewW, alignment: .leading)
                            }
                            .frame(height: contentH)
                            .clipped()
                            .scrollWheelAdjust(timelineWheelHandler())

                            NuruHairline(palette: palette)
                            TimelineRangeBar(
                                zoom: $timelineZoom,
                                scrollFraction: $timelineScrollFraction,
                                playheadFraction: playheadFrac,
                                palette: palette
                            )
                            .frame(height: footerH)
                        }
                    }
                    .frame(height: rulerH + 1 + contentH + 1 + footerH)
                }
                .simultaneousGesture(
                    MagnificationGesture()
                        .onChanged { value in
                            if pinchBaseZoom == nil { pinchBaseZoom = timelineZoom }
                            let base = pinchBaseZoom ?? timelineZoom
                            setTimelineZoom(base * Double(value))
                        }
                        .onEnded { _ in pinchBaseZoom = nil }
                )
            }
        }
        .fixedSize(horizontal: false, vertical: true)
        .background(palette.canvasBg)
    }

    /// Leaf playhead cap. Own timer + live player time during compact playback.
private struct TimelinePlayheadCap: View {
    @ObservedObject var engine: VideoPlaybackEngine
    let contentW: CGFloat
    let scrollX: CGFloat
    let viewW: CGFloat
    let rulerH: CGFloat
    let total: Double
    let palette: NuruPalette
    @State private var tick = 0.0
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        let t = engine.isPlaying ? tick : engine.livePlaybackTime
        let x = CGFloat(min(max(t / max(total, 0.01), 0), 1)) * contentW - scrollX
        Group {
            if (0...viewW).contains(x) {
                ZStack(alignment: .top) {
                    Rectangle()
                        .fill(palette.accentRed)
                        .frame(width: 1.5, height: rulerH)
                    Path { path in
                        path.move(to: CGPoint(x: 0, y: 0))
                        path.addLine(to: CGPoint(x: 9, y: 0))
                        path.addLine(to: CGPoint(x: 4.5, y: 5))
                        path.closeSubpath()
                    }
                    .fill(palette.accentRed)
                    .frame(width: 9, height: 5)
                }
                .frame(width: 20, height: rulerH, alignment: .top)
                .contentShape(Rectangle())
                .offset(x: x - 10)
            } else {
                Color.clear.frame(width: 0, height: 0)
            }
        }
        .onReceive(timer) { _ in
            if engine.isPlaying { tick = engine.livePlaybackTime }
        }
        .onChange(of: engine.isPlaying) { _, playing in
            if playing { tick = engine.livePlaybackTime }
        }
    }
}

/// Leaf playhead stem for the stacked lanes.
private struct TimelinePlayheadStem: View {
    @ObservedObject var engine: VideoPlaybackEngine
    let contentW: CGFloat
    let total: Double
    let height: CGFloat
    let palette: NuruPalette
    @State private var tick = 0.0
    private let timer = Timer.publish(every: 0.5, on: .main, in: .common).autoconnect()

    var body: some View {
        let t = engine.isPlaying ? tick : engine.livePlaybackTime
        Rectangle()
            .fill(palette.accentRed)
            .frame(width: 1.5, height: height)
            .offset(x: CGFloat(min(max(t / max(total, 0.01), 0), 1)) * contentW - 0.75, y: 0)
            .allowsHitTesting(false)
            .onReceive(timer) { _ in
                if engine.isPlaying { tick = engine.livePlaybackTime }
            }
            .onChange(of: engine.isPlaying) { _, playing in
                if playing { tick = engine.livePlaybackTime }
            }
    }
}

// MARK: - Toolbar

    func timelineIcon(
        _ systemName: String, help: String, shortcut: String? = nil,
        active: Bool = false, disabled: Bool = false, action: @escaping () -> Void
    ) -> some View {
        Button(action: action) {
            Image(systemName: systemName)
                .font(.system(size: 11, weight: .semibold))
                .frame(width: 24, height: 22)
                .foregroundStyle(disabled ? palette.textMuted.opacity(0.45) : (active ? palette.accentOnAmber : palette.textSecondary))
                .background(active ? palette.accentAmber : Color.clear)
                .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 3)))
        }
        .buttonStyle(.plain)
        .disabled(disabled)
        .nuruHoverLabel(help, shortcut: shortcut, palette: palette)
        .accessibilityLabel(help)
    }

    var timelineToolbar: some View {
        HStack(spacing: 2) {
            HStack(spacing: 1) {
                timelineIcon("cursorarrow", help: "Select Tool", shortcut: "Esc", active: timelineTool == .select) { timelineTool = .select }
                timelineIcon("scissors", help: "Blade / Split Tool", active: timelineTool == .blade) { timelineTool = .blade }
            }
            .padding(2)
            .background(palette.surfaceElevated)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))

            Divider().frame(height: 14)

            timelineIcon("plus.rectangle.on.folder", help: "Add Clip", shortcut: "⌘I") { chooseFile() }
            timelineIcon("square.split.2x1", help: "Split at Playhead", shortcut: keymap.binding(for: .split).primary.displayString, disabled: splitTarget == nil) { splitAtPlayhead() }
            timelineIcon("trash", help: "Delete Selected", shortcut: "⌫", disabled: activeSelectedIDs.isEmpty) { deleteSelection(ripple: false) }
            timelineIcon("arrow.left.and.right.square", help: "Close Gaps", shortcut: "⇧⌫", disabled: timeline == nil) { closeGapsOnSelectedTrack() }
            timelineIcon("flag", help: "Add Marker", shortcut: keymap.binding(for: .addMarker).primary.displayString, disabled: !engine.hasMedia) { addMarkerAtPlayhead() }
            timelineIcon("pin", help: "Add Beat Pin", shortcut: keymap.binding(for: .addBookmark).primary.displayString) { addBookmarkAtPlayhead() }

            Divider().frame(height: 14)

            timelineIcon("arrow.uturn.backward", help: "Undo", shortcut: "⌘Z", disabled: !(timeline?.canUndo ?? false)) { undoEdit() }
            timelineIcon("arrow.uturn.forward", help: "Redo", shortcut: "⇧⌘Z", disabled: !(timeline?.canRedo ?? false)) { redoEdit() }

            Menu {
                Button("Detach Audio") { detachAudioFromSelected() }
                    .disabled(selectedVideoClip == nil)
                Button("Group Clips") { groupClipsSelection() }
                    .disabled(selectedClipIDs.count < 2)
                Button("Ungroup Clips") { ungroupClipsForSelection() }
                    .disabled((timeline?.groups ?? []).isEmpty)
                Divider()
                Button("Freeze Frame at Playhead") { freezeFrameAtPlayhead() }
                Button("Reverse Selected Clip") { reverseSelectedClip() }
                Menu("Speed Ramp") {
                    Button("0.5× → 1× → 2×") { applySpeedRamp([0.5, 1.0, 2.0]) }
                    Button("2× → 1× → 0.5×") { applySpeedRamp([2.0, 1.0, 0.5]) }
                }
                Divider()
                Toggle("Auto-Duck Music Under Narration", isOn: Binding(
                    get: { autoDuckEnabled },
                    set: { _ in toggleAutoDuck() }
                ))
                Toggle("Normalize Export to −14 LUFS", isOn: $normalizeExportLUFS)
                Button(timecodeMilliseconds ? "Timecode: milliseconds" : "Timecode: frames") {
                    timecodeMilliseconds.toggle()
                }
                Divider()
                Button("Detach Scopes Window") { toggleScopesUtility() }
                Button("Detach Media Pool Window") { toggleMediaPoolUtility() }
            } label: {
                Image(systemName: "wrench.and.screwdriver")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 22)
                    .foregroundStyle(palette.textSecondary)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .nuruHoverLabel("Timeline Tools", palette: palette)
            .accessibilityLabel("Tools")

            Menu {
                ForEach(StabilizationStrength.allCases, id: \.self) { strength in
                    Button {
                        setStabilizationStrength(strength)
                    } label: {
                        if engine.renderParameters.stabilization.strength == strength {
                            Label(strength.displayName, systemImage: "checkmark")
                        } else {
                            Text(strength.displayName)
                        }
                    }
                }
            } label: {
                Image(systemName: "waveform.path.ecg")
                    .font(.system(size: 11, weight: .semibold))
                    .frame(width: 24, height: 22)
                    .foregroundStyle(engine.renderParameters.stabilization.strength == .off ? palette.textSecondary : palette.accentText)
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .nuruHoverLabel("Stabilization", palette: palette)
            .accessibilityLabel("Stabilization")

            timelineIcon("tv", help: "Clean Feed to Display 2", active: DualDisplayController.shared.layout == .cleanFeed) { toggleCleanFeed() }

            if selectedClipIDs.count > 1 {
                Text("\(selectedClipIDs.count) sel")
                    .font(NuruTypography.mono(size: 9, weight: .semibold))
                    .foregroundStyle(palette.accentText)
                    .padding(.horizontal, 5)
                    .padding(.vertical, 2)
                    .background(palette.accentAmber.opacity(0.14))
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            ForEach(timeline?.groups ?? [], id: \.id) { group in
                Button {
                    selectedClipIDs = Set(group.clipIds)
                    selectedClipID = group.clipIds.first
                } label: {
                    Text(groupBadgeText(group))
                        .font(NuruTypography.mono(size: 9, weight: .semibold))
                        .foregroundStyle(groupColor(group))
                        .padding(.horizontal, 5)
                        .padding(.vertical, 2)
                        .background(groupColor(group).opacity(0.14))
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                }
                .buttonStyle(.plain)
                .nuruHoverLabel("Select \(group.name)", palette: palette)
            }

            Spacer(minLength: 4)

            if !markers.isEmpty {
                Text("\(markers.count) M")
                    .font(NuruTypography.mono(size: 8.5, weight: .semibold))
                    .foregroundStyle(palette.accentText)
                    .help("\(markers.count) marker(s) on the timeline")
            }

            Toggle(isOn: $timelineShowFilmstrip) {
                Image(systemName: "film").font(.system(size: 10, weight: .semibold))
            }
            .toggleStyle(NuruToggleButtonStyle(palette: palette))
            .nuruHoverLabel("Filmstrip Thumbnails", palette: palette)

            Toggle(isOn: $timelineSnapping) {
                Image(systemName: "link").font(.system(size: 10, weight: .semibold))
            }
            .toggleStyle(NuruToggleButtonStyle(palette: palette))
            .nuruHoverLabel("Snap Edges", palette: palette)

            timelineIcon("minus.magnifyingglass", help: "Zoom Timeline Out", shortcut: "⌘-") { setTimelineZoom(timelineZoom / 1.4) }
            timelineIcon("arrow.left.and.right", help: "Fit Timeline", shortcut: "⌘0") { zoomTimelineToFit() }
            timelineIcon("plus.magnifyingglass", help: "Zoom Timeline In", shortcut: "⌘+") { setTimelineZoom(timelineZoom * 1.4) }
            timelineIcon(
                timelineExpanded ? "arrow.down.right.and.arrow.up.left" : "arrow.up.left.and.arrow.down.right",
                help: timelineExpanded ? "Compact Timeline" : "Expand Timeline"
            ) { timelineExpanded.toggle() }
        }
        .controlSize(.small)
        .padding(.horizontal, 8)
        .frame(height: 28)
        .background(palette.surfacePanel)
        .tint(palette.accentAmber)
    }

    // MARK: - Ruler

    func timelineRuler(contentW: CGFloat, total: Double) -> some View {
        ZStack(alignment: .topLeading) {
            palette.surfacePanel
            Canvas { ctx, size in
                let targetTicks = max(4, Int(size.width / 80))
                let rawStep = max(0.5, total / Double(targetTicks))
                let niceSteps: [Double] = [0.5, 1, 2, 5, 10, 15, 30, 60, 120]
                let step = niceSteps.first(where: { $0 >= rawStep }) ?? ceil(rawStep / 60) * 60
                var t = 0.0
                while t <= total {
                    let x = CGFloat(t / max(total, 0.01)) * size.width
                    ctx.fill(Path(CGRect(x: x, y: size.height - 5, width: 1, height: 5)), with: .color(palette.textMuted.opacity(0.75)))
                    let label = String(format: "%d:%02d", Int(t) / 60, Int(t) % 60)
                    let resolved = ctx.resolve(
                        Text(label).font(.system(size: 8, design: .monospaced)).foregroundColor(palette.textMuted)
                    )
                    let labelSize = resolved.measure(in: CGSize(width: 200, height: 20))
                    var labelX = x + 14
                    if labelX + labelSize.width > size.width - 4 {
                        labelX = size.width - 4 - labelSize.width
                    }
                    if labelX >= 4 {
                        ctx.draw(resolved, at: CGPoint(x: labelX, y: 6), anchor: .topLeading)
                    }
                    t += step
                }
            }
            ForEach(markers) { marker in
                let mx = CGFloat(min(max(marker.time / total, 0), 1)) * contentW
                Rectangle()
                    .fill(palette.accentAmber)
                    .frame(width: 6, height: 6)
                    .rotationEffect(.degrees(45))
                    .offset(x: mx - 3, y: 10)
                    .help("\(marker.label) @ \(VideoPlaybackEngine.format(seconds: marker.time, fps: timelineFPS))")
                    .onTapGesture { engine.seek(to: marker.time) }
            }
            if shellLayout.experienceMode != .essential {
                RulerBookmarks(bookmarks: projectBookmarks, total: total, contentW: contentW, palette: palette,
                               onSeek: { engine.seek(to: $0) }, onRemove: removeBookmark)
            }
            // Hover skimming (Slice 9.0): amber skim line + paged JPEG sketch.
            if let skim = skimTime, total > 0 {
                let sx = CGFloat(min(max(skim / total, 0), 1)) * contentW
                Rectangle()
                    .fill(palette.accentAmber.opacity(0.85))
                    .frame(width: 1, height: 18)
                    .offset(x: sx, y: 0)
                    .allowsHitTesting(false)
                if let img = skimImage {
                    Image(nsImage: img)
                        .resizable()
                        .scaledToFit()
                        .frame(width: 96, height: 54)
                        .clipShape(RoundedRectangle(cornerRadius: 4))
                        .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(Color.white.opacity(0.55), lineWidth: 1))
                        .offset(x: min(max(sx - 48, 0), max(contentW - 96, 0)), y: 20)
                        .allowsHitTesting(false)
                }
            }
        }
        .frame(width: contentW)
        .contentShape(Rectangle())
        .onContinuousHover { phase in
            guard shellLayout.experienceMode != .essential else { return }
            switch phase {
            case .active(let loc):
                let t = min(max(Double(loc.x / max(contentW, 1)) * total, 0), total)
                skimTime = t
                guard let clip = videoClips.first(where: { t >= $0.start && t < $0.start + $0.duration }),
                      let path = clip.path else { return }
                let sourceTime = clip.inpoint + (t - clip.start) * clip.speed
                ScrubCache.shared.nearestJPEG(url: URL(fileURLWithPath: path), at: sourceTime) { data in
                    guard let data, let image = NSImage(data: data) else { return }
                    DispatchQueue.main.async {
                        if let st = skimTime, abs(st - t) < 0.2 { skimImage = image }
                    }
                }
            case .ended:
                skimTime = nil
                skimImage = nil
            }
        }
    }

    private func timelineScrubGesture(contentW: CGFloat, total: Double, scrollX: CGFloat) -> some Gesture {
        DragGesture(minimumDistance: 0, coordinateSpace: .named("timelineRuler"))
            .onChanged { value in
                let t = TimelineRangeMath.time(atX: value.location.x + scrollX, width: contentW, duration: total)
                if (NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.shift) {
                    let anchor = rangeAnchor ?? engine.livePlaybackTime
                    rangeAnchor = anchor
                    rangeSelection = min(anchor, t)...max(anchor, t)
                } else {
                    scrubTimeline(to: t)
                }
            }
            .onEnded { _ in
                rangeAnchor = nil
                if let rangeSelection, rangeSelection.upperBound - rangeSelection.lowerBound < 0.05 {
                    self.rangeSelection = nil
                }
            }
    }

    // MARK: - Track Headers (Editroom-style V/A headers)

    func videoTrackHeader(slot: TrackSlot) -> some View {
        let info = trackInfo(for: slot)
        let label = info?.shortLabel ?? (slot == .video ? "V1" : "V2")
        let hidden = info?.hidden ?? false
        let locked = info?.locked ?? false

        return HStack(spacing: 4) {
            Text(label)
                .font(NuruTypography.mono(size: 11, weight: .bold))
                .foregroundStyle((hidden || locked) ? palette.textMuted : palette.textPrimary)
                .frame(width: 24, alignment: .leading)

            Button { toggleTrackHidden(slot) } label: {
                Image(systemName: hidden ? "eye.slash" : "eye")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(hidden ? palette.canvasBg : palette.textSecondary)
                    .frame(width: 20, height: 20)
                    .background(hidden ? palette.textPrimary : palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(hidden ? "Show \(label)" : "Hide \(label)", palette: palette)

            Button { toggleTrackLocked(slot) } label: {
                Image(systemName: locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(locked ? palette.canvasBg : palette.textSecondary)
                    .frame(width: 20, height: 20)
                    .background(locked ? palette.accentAmber : palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(locked ? "Unlock \(label)" : "Lock \(label)", palette: palette)

            Spacer(minLength: 0)
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.surfacePanel)
        .overlay(NuruHairline(palette: palette), alignment: .bottom)
        .contextMenu {
            Button("Add Video Track") { showUnusedTracks = true; addVideoTrack() }
            Button("Close Gaps on \(label)") {
                guard let project else { return }
                _ = try? project.closeGaps(track: slot)
                reloadTimeline(seekTo: engine.currentTime)
                scheduleAutosave()
            }
        }
    }

    func audioMeterKey(_ slot: TrackSlot) -> String {
        switch slot {
        case .audio(let i): return "audio\(i)"
        case .narration: return "narration"
        default: return "camera0"
        }
    }

    func laneGaps(_ clips: [ClipInfo], total: Double) -> [(start: Double, end: Double)] {
        let sorted = clips.sorted { $0.start < $1.start }
        var gaps: [(start: Double, end: Double)] = []
        var cursor = 0.0
        for clip in sorted {
            if clip.start - cursor > 0.08 {
                gaps.append((cursor, min(clip.start, total)))
            }
            cursor = max(cursor, clip.start + clip.duration)
        }
        return gaps
    }

    func audioTrackHeader(slot: TrackSlot) -> some View {
        let info = trackInfo(for: slot)
        let label = info?.shortLabel ?? "A1"
        let muted = info?.muted ?? false
        let solo = info?.solo ?? false
        let locked = info?.locked ?? false
        let db = info?.gainDb ?? 0.0

        return HStack(spacing: 3) {
            Text(label)
                .font(NuruTypography.mono(size: 11, weight: .bold))
                .foregroundStyle((muted || locked) ? palette.textMuted : palette.textPrimary)
                .frame(width: 22, alignment: .leading)

            Button { toggleTrackMuted(slot) } label: {
                Text("M")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(muted ? palette.canvasBg : palette.textSecondary)
                    .frame(width: 18, height: 18)
                    .background(muted ? palette.accentRed : palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(muted ? "Unmute \(label)" : "Mute \(label)", palette: palette)

            Button { toggleTrackSolo(slot) } label: {
                Text("S")
                    .font(.system(size: 9.5, weight: .bold))
                    .foregroundStyle(solo ? Color.black : palette.textSecondary)
                    .frame(width: 18, height: 18)
                    .background(solo ? palette.accentAmber : palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(solo ? "Unsolo \(label)" : "Solo \(label)", palette: palette)

            Button { toggleTrackLocked(slot) } label: {
                Image(systemName: locked ? "lock.fill" : "lock.open")
                    .font(.system(size: 8.5, weight: .semibold))
                    .foregroundStyle(locked ? palette.canvasBg : palette.textSecondary)
                    .frame(width: 18, height: 18)
                    .background(locked ? palette.accentAmber : palette.surfaceElevated)
                    .clipShape(RoundedRectangle(cornerRadius: 4))
            }
            .buttonStyle(.plain)
            .nuruHoverLabel(locked ? "Unlock \(label)" : "Lock \(label)", palette: palette)

            Text(String(format: "%.1f", db))
                .font(NuruTypography.mono(size: 8.5, weight: .semibold))
                .foregroundStyle(abs(db) < 0.05 ? palette.textMuted : palette.accentText)
                .frame(width: 34, height: 18)
                .background(palette.surfaceElevated)
                .clipShape(RoundedRectangle(cornerRadius: 4))
                .help("Drag vertically to adjust track gain (dB). Double-click to reset 0.0 dB.")
                .onTapGesture(count: 2) { setTrackGainDb(slot, 0.0) }
                .gesture(
                    DragGesture(minimumDistance: 1)
                        .onChanged { value in
                            let delta = Double(-value.translation.height) * 0.15
                            setTrackGainDb(slot, max(-24, min(12, db + delta * 0.25)))
                        }
                )
        }
        .padding(.horizontal, 6)
        .frame(maxWidth: .infinity, maxHeight: .infinity)
        .background(palette.surfacePanel)
        .overlay(alignment: .bottom) {
            TrackMeterBar(mixer: engine.audioMixer, meterKey: audioMeterKey(slot), palette: palette)
        }
        .overlay(NuruHairline(palette: palette), alignment: .bottom)
        .contextMenu {
            Button("Add Audio File…") {
                if case .audio(let idx) = slot {
                    chooseAudio(trackIndex: Int(idx), narration: false)
                } else {
                    chooseAudio(trackIndex: 0, narration: true)
                }
            }
            Button("Add Audio Track") { addAudioTrack() }
            Button("Reset Gain (0.0 dB)") { setTrackGainDb(slot, 0.0) }
            Button("Close Gaps on \(label)") {
                guard let project else { return }
                _ = try? project.closeGaps(track: slot)
                reloadTimeline(seekTo: engine.currentTime)
                scheduleAutosave()
            }
        }
    }

    /// Small leaf so live meter updates do not invalidate the whole PlayerScreen.
private struct TrackMeterBar: View {
    @ObservedObject var mixer: AudioEngineMixer
    let meterKey: String
    let palette: NuruPalette

    var body: some View {
        Canvas { context, size in
            let level = CGFloat(min(max(mixer.trackLevels[meterKey] ?? 0, 0), 1))
            let barWidth = max(0, size.width - 8)
            let track = Path(roundedRect: CGRect(x: 4, y: 0, width: barWidth, height: 2), cornerRadius: 1)
            context.fill(track, with: .color(palette.surfaceElevated))
            let lit = Path(roundedRect: CGRect(x: 4, y: 0, width: max(1, barWidth * level), height: 2), cornerRadius: 1)
            let color = level > 0.85 ? palette.accentRed : (level > 0.6 ? palette.accentAmber : palette.accentOk)
            context.fill(lit, with: .color(color))
        }
        .frame(height: 3)
        .padding(.horizontal, 4)
        .padding(.bottom, 1)
        .allowsHitTesting(false)
    }
}

// MARK: - Lanes & Clip Cards

    func trackLane(
        slot: TrackSlot,
        height: CGFloat,
        contentW: CGFloat,
        total: Double,
        isVideo: Bool,
        videoSlots: [TrackSlot],
        audioSlots: [TrackSlot]
    ) -> some View {
        let laneClips = (timeline?.clips ?? []).filter { $0.track == slot }
        let locked = trackInfo(for: slot)?.locked ?? false
        let isDropHighlight = dragTargetTrack == slot

        return ZStack(alignment: .topLeading) {
            Rectangle()
                .fill(isDropHighlight ? palette.accentAmber.opacity(0.10) : palette.surfaceElevated.opacity(0.6))
                .contentShape(Rectangle())
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !(NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags).contains(.command) {
                                deselectAllClips()
                            }
                            scrubTimeline(to: TimelineRangeMath.time(
                                atX: value.location.x, width: contentW, duration: total
                            ))
                        }
                )

            ForEach(laneClips, id: \.id) { clip in
                let x = CGFloat(clip.start / total) * contentW
                let w = max(CGFloat(clip.duration / total) * contentW, 4)
                let dragging = clip.id == dragClipID
                if isVideo {
                    videoClipCard(
                        clip: clip,
                        barWidth: max(w - 1, 2),
                        height: height - 4,
                        contentW: contentW,
                        total: total,
                        locked: locked,
                        videoSlots: videoSlots
                    )
                    .frame(width: max(w - 1, 2), height: height - 4)
                    .offset(x: x + (dragging ? dragOffsetX : 0), y: 2)
                    .zIndex(dragging ? 5 : 2)
                } else {
                    audioClipCard(
                        clip: clip,
                        barWidth: max(w - 1, 2),
                        height: height - 4,
                        contentW: contentW,
                        total: total,
                        locked: locked,
                        audioSlots: audioSlots
                    )
                    .frame(width: max(w - 1, 2), height: height - 4)
                    .offset(x: x + (dragging ? dragOffsetX : 0), y: 2)
                    .zIndex(dragging ? 5 : 2)
                }
            }

            if hoverGapTrack == slot && !locked {
                ForEach(Array(laneGaps(laneClips, total: total).enumerated()), id: \.offset) { _, gap in
                    let gx = CGFloat(gap.start / max(total, 0.01)) * contentW
                    let gw = max(CGFloat((gap.end - gap.start) / max(total, 0.01)) * contentW, 12)
                    let buttonW = min(max(gw - 4, 10), 22)
                    Button {
                        closeGap(on: slot)
                        hoverGapTrack = nil
                    } label: {
                        Image(systemName: "trash")
                            .font(.system(size: 8.5, weight: .bold))
                            .foregroundStyle(palette.accentRedText)
                            .frame(width: buttonW, height: min(height - 10, 18))
                            .background(palette.surfacePanel.opacity(0.95))
                            .clipShape(RoundedRectangle(cornerRadius: 4))
                            .overlay(RoundedRectangle(cornerRadius: 4).strokeBorder(palette.accentRed.opacity(0.55), lineWidth: 1))
                    }
                    .buttonStyle(.plain)
                    .nuruHoverLabel("Remove Gap", palette: palette)
                    .offset(x: gx + (gw - buttonW) / 2, y: (height - min(height - 10, 18)) / 2)
                    .zIndex(6)
                }
            }
        }
        .frame(width: contentW, height: height, alignment: .topLeading)
        .overlay(NuruHairline(palette: palette), alignment: .bottom)
        .opacity(locked ? 0.65 : 1.0)
        .onHover { inside in
            if inside {
                hoverGapTrack = slot
            } else if hoverGapTrack == slot {
                hoverGapTrack = nil
            }
        }
        .dropDestination(for: URL.self) { urls, location in
            guard let url = urls.first else { return false }
            if locked {
                engine.setError("This track is locked")
                return true
            }
            let time = TimelineRangeMath.snapTime(
                TimelineRangeMath.time(atX: location.x, width: contentW, duration: total),
                duration: timeline?.duration ?? 0,
                fps: timelineFPS
            )
            if isVideo {
                addClips(urls, at: time, track: slot)
            } else if case .audio(let idx) = slot {
                addAudioFile(url, trackIndex: Int(idx), narration: false, at: time, inpoint: 0, exact: true)
            } else {
                addAudioFile(url, trackIndex: 0, narration: true, at: time, inpoint: 0, exact: true)
            }
            return true
        }
    }

    func videoClipCard(
        clip: ClipInfo,
        barWidth: CGFloat,
        height: CGFloat,
        contentW: CGFloat,
        total: Double,
        locked: Bool,
        videoSlots: [TrackSlot]
    ) -> some View {
        let selected = selectedClipIDs.contains(clip.id) || clip.id == selectedClipID
        let group = groupFor(clip.id)
        let graded = ClipLook.isGraded(json: clip.lookJson)
        let strip = filmstrips[clip.id] ?? []
        let singleThumb = thumbnails[clip.id]
        let fadeInW = min(barWidth * 0.45, CGFloat(clip.fadeIn / max(total, 0.01)) * contentW)
        let fadeOutW = min(barWidth * 0.45, CGFloat(clip.fadeOut / max(total, 0.01)) * contentW)
        let hidden = trackInfo(for: clip.track)?.hidden ?? false
        let onCardBadge = clip.path.flatMap { CardTimelineGuard.badgeLabel(forPath: $0) }

        let cardColor: Color
        switch clip.kind {
        case "title": cardColor = palette.accentAmber.opacity(0.28)
        case "sticker": cardColor = palette.accentCyan.opacity(0.24)
        case "handwriting": cardColor = palette.accentOk.opacity(0.24)
        default: cardColor = palette.surfaceWell
        }

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: palette.radiusControl)
                .fill(cardColor)

            // Slice D1: always show picture content on video clips (multi-frame
            // filmstrip, single cached thumbnail, or a soft placeholder).
            if clip.kind == "media" {
                if timelineShowFilmstrip, !strip.isEmpty {
                    let count = max(1, min(strip.count, Int((barWidth / 44).rounded(.up))))
                    let tileW = barWidth / CGFloat(count)
                    HStack(spacing: 0) {
                        ForEach(0..<count, id: \.self) { i in
                            let img = strip[min(i, strip.count - 1)]
                            Image(decorative: img, scale: 1)
                                .resizable()
                                .scaledToFill()
                                .frame(width: tileW, height: height)
                                .clipped()
                        }
                    }
                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                    .opacity(hidden ? 0.35 : 0.94)
                } else if let thumb = singleThumb ?? strip.first {
                    Image(decorative: thumb, scale: 1)
                        .resizable()
                        .scaledToFill()
                        .frame(width: barWidth, height: height)
                        .clipped()
                        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                        .opacity(hidden ? 0.35 : 0.92)
                } else {
                    ZStack {
                        LinearGradient(
                            colors: [palette.surfaceElevated, palette.surfaceWell],
                            startPoint: .topLeading, endPoint: .bottomTrailing
                        )
                        Image(systemName: "film")
                            .font(.system(size: 10))
                            .foregroundStyle(palette.textMuted)
                    }
                    .frame(width: barWidth, height: height)
                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                }
            }

            // Diagonal transition hatch indicator on clip leading edge (Editroom-style)
            if clip.transition != nil {
                Canvas { ctx, size in
                    let tw = min(size.width * 0.35, 22)
                    var path = Path()
                    var x: CGFloat = -size.height
                    while x < tw {
                        path.move(to: CGPoint(x: x, y: size.height))
                        path.addLine(to: CGPoint(x: x + size.height, y: 0))
                        x += 5
                    }
                    ctx.clip(to: Path(CGRect(x: 0, y: 0, width: tw, height: size.height)))
                    ctx.stroke(path, with: .color(.white.opacity(0.55)), lineWidth: 1.5)
                }
                .allowsHitTesting(false)
            }

            // Diagonal fade-in / fade-out overlays
            if fadeInW > 1 || fadeOutW > 1 {
                Canvas { ctx, size in
                    if fadeInW > 1 {
                        var p = Path()
                        p.move(to: CGPoint(x: 0, y: 0))
                        p.addLine(to: CGPoint(x: fadeInW, y: 0))
                        p.addLine(to: CGPoint(x: 0, y: size.height))
                        p.closeSubpath()
                        ctx.fill(p, with: .color(.black.opacity(0.45)))
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: size.height))
                        line.addLine(to: CGPoint(x: fadeInW, y: 0))
                        ctx.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
                    }
                    if fadeOutW > 1 {
                        var p = Path()
                        p.move(to: CGPoint(x: size.width - fadeOutW, y: 0))
                        p.addLine(to: CGPoint(x: size.width, y: 0))
                        p.addLine(to: CGPoint(x: size.width, y: size.height))
                        p.closeSubpath()
                        ctx.fill(p, with: .color(.black.opacity(0.45)))
                        var line = Path()
                        line.move(to: CGPoint(x: size.width - fadeOutW, y: 0))
                        line.addLine(to: CGPoint(x: size.width, y: size.height))
                        ctx.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
                    }
                }
                .clipShape(RoundedRectangle(cornerRadius: 6))
                .allowsHitTesting(false)
            }

            // Translucent label + Graded badge (matches Editroom clip cards)
            HStack(spacing: 4) {
                Text(clip.speed == 1.0 ? clip.name : "\(clip.name) \(String(format: "%g", clip.speed))×")
                    .font(.system(size: 9.5, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(1)
                if graded {
                    HStack(spacing: 2) {
                        Circle()
                            .fill(AngularGradient(colors: [.red, .yellow, .green, .cyan, .blue, .purple, .red], center: .center))
                            .frame(width: 7, height: 7)
                        Text("Graded")
                            .font(.system(size: 8.5, weight: .semibold))
                            .foregroundStyle(palette.textPrimary)
                    }
                }
                if let onCardBadge {
                    Text(onCardBadge)
                        .font(.system(size: 7.5, weight: .bold, design: .monospaced))
                        .foregroundStyle(palette.accentText)
                        .padding(.horizontal, 3)
                        .padding(.vertical, 1)
                        .background(palette.accentAmber.opacity(0.18))
                        .clipShape(RoundedRectangle(cornerRadius: max(palette.radiusControl - 2, 2)))
                        .lineLimit(1)
                        .minimumScaleFactor(0.65)
                }
            }
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(palette.surfacePanel.opacity(0.85))
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .padding(4)

            // Crisp selection outline
            RoundedRectangle(cornerRadius: 6)
                .strokeBorder(
                    selected ? Color.white : (group.map { groupColor($0) } ?? Color.white.opacity(0.16)),
                    lineWidth: selected || group != nil ? 2 : 1
                )
                .allowsHitTesting(false)

            // Inline diamond keyframe markers
            if true {
                let kfFracs = clipKeyframeFractions(clipId: clip.id, duration: clip.duration)
                if !kfFracs.isEmpty {
                    ZStack(alignment: .leading) {
                        ForEach(Array(kfFracs.enumerated()), id: \.offset) { _, frac in
                            Image(systemName: "diamond.fill")
                                .font(.system(size: 6))
                                .foregroundStyle(palette.accentAmber)
                                .shadow(color: .black.opacity(0.8), radius: 1, y: 0.5)
                                .offset(x: min(max(CGFloat(frac) * barWidth - 3, 2), max(barWidth - 8, 2)))
                        }
                    }
                    .frame(width: barWidth, height: 8, alignment: .leading)
                    .frame(maxHeight: .infinity, alignment: .bottom)
                    .padding(.bottom, 2)
                    .allowsHitTesting(false)
                }
            }

            // Trim edge handles + corner fade handles when selected & unlocked
            if selected && !locked {
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.65))
                        .frame(width: 4, height: height * 0.5)
                        .padding(.leading, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .start, width: contentW, total: total))
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.65))
                        .frame(width: 4, height: height * 0.5)
                        .padding(.trailing, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .end, width: contentW, total: total))
                }
                .frame(maxHeight: .infinity)

                // Draggable white corner fade handles
                if barWidth > 32 {
                    Circle().fill(Color.white).frame(width: 7, height: 7)
                        .offset(x: max(4, fadeInW - 3.5), y: 2)
                        .highPriorityGesture(fadeGesture(for: clip, isAudio: false, isIn: true, contentW: contentW, total: total))
                        .help("Drag to fade picture in")
                    Circle().fill(Color.white).frame(width: 7, height: 7)
                        .offset(x: min(barWidth - 11, barWidth - fadeOutW - 3.5), y: 2)
                        .highPriorityGesture(fadeGesture(for: clip, isAudio: false, isIn: false, contentW: contentW, total: total))
                        .help("Drag to fade picture out")
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            selectClip(clip.id)
            beginRenameSelected()
        }
        .onTapGesture { location in
            if timelineTool == .blade && !locked {
                let splitT = clip.start + Double(location.x / max(barWidth, 1)) * clip.duration
                guard let project else { return }
                do {
                    _ = try project.splitClip(id: clip.id, at: splitT)
                } catch {
                    engine.setError(error.localizedDescription)
                    return
                }
                reloadTimeline(seekTo: splitT)
                scheduleAutosave()
                return
            }
            let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
            selectClip(clip.id, extend: flags.contains(.command), range: flags.contains(.shift))
        }
        .contextMenu {
            Button("Copy (⌘C)") { selectClip(clip.id); copySelection() }
            Button("Cut (⌘X)") { selectClip(clip.id); cutSelection() }
            Button("Paste at Playhead (⌘V)") { pasteAtPlayhead() }
            Button("Duplicate (⌘D)") { selectClip(clip.id); duplicateSelection() }
            Divider()
            if clip.kind == "media" && clip.hasAudio {
                Button("Detach Audio (⇧⌘L)") { selectClip(clip.id); detachAudioFromSelected() }
            }
            Button("Copy Grade (⌥⌘C)") { selectClip(clip.id); copyGradeFromSelected() }
            Button("Paste Grade (⌥⌘V)") { selectClip(clip.id); pasteGradeToSelected() }
            Menu("Transition") {
                Button("Crossfade (0.5 s)") { setClipTransition(clip.id, kind: "crossfade", seconds: 0.5) }
                Button("Dip to Black (0.5 s)") { setClipTransition(clip.id, kind: "dip_black", seconds: 0.5) }
                Divider()
                Button("Clear Transition") { setClipTransition(clip.id, kind: nil, seconds: 0) }
            }
            Menu("Speed") {
                Button("50% — slow motion") { setClipSpeed(clip.id, speed: 0.5) }
                Button("100% — normal") { setClipSpeed(clip.id, speed: 1.0) }
                Button("200% — fast") { setClipSpeed(clip.id, speed: 2.0) }
                Button("400%") { setClipSpeed(clip.id, speed: 4.0) }
                if shellLayout.experienceMode != .essential {
                    Divider()
                    Button("Ramp 0.5× → 1× → 2×") { selectClip(clip.id); applySpeedRamp([0.5, 1.0, 2.0]) }
                    Button("Ramp 2× → 1× → 0.5×") { selectClip(clip.id); applySpeedRamp([2.0, 1.0, 0.5]) }
                }
            }
            if shellLayout.experienceMode != .essential {
                Button("Freeze Frame (2 s on V2)") { selectClip(clip.id); freezeFrameAtPlayhead() }
                if clip.kind == "media" {
                    Button("Reverse Clip") { selectClip(clip.id); reverseSelectedClip() }
                }
            }
            if shellLayout.experienceMode != .essential, clip.kind == "media" {
                Button(clip.reversed ? "Unreverse (live)" : "Reverse (live)") { selectClip(clip.id); toggleLiveReverse() }
                Button("Capture Frame (⌥⌘P)") { captureFrameAtPlayhead() }
            }
            Button("Rename Clip…") { selectClip(clip.id); beginRenameSelected() }
            if clip.kind == "media" {
                Button("Clap Sync with Audio…") { chooseBackupForClapSync(clip) }
            }
            Divider()
            Button("Delete (⌫)") { selectClip(clip.id); deleteSelection(ripple: false) }
            Button("Ripple Delete (⇧⌫)") { selectClip(clip.id); deleteSelection(ripple: true) }
        }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    guard !locked else { return }
                    if dragClipID == nil {
                        engine.pause()
                        selectClip(clip.id)
                        dragClipID = clip.id
                    }
                    let deltaSec = Double(value.translation.width / max(contentW, 1)) * total
                    let rawTarget = max(0, clip.start + deltaSec)
                    if timelineSnapping, let snapped = nearestSnapEdge(near: rawTarget, excluding: clip.id, sticky: snapGuideTime) {
                        dragOffsetX = CGFloat((snapped - clip.start) / max(total, 0.01)) * contentW
                        snapGuideTime = snapped
                    } else {
                        dragOffsetX = value.translation.width
                        snapGuideTime = nil
                    }
                    if let idx = videoSlots.firstIndex(of: clip.track) {
                        let rowShift = Int((value.translation.height / (height + 4)).rounded())
                        let nextIdx = max(0, min(videoSlots.count - 1, idx + rowShift))
                        dragTargetTrack = videoSlots[nextIdx]
                    }
                }
                .onEnded { value in
                    guard !locked else { return }
                    let id = dragClipID ?? clip.id
                    let targetSlot = dragTargetTrack ?? clip.track
                    let finalTime = snapGuideTime ?? max(0, clip.start + Double(value.translation.width / max(contentW, 1)) * total)
                    dragClipID = nil
                    dragOffsetX = 0
                    snapGuideTime = nil
                    dragTargetTrack = nil
                    moveClipToTrack(id: id, track: targetSlot, at: finalTime)
                }
        )
    }

    func audioClipCard(
        clip: ClipInfo,
        barWidth: CGFloat,
        height: CGFloat,
        contentW: CGFloat,
        total: Double,
        locked: Bool,
        audioSlots: [TrackSlot]
    ) -> some View {
        let selected = selectedClipIDs.contains(clip.id) || clip.id == selectedClipID
        let audible = isClipAudible(clip)
        let peaks = shellLayout.experienceMode == .essential ? [] : (clip.path.flatMap { waveforms[$0] } ?? [])
        let clipDb = clip.volume > 0.001 ? 20.0 * log10(clip.volume) : -48.0
        let fadeInW = min(barWidth * 0.48, CGFloat(clip.soundFadeIn / max(total, 0.01)) * contentW)
        let fadeOutW = min(barWidth * 0.48, CGFloat(clip.soundFadeOut / max(total, 0.01)) * contentW)

        return ZStack(alignment: .topLeading) {
            RoundedRectangle(cornerRadius: 5)
                .fill(Color(red: 0.10, green: 0.11, blue: 0.12).opacity(audible ? 0.96 : 0.55))

            // Dense filled waveform silhouette (Editroom style)
            if !peaks.isEmpty {
                Canvas { ctx, size in
                    let count = peaks.count
                    guard count > 0, size.width > 2 else { return }
                    var path = Path()
                    path.move(to: CGPoint(x: 0, y: size.height - 2))
                    for (i, peak) in peaks.enumerated() {
                        let x = CGFloat(i) / CGFloat(max(1, count - 1)) * size.width
                        let y = size.height - 2 - CGFloat(min(1, max(0.05, peak))) * (size.height - 10)
                        path.addLine(to: CGPoint(x: x, y: y))
                    }
                    path.addLine(to: CGPoint(x: size.width, y: size.height - 2))
                    path.closeSubpath()
                    ctx.fill(path, with: .color(Color.white.opacity(audible ? 0.36 : 0.14)))
                }
                .clipShape(RoundedRectangle(cornerRadius: 5))
                .allowsHitTesting(false)
            }

            // Diagonal sound fade-in / fade-out lines
            if fadeInW > 1 || fadeOutW > 1 {
                Canvas { ctx, size in
                    if fadeInW > 1 {
                        var line = Path()
                        line.move(to: CGPoint(x: 0, y: size.height))
                        line.addLine(to: CGPoint(x: fadeInW, y: 0))
                        ctx.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
                    }
                    if fadeOutW > 1 {
                        var line = Path()
                        line.move(to: CGPoint(x: size.width - fadeOutW, y: 0))
                        line.addLine(to: CGPoint(x: size.width, y: size.height))
                        ctx.stroke(line, with: .color(.white.opacity(0.9)), lineWidth: 1.2)
                    }
                }
                .allowsHitTesting(false)
            }

            // Inline name + dB gain
            HStack(spacing: 4) {
                Text(clip.name)
                    .font(.system(size: 9, weight: .semibold))
                    .foregroundStyle(.white.opacity(audible ? 0.92 : 0.45))
                    .lineLimit(1)
                if abs(clipDb) > 0.2 {
                    Text(String(format: "%.1f dB", clipDb))
                        .font(NuruTypography.mono(size: 8.5, weight: .medium))
                        .foregroundStyle(.white)
                }
            }
            .padding(.horizontal, 6)
            .padding(.top, 3)

            // Crisp selection outline
            RoundedRectangle(cornerRadius: 5)
                .strokeBorder(selected ? Color.white : Color.white.opacity(0.14), lineWidth: selected ? 1.8 : 1)
                .allowsHitTesting(false)

            // Draggable white circular fade-in / fade-out dot handles (Editroom signature affordance)
            if !locked && barWidth > 26 {
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                    .offset(x: max(3, fadeInW - 3), y: 4)
                    .highPriorityGesture(fadeGesture(for: clip, isAudio: true, isIn: true, contentW: contentW, total: total))
                    .help("Drag to adjust audio fade-in")
                Circle()
                    .fill(Color.white)
                    .frame(width: 6, height: 6)
                    .offset(x: min(barWidth - 9, barWidth - fadeOutW - 3), y: 4)
                    .highPriorityGesture(fadeGesture(for: clip, isAudio: true, isIn: false, contentW: contentW, total: total))
                    .help("Drag to adjust audio fade-out")
            }
        }
        .contentShape(Rectangle())
        .onTapGesture {
            let flags = NSApp.currentEvent?.modifierFlags ?? NSEvent.modifierFlags
            selectClip(clip.id, extend: flags.contains(.command), range: flags.contains(.shift))
        }
        .contextMenu {
            Button(clip.muted ? "Unmute Clip" : "Mute Clip") { toggleMute(clip.id) }
            Button(clip.solo ? "Clear Solo" : "Solo Clip") { toggleSolo(clip.id) }
            Divider()
            Button("Copy (⌘C)") { selectClip(clip.id); copySelection() }
            Button("Cut (⌘X)") { selectClip(clip.id); cutSelection() }
            Button("Duplicate (⌘D)") { selectClip(clip.id); duplicateSelection() }
            Divider()
            Button("Volume 50%") { setClipVolume(clip.id, volume: 0.5) }
            Button("Volume 100%") { setClipVolume(clip.id, volume: 1.0) }
            Button("Volume 150%") { setClipVolume(clip.id, volume: 1.5) }
            Button("Delete (⌫)") { selectClip(clip.id); deleteSelection(ripple: false) }
        }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    guard !locked else { return }
                    if dragClipID == nil {
                        engine.pause()
                        selectClip(clip.id)
                        dragClipID = clip.id
                    }
                    let deltaSec = Double(value.translation.width / max(contentW, 1)) * total
                    let rawTarget = max(0, clip.start + deltaSec)
                    if timelineSnapping, let snapped = nearestSnapEdge(near: rawTarget, excluding: clip.id, sticky: snapGuideTime) {
                        dragOffsetX = CGFloat((snapped - clip.start) / max(total, 0.01)) * contentW
                        snapGuideTime = snapped
                    } else {
                        dragOffsetX = value.translation.width
                        snapGuideTime = nil
                    }
                    if let idx = audioSlots.firstIndex(of: clip.track) {
                        let rowShift = Int((value.translation.height / (height + 4)).rounded())
                        let nextIdx = max(0, min(audioSlots.count - 1, idx + rowShift))
                        dragTargetTrack = audioSlots[nextIdx]
                    }
                }
                .onEnded { value in
                    guard !locked else { return }
                    let id = dragClipID ?? clip.id
                    let targetSlot = dragTargetTrack ?? clip.track
                    let finalTime = snapGuideTime ?? max(0, clip.start + Double(value.translation.width / max(contentW, 1)) * total)
                    dragClipID = nil
                    dragOffsetX = 0
                    snapGuideTime = nil
                    dragTargetTrack = nil
                    moveClipToTrack(id: id, track: targetSlot, at: finalTime)
                }
        )
    }

    func fadeGesture(for clip: ClipInfo, isAudio: Bool, isIn: Bool, contentW: CGFloat, total: Double) -> some Gesture {
        DragGesture(minimumDistance: 1)
            .onChanged { value in
                let delta = Double(value.translation.width / max(contentW, 1)) * total
                let current = isIn
                    ? (isAudio ? clip.soundFadeIn : clip.fadeIn)
                    : (isAudio ? clip.soundFadeOut : clip.fadeOut)
                let next = max(0, min(clip.duration * 0.48, isIn ? current + delta : current - delta))
                fadeDrag = FadeDrag(id: clip.id, isAudio: isAudio, isIn: isIn, seconds: next)
            }
            .onEnded { _ in
                guard let drag = fadeDrag, drag.id == clip.id else {
                    fadeDrag = nil
                    return
                }
                fadeDrag = nil
                let fIn = drag.isIn ? drag.seconds : (isAudio ? clip.soundFadeIn : clip.fadeIn)
                let fOut = drag.isIn ? (isAudio ? clip.soundFadeOut : clip.fadeOut) : drag.seconds
                setClipFade(clip.id, isAudio: isAudio, fadeIn: fIn, fadeOut: fOut)
            }
    }

    func nearestSnapEdge(near time: Double, excluding id: UInt64, sticky: Double? = nil) -> Double? {
        var edges: [Double] = [0.0, engine.currentTime]
        for clip in timeline?.clips ?? [] where clip.id != id {
            edges.append(clip.start)
            edges.append(clip.start + clip.duration)
        }
        return StickyEdgeSnap.snap(time: time, edges: edges, sticky: sticky)
    }

    func trimGesture(for clip: ClipInfo, edge: TrimEdge, width: CGFloat, total: Double) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let delta = Double(value.translation.width / max(width, 1)) * total
                let minLen = max(1.0 / max(timelineFPS, 1.0), 0.04)
                let raw = edge == .start ? clip.start + delta : clip.start + clip.duration + delta
                let lo = clip.start + minLen
                let hi = clip.start + clip.duration - minLen
                let time = min(max(raw, lo), max(hi, lo))
                trimDrag = TrimDrag(id: clip.id, edge: edge, time: time)
            }
            .onEnded { _ in
                guard let drag = trimDrag, drag.id == clip.id else {
                    trimDrag = nil
                    return
                }
                trimDrag = nil
                commitTrim(id: clip.id, edge: edge, at: drag.time)
            }
    }

    // MARK: - Preserved Helpers (Inspector / Sheets / Media Pool)

    var overlayTrackClips: [(lane: Int, clip: ClipInfo)] {
        (timeline?.clips ?? []).compactMap { clip in
            guard clip.kind == "title" || clip.kind == "image" || clip.kind == "sticker" || clip.kind == "handwriting" else { return nil }
            switch clip.track {
            case .overlay(let index): return (Int(index), clip)
            default: return nil
            }
        }
    }

    func cropMatches(_ aspect: Double) -> Bool {
        guard let cropAspect else { return false }
        return abs(cropAspect - aspect) < 0.01
    }

    var titleSheet: some View {
        let templates = project?.titleTemplates() ?? []
        return VStack(alignment: .leading, spacing: 12) {
            Text("Add Title — CoreText overlay")
                .font(.headline)
            if !templates.isEmpty {
                ScrollView(.horizontal, showsIndicators: false) {
                    HStack(spacing: 6) {
                        ForEach(templates, id: \.name) { template in
                            Button(template.name) {
                                titleText = template.text
                                titleSize = template.size
                                titleCard = !template.overPicture
                                titleBold = true
                                titleTemplateName = template.name
                            }
                            .controlSize(.small)
                            .help(template.purpose)
                        }
                    }
                }
            }
            TextField("Title text", text: $titleText)
                .textFieldStyle(.roundedBorder)
            HStack {
                Text("Size")
                Slider(value: $titleSize, in: 0.02...0.3)
                Text(String(format: "%.2f", titleSize)).monospacedDigit()
            }
            Picker("Track", selection: $titleOverlayIndex) {
                Text("V2 (Overlay 1)").tag(0)
                Text("V3 (Overlay 2)").tag(1)
            }
            .pickerStyle(.segmented)
            Toggle("Bold", isOn: $titleBold)
            Toggle("Box behind text", isOn: $titleBoxed)
            Toggle("Opaque title card (covers picture)", isOn: $titleCard)
            Text("Titles are placed at the playhead for 2.5 s. Text alignment and colors map from nuru-core titles.rs.")
                .font(.caption2)
                .foregroundStyle(.secondary)
            HStack {
                Spacer()
                Button("Cancel") { showTitleSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button("Add Title") { addTitleFromSheet() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(titleText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 430)
    }

    func addTitleFromSheet() {
        let project = ensureProject()
        let text = titleText.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !text.isEmpty else { return }
        let at = max(0, engine.currentTime)
        let duration = 2.5
        do {
            _ = try project.addTitle(
                text: text, overlayIndex: UInt32(titleOverlayIndex), at: at, duration: duration,
                size: titleSize, color: 0xFFFF_FFFF, background: titleCard ? 0xFF00_0000 : 0x0000_0000,
                bold: titleBold, italic: false, boxed: titleBoxed,
                halign: "center", valign: "center", fontFamily: titleFontFamily
            )
            showTitleSheet = false
            reloadTimeline(seekTo: at)
            statusMessage = "Added title on V\(titleOverlayIndex + 2)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func choosePiPImage(overlayIndex: Int) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        let project = ensureProject()
        let at = max(0, engine.currentTime)
        var width = 640, height = 360
        if let source = CGImageSourceCreateWithURL(url as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] {
            width = (props[kCGImagePropertyPixelWidth] as? Int) ?? width
            height = (props[kCGImagePropertyPixelHeight] as? Int) ?? height
        }
        do {
            _ = try project.addOverlayImage(
                path: url.path, overlayIndex: UInt32(overlayIndex), at: at, duration: 2.5,
                srcWidth: UInt32(width), srcHeight: UInt32(height)
            )
            reloadTimeline(seekTo: at)
            statusMessage = "Added PiP \(url.lastPathComponent) on V\(overlayIndex + 2)"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    var audioTrackClips: [(lane: Int, clip: ClipInfo)] {
        (timeline?.clips ?? []).compactMap { clip in
            guard clip.kind == "media", clip.hasAudio, clip.track != .video else { return nil }
            switch clip.track {
            case .audio(let index): return (Int(index), clip)
            case .narration: return (8, clip)
            default: return nil
            }
        }
    }

    func chooseAudio(trackIndex: Int, narration: Bool) {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.audio, .wav, .mpeg4Audio]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        addAudioFile(url, trackIndex: trackIndex, narration: narration, at: engine.currentTime, inpoint: 0)
    }

    func addAudioFile(
        _ url: URL, trackIndex: Int, narration: Bool, at: Double, inpoint: Double, exact: Bool = false
    ) {
        let project = ensureProject()
        let asset = AVURLAsset(url: url)
        let sourceDuration = CMTimeGetSeconds(asset.duration)
        guard asset.tracks(withMediaType: .audio).first != nil,
              sourceDuration.isFinite, sourceDuration > 0 else {
            engine.setError("No audio track in \(url.lastPathComponent)")
            return
        }
        let start = max(0, at)
        let startIn = max(0, min(inpoint, sourceDuration - 0.05))
        let duration = sourceDuration - startIn
        guard duration >= 0.04 else {
            engine.setError("That audio file is too short")
            return
        }
        let track: TrackSlot = narration ? .narration : .audio(index: UInt32(trackIndex))
        let spec = ClipSpec(
            path: url.path, track: track, at: start, duration: duration,
            hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0,
            srcDuration: sourceDuration
        )
        do {
            if exact {
                _ = try project.placeClip(spec: spec)
            } else {
                _ = try project.addClip(spec: spec)
            }
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Added \(url.lastPathComponent) to \(narration ? "Narration" : "A\(trackIndex + 1)")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func setClipSpeed(_ id: UInt64, speed: Double) {
        guard let project else { return }
        let time = engine.currentTime
        engine.pause()
        do {
            _ = try project.setClipSpeed(id: id, speed: speed)
            reloadTimeline(seekTo: time)
            statusMessage = "Speed \(String(format: "%g", speed))×"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }
}
