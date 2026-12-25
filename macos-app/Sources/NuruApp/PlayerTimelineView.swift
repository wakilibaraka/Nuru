// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

import AppKit
import AVFoundation
import CoreGraphics
import ImageIO
import NuruCore
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

extension PlayerScreen {
    // MARK: - Timeline

    var timelineBar: some View {
        VStack(spacing: 4) {
            HStack(spacing: 7) {
                Text("TIMELINE")
                    .font(NuruTypography.heading(size: 10, weight: .bold))
                    .tracking(0.8)
                    .foregroundStyle(palette.textSecondary)
                Text(projectTitle)
                    .font(NuruTypography.ui(size: 11, weight: .medium))
                    .foregroundStyle(palette.textMuted)
                    .lineLimit(1)
                    .frame(maxWidth: 110, alignment: .leading)
                Button("Add Clip…", action: chooseFile)
                    .keyboardShortcut("o", modifiers: [.command])
                Button("Split", action: splitAtPlayhead)
                    .disabled(splitTarget == nil)
                    .help("Split / Blade (\(keymap.binding(for: .split).primary.displayString))")
                Button("Trim In", action: trimStartAtPlayhead)
                    .disabled(trimTarget == nil)
                    .help("Mark In / Trim Head (\(keymap.binding(for: .markIn).primary.displayString))")
                Button("Trim Out", action: trimEndAtPlayhead)
                    .disabled(trimTarget == nil)
                    .help("Mark Out / Trim Tail (\(keymap.binding(for: .markOut).primary.displayString))")
                Button("Delete", action: deleteSelectedClip)
                    .disabled(selectedVideoClip == nil)
                    .help("Ripple Delete (\(keymap.binding(for: .rippleDelete).primary.displayString))")
                Button("Rename…", action: beginRenameSelected)
                    .disabled(selectedVideoClip == nil)
                Button("Copy", action: copySelectedClip)
                    .keyboardShortcut("c", modifiers: [.command])
                    .disabled(selectedVideoClip == nil)
                Button("Paste", action: pasteAtPlayhead)
                    .keyboardShortcut("v", modifiers: [.command])
                    .disabled(!hasCopiedClip)
                Button("Undo", action: undoEdit)
                    .disabled(!(timeline?.canUndo ?? false))
                    .help("Undo (\(keymap.binding(for: .undo).primary.displayString))")
                Button("Redo", action: redoEdit)
                    .disabled(!(timeline?.canRedo ?? false))
                    .help("Redo (\(keymap.binding(for: .redo).primary.displayString))")
                Button("Marker") { addMarkerAtPlayhead() }
                    .disabled(!engine.hasMedia)
                    .help("Add Marker (\(keymap.binding(for: .addMarker).primary.displayString))")
                Spacer(minLength: 4)
                if !markers.isEmpty {
                    Text("\(markers.count) M")
                        .font(NuruTypography.mono(size: 9, weight: .semibold))
                        .foregroundStyle(palette.accentAmber)
                }
                Button("Export…") {
                    exporter.clear()
                    showExportSheet = true
                }
                .disabled(videoClips.isEmpty)
                .tint(palette.accentAmber)
            }
            .controlSize(.small)
            .padding(.horizontal, 12)
            if let range = rangeSelection {
                HStack(spacing: 8) {
                    Text(String(format: "Range %.2fs – %.2fs (%.2fs)", range.lowerBound, range.upperBound, range.upperBound - range.lowerBound))
                        .font(NuruTypography.mono(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accentAmber)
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
            }
            GeometryReader { geometry in
                ScrollView(.horizontal, showsIndicators: true) {
                let width = max(geometry.size.width * CGFloat(timelineZoom) - 32, 1)
                let total = max(timeline?.duration ?? 0, 0.01)
                let playhead = min(max(engine.currentTime / total, 0), 1)
                ZStack(alignment: .topLeading) {
                    RoundedRectangle(cornerRadius: 6)
                        .fill(palette.surfaceElevated)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .strokeBorder(palette.borderHairline, lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                        .gesture(
                            DragGesture(minimumDistance: 1)
                                .onChanged { value in
                                    let t = min(max(Double((value.location.x - 16) / width) * total, 0), total)
                                    if NSEvent.modifierFlags.contains(.shift) {
                                        let anchor = rangeAnchor ?? engine.currentTime
                                        rangeAnchor = anchor
                                        rangeSelection = min(anchor, t)...max(anchor, t)
                                    } else {
                                        engine.seek(to: t)
                                    }
                                }
                                .onEnded { _ in
                                    rangeAnchor = nil
                                    if let r = rangeSelection, r.upperBound - r.lowerBound < 0.05 {
                                        rangeSelection = nil
                                    }
                                }
                        )
                    ForEach(videoClips, id: \.id) { clip in
                        let x = CGFloat(clip.start / total) * width
                        let w = max(CGFloat(clip.duration / total) * width, 2)
                        let dragging = clip.id == dragClipID
                        clipBar(clip: clip, width: width, total: total)
                            .frame(width: max(w - 1, 1), height: 36)
                            .offset(x: 16 + x + (dragging ? dragOffsetX : 0), y: 8)
                            .zIndex(dragging ? 2 : 1)
                    }
                    ForEach(audioTrackClips, id: \.clip.id) { entry in
                        let x = CGFloat(entry.clip.start / total) * width
                        let w = max(CGFloat(entry.clip.duration / total) * width, 2)
                        audioLaneBar(clip: entry.clip, width: width, total: total)
                            .frame(width: max(w - 1, 1), height: 7)
                            .offset(x: 16 + x, y: 49 + CGFloat(entry.lane) * 8)
                            .zIndex(1)
                    }
                    ForEach(overlayTrackClips, id: \.clip.id) { entry in
                        let x = CGFloat(entry.clip.start / total) * width
                        let w = max(CGFloat(entry.clip.duration / total) * width, 2)
                        overlayLaneBar(clip: entry.clip)
                            .frame(width: max(w - 1, 1), height: 7)
                            .offset(x: 16 + x, y: 84 + CGFloat(entry.lane) * 0)
                            .zIndex(1)
                    }
                    if let range = rangeSelection {
                        let rx = 16 + CGFloat(range.lowerBound / total) * width
                        let rw = max(CGFloat((range.upperBound - range.lowerBound) / total) * width, 2)
                        Rectangle()
                            .fill(Color.orange.opacity(0.28))
                            .overlay(Rectangle().strokeBorder(Color.orange, lineWidth: 1))
                            .frame(width: rw, height: 52)
                            .offset(x: rx, y: 0)
                            .allowsHitTesting(false)
                            .zIndex(1)
                    }
                    if let trim = trimDrag {
                        let tx = 16 + CGFloat(min(max(trim.time, 0), total) / total) * width
                        Rectangle()
                            .fill(Color.white.opacity(0.9))
                            .frame(width: 2, height: 93)
                            .offset(x: tx - 1)
                            .zIndex(3)
                    }
                    ForEach(markers) { marker in
                        let mx = 16 + CGFloat(min(max(marker.time / total, 0), 1)) * width
                        Rectangle()
                            .fill(palette.accentAmber)
                            .frame(width: 7, height: 7)
                            .rotationEffect(.degrees(45))
                            .offset(x: mx - 3.5, y: 1)
                            .help("\(marker.label) @ \(VideoPlaybackEngine.format(seconds: marker.time, fps: timelineFPS))")
                            .onTapGesture { engine.seek(to: marker.time) }
                            .zIndex(3)
                    }
                    Rectangle()
                        .fill(palette.textPrimary)
                        .frame(width: 2, height: 93)
                        .offset(x: 15 + CGFloat(playhead) * width)
                        .zIndex(3)
                        .allowsHitTesting(false)
                }
                .frame(width: width + 32, height: 100)
                }
                .frame(height: 100)
            }
            .frame(height: 112)
        }
        .padding(.vertical, 6)
        .background(palette.surfacePanel)
    }

    func clipBar(clip: ClipInfo, width: CGFloat, total: Double) -> some View {
        let selected = clip.id == selectedClipID
        let barWidth = max(CGFloat(clip.duration / max(total, 0.01)) * width - 1, 1)
        return ZStack {
            RoundedRectangle(cornerRadius: 4)
                .fill(NuruClipColorTag.amber.color.opacity(selected ? 0.95 : 0.78))
            if let thumb = thumbnails[clip.id] {
                // Exact frame before .clipped(): scaledToFill otherwise grows
                // to the full clip width and overflows the 36 pt timeline bar.
                Image(decorative: thumb, scale: 1)
                    .resizable()
                    .scaledToFill()
                    .frame(width: barWidth, height: 36, alignment: .leading)
                    .clipped()
                    .opacity(selected ? 0.95 : 0.85)
                RoundedRectangle(cornerRadius: 4)
                    .fill(Color.black.opacity(0.35))
            }
            VStack(alignment: .leading, spacing: 0) {
                Spacer(minLength: 0)
                Text(clip.speed == 1.0 ? clip.name : "\(clip.name)  \(String(format: "%g", clip.speed))×")
                    .font(.system(size: 9))
                    .foregroundStyle(.white)
                    .lineLimit(1)
                    .padding(.horizontal, 4)
                    .padding(.vertical, 1)
                    .background(Color.black.opacity(0.45))
                Spacer(minLength: 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
                .overlay(
                    RoundedRectangle(cornerRadius: 4)
                        .strokeBorder(selected ? palette.accentAmber : NuruClipColorTag.amber.color.opacity(0.6), lineWidth: selected ? 2 : 1)
                )
            if selected {
                HStack(spacing: 0) {
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 5, height: 22)
                        .padding(.leading, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .start, width: width, total: total))
                        .help("Drag to trim the head (ripple)")
                    Spacer(minLength: 0)
                    RoundedRectangle(cornerRadius: 2)
                        .fill(Color.white.opacity(0.45))
                        .frame(width: 5, height: 22)
                        .padding(.trailing, 2)
                        .contentShape(Rectangle())
                        .highPriorityGesture(trimGesture(for: clip, edge: .end, width: width, total: total))
                        .help("Drag to trim the tail (ripple)")
                }
            }
        }
        .contentShape(Rectangle())
        .onTapGesture(count: 2) {
            selectedClipID = clip.id
            beginRenameSelected()
        }
        .onTapGesture {
            selectedClipID = clip.id
        }
        .contextMenu {
            Button("Rename Clip…") {
                selectedClipID = clip.id
                beginRenameSelected()
            }
            Button("Copy Clip") {
                selectedClipID = clip.id
                copySelectedClip()
            }
            Button("Paste at Playhead") { pasteAtPlayhead() }
            Divider()
            Button("Move to Playhead") {
                selectedClipID = clip.id
                moveClip(id: clip.id, to: engine.currentTime)
            }
            Menu("Speed") {
                Button("50% — slow motion") { setClipSpeed(clip.id, speed: 0.5) }
                Button("100% — normal") { setClipSpeed(clip.id, speed: 1.0) }
                Button("200% — fast") { setClipSpeed(clip.id, speed: 2.0) }
                Button("400%") { setClipSpeed(clip.id, speed: 4.0) }
            }
            Divider()
            Button("Clap Sync with Audio…") { chooseBackupForClapSync(clip) }
            Divider()
            Button("Delete Clip") {
                selectedClipID = clip.id
                deleteSelectedClip()
            }
        }
        .gesture(
            DragGesture(minimumDistance: 6)
                .onChanged { value in
                    if dragClipID == nil {
                        engine.pause()
                        selectedClipID = clip.id
                        dragClipID = clip.id
                    }
                    dragOffsetX = value.translation.width
                }
                .onEnded { value in
                    let id = dragClipID ?? clip.id
                    let seconds = Double(value.translation.width / width) * total
                    dragClipID = nil
                    dragOffsetX = 0
                    let target = max(clip.start + seconds, 0)
                    moveClip(id: id, to: target)
                }
        )
    }

    func trimGesture(for clip: ClipInfo, edge: TrimEdge, width: CGFloat, total: Double) -> some Gesture {
        DragGesture(minimumDistance: 2)
            .onChanged { value in
                let delta = Double(value.translation.width / width) * total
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

    var overlayTrackClips: [(lane: Int, clip: ClipInfo)] {
        (timeline?.clips ?? []).compactMap { clip in
            guard clip.kind == "title" || clip.kind == "image" else { return nil }
            switch clip.track {
            case .overlay(let index): return (Int(index), clip)
            default: return nil
            }
        }
    }

    func overlayLaneBar(clip: ClipInfo) -> some View {
        let color = clip.kind == "title" ? Color.yellow : Color.teal
        return RoundedRectangle(cornerRadius: 2)
            .fill(color.opacity(0.85))
            .overlay(alignment: .leading) {
                Text("\(clip.kind == "title" ? "T" : "PiP") \(clip.name)")
                    .font(.system(size: 6))
                    .foregroundStyle(.black)
                    .lineLimit(1)
                    .padding(.horizontal, 2)
            }
            .contextMenu {
                Button("Remove Overlay Clip") { removeClipOnly(clip.id) }
                Button("Rename…") { selectedClipID = clip.id; beginRenameSelected() }
            }
    }

    var effectRow: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            HStack(spacing: 10) {
                Text("Aspect")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                ForEach(aspectPresets, id: \.label) { preset in
                    Button(preset.label) { setCrop(preset.aspect) }
                        .buttonStyle(.borderless)
                        .font(.caption)
                        .foregroundStyle(cropMatches(preset.aspect) ? Color.orange : Color.primary)
                        .help(preset.help)
                }
                Divider().frame(height: 14)
                Text("FX")
                    .font(.system(size: 10))
                    .foregroundStyle(.secondary)
                Toggle("B&W", isOn: Binding(
                    get: { engine.renderParameters.fx.blackAndWhite },
                    set: { engine.renderParameters.fx.blackAndWhite = $0; scheduleAutosave() }
                ))
                .toggleStyle(.button)
                .controlSize(.mini)
                Toggle("Chroma key", isOn: Binding(
                    get: { engine.renderParameters.fx.chromaKey },
                    set: { engine.renderParameters.fx.chromaKey = $0; scheduleAutosave() }
                ))
                .toggleStyle(.button)
                .controlSize(.mini)
                fxSlider("Grain", \.grain)
                fxSlider("Vignette", \.vignette)
                fxSlider("Blur", \.blur)
                Divider().frame(height: 14)
                Button("Add Title…") {
                    titleOverlayIndex = 0
                    titleTemplateName = ""
                    showTitleSheet = true
                }
                .controlSize(.small)
                .fixedSize()
                Divider().frame(height: 14)
                if let clip = selectedAudioClip {
                    Menu("Vol \(Int(clip.volume * 100))%") {
                        ForEach([0.0, 0.5, 1.0, 1.5, 2.0], id: \.self) { value in
                            Button("\(Int(value * 100))%") { setClipVolume(clip.id, volume: value) }
                        }
                    }
                    .fixedSize()
                    Toggle("M", isOn: Binding(
                        get: { clip.muted },
                        set: { setClipMuted(clip.id, $0) }
                    ))
                    .toggleStyle(.button).controlSize(.mini)
                    .help("Mute selected clip")
                    Toggle("S", isOn: Binding(
                        get: { clip.solo },
                        set: { setClipSolo(clip.id, $0) }
                    ))
                    .toggleStyle(.button).controlSize(.mini)
                    .help("Solo selected clip")
                }
                Menu("Tools") {
                    Toggle("Before/After Wipe", isOn: Binding(
                        get: { showWipe },
                        set: { on in showWipe = on; if on, let buffer = analysisFrame() { wipeImage = FrameAnalysis.image(from: buffer) } }
                    ))
                    Menu("Reference Wipe") {
                        Button("Load Reference Still…") { chooseReferenceStill() }
                        Divider()
                        Button("Split L/R") { setReferenceWipeMode(.splitLR) }
                        Button("Split T/B") { setReferenceWipeMode(.splitTB) }
                        Button("Diff ×2") { setReferenceWipeMode(.diff) }
                        Divider()
                        Button("Clear Reference") { clearReferenceWipe() }
                            .disabled(engine.renderParameters.referenceWipe.texture == nil)
                    }
                    Toggle("Scopes", isOn: Binding(
                        get: { showScopes },
                        set: { on in showScopes = on; if on, let buffer = analysisFrame() { scopeData = FrameAnalysis.analyze(pixelBuffer: buffer) } }
                    ))
                    Divider()
                    Button("Auto-Reframe Subject (crop)") { autoReframe() }
                        .disabled(!engine.hasMedia)
                    Button("Save Current Look to Selected Clip") { saveLookToSelected() }
                        .disabled(selectedVideoClip == nil)
                    Button("Restore Selected Clip Look") { restoreLookForSelected() }
                        .disabled(selectedVideoClip == nil)
                    Menu("Project Canvas") {
                        Button("Auto (follow first clip)") { setProjectCanvas(nil, nil) }
                        Button("1920 × 1080") { setProjectCanvas(1920, 1080) }
                        Button("1080 × 1920") { setProjectCanvas(1080, 1920) }
                        Button("1080 × 1080") { setProjectCanvas(1080, 1080) }
                    }
                    Divider()
                    Button("Zoom Timeline In") { timelineZoom = min(12, timelineZoom * 1.5) }
                    Button("Zoom Timeline Out") { timelineZoom = max(1, timelineZoom / 1.5) }
                    Button("Zoom Timeline 100%") { timelineZoom = 1 }
                    Divider()
                    Button("Recovery Snapshots…") { showSnapshots = true }
                    Button("Kioo Session & LAN Handoff…") { showKiooSheet = true }
                    Button("Relink Missing Media…") { refreshMissingMedia(); showRelink = true }
                    Button("Save Copy with Media…") { collectProjectWithMedia() }
                    Button("Diagnostics…") { openDiagnostics() }
                    Divider()
                    Button("Local AI: Captions, Assistant, Command Bus…") {
                        speechEngines = LocalEngines.speechEngines()
                        showLocalAI = true
                    }
                }
                .fixedSize()
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
        }
    }

    var aspectPresets: [(label: String, aspect: Double, help: String)] {
        [
            ("16:9", 16.0 / 9.0, "Landscape YouTube / TV"),
            ("9:16 Short", 9.0 / 16.0, "Vertical Reels / Shorts / TikTok"),
            ("4:5", 4.0 / 5.0, "Portrait social post"),
            ("1:1", 1.0, "Square post"),
            ("Scope 2.39", 2.39, "Cinema scope"),
        ]
    }

    func cropMatches(_ aspect: Double) -> Bool {
        guard let cropAspect else { return false }
        return abs(cropAspect - aspect) < 0.01
    }

    func fxSlider(
        _ name: String, _ keyPath: WritableKeyPath<NuruPlayer.FXSettings, Float>
    ) -> some View {
        HStack(spacing: 4) {
            Text(name)
                .font(.system(size: 10))
                .foregroundStyle(.secondary)
            Slider(value: Binding(
                get: { Double(engine.renderParameters.fx[keyPath: keyPath]) },
                set: { engine.renderParameters.fx[keyPath: keyPath] = Float($0); scheduleAutosave() }
            ), in: 0...1)
            .frame(width: 70)
            Text(String(format: "%.1f", engine.renderParameters.fx[keyPath: keyPath]))
                .font(.system(size: 10, design: .monospaced))
                .foregroundStyle(.secondary)
        }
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
                Text("Overlay 1").tag(0)
                Text("Overlay 2").tag(1)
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
                halign: "center", valign: "center", fontFamily: "Helvetica Neue"
            )
            showTitleSheet = false
            reloadTimeline(seekTo: at)
            statusMessage = "Added title on Overlay \(titleOverlayIndex + 1)"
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
            statusMessage = "Added PiP \(url.lastPathComponent) on Overlay \(overlayIndex + 1)"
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
            case .narration: return (4, clip)
            default: return nil
            }
        }
    }

    func audioLaneBar(clip: ClipInfo, width: CGFloat, total: Double) -> some View {
        let narration = clip.track == .narration
        let audible = isClipAudible(clip)
        let selected = clip.id == selectedClipID
        let peaks = clip.path.flatMap { waveforms[$0] } ?? []
        return RoundedRectangle(cornerRadius: 2)
            .fill((narration ? Color.purple : Color.blue).opacity(audible ? 0.8 : 0.25))
            .overlay {
                if !peaks.isEmpty {
                    Canvas { context, size in
                        let count = peaks.count
                        guard count > 0, size.width > 2 else { return }
                        let barW = max(size.width / CGFloat(count), 1)
                        var path = Path()
                        for (index, peak) in peaks.enumerated() {
                            let h = max(CGFloat(peak) * size.height, 0.6)
                            let x = CGFloat(index) * barW
                            path.addRect(CGRect(x: x, y: (size.height - h) / 2, width: max(barW * 0.7, 0.7), height: h))
                        }
                        context.fill(path, with: .color(.white.opacity(audible ? 0.55 : 0.22)))
                    }
                }
            }
            .overlay(alignment: .leading) {
                if peaks.isEmpty {
                    Text(clip.name)
                        .font(.system(size: 6))
                        .foregroundStyle(.white)
                        .lineLimit(1)
                        .padding(.horizontal, 2)
                }
            }
            .overlay(RoundedRectangle(cornerRadius: 2).strokeBorder(Color.white, lineWidth: selected ? 1.5 : 0))
            .onTapGesture {
                selectedClipID = clip.id
            }
            .contextMenu {
                Button(clip.muted ? "Unmute Clip" : "Mute Clip") { toggleMute(clip.id) }
                Button(clip.solo ? "Clear Solo" : "Solo Clip") { toggleSolo(clip.id) }
                Divider()
                Button("Volume 0%") { setClipVolume(clip.id, volume: 0.0) }
                Button("Volume 50%") { setClipVolume(clip.id, volume: 0.5) }
                Button("Volume 100%") { setClipVolume(clip.id, volume: 1.0) }
                Button("Volume 150%") { setClipVolume(clip.id, volume: 1.5) }
                Button("Volume 200%") { setClipVolume(clip.id, volume: 2.0) }
                Menu("Speed") {
                    Button("50%") { setClipSpeed(clip.id, speed: 0.5) }
                    Button("100%") { setClipSpeed(clip.id, speed: 1.0) }
                    Button("200%") { setClipSpeed(clip.id, speed: 2.0) }
                }
                Divider()
                Button("Remove Audio Clip") { removeClipOnly(clip.id) }
            }
            .help("\(clip.name) — volume \(Int(clip.volume * 100))%\(audible ? "" : " (muted)")")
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
        _ url: URL, trackIndex: Int, narration: Bool, at: Double, inpoint: Double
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
        do {
            _ = try project.addClip(spec: ClipSpec(
                path: url.path, track: track, at: start, duration: duration,
                hasVideo: false, hasAudio: true, srcWidth: 0, srcHeight: 0,
                srcDuration: sourceDuration
            ))
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = "Added \(url.lastPathComponent) to \(narration ? "Narration" : "Audio \(trackIndex + 1)")"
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
