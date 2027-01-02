// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D4: Studio v2 Video / Photo export sheets.

import AppKit
import NuruPlayer
import SwiftUI
import UniformTypeIdentifiers

extension PlayerScreen {
    @ViewBuilder
    var exportSheet: some View {
        Group {
            if isPhotoModeActive {
                photoExportSheet
            } else {
                videoExportSheet
            }
        }
        .frame(width: 780, height: 560)
        .background(palette.canvasBg)
        .preferredColorScheme(shellLayout.isLightTheme ? .light : .dark)
        .tint(palette.accentAmber)
    }

    // MARK: - Shared actions

    func openExportSheet() {
        if isPhotoModeActive {
            guard !photoStudio.picks.isEmpty || photoStudio.selectedItem != nil || photoStudio.isBusy else {
                statusMessage = "Pick a photo (P or K) to export"
                return
            }
            showExportSheet = true
            return
        }
        guard !videoClips.isEmpty || exporter.isExporting else { return }
        if !exporter.isExporting { exporter.clear() }
        showExportSheet = true
    }

    var defaultVideoExportStem: String {
        let base = projectTitle.trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "/", with: "-")
        return "\(base.isEmpty ? "Nuru" : base)-\(exportCodec.plannerId)"
    }

    var exportSheetDuration: Double {
        var duration = videoClips.map { $0.start + $0.duration }.max() ?? 0
        if exportRangeOnly, let range = rangeSelection {
            duration = min(duration, range.upperBound) - max(0, range.lowerBound)
        }
        return max(duration, 0)
    }

    func applyVideoExportPreset(_ preset: VideoExportSheetPreset) {
        switch preset {
        case .fcpxml110:
            showExportSheet = false
            exportDirectorFcpxml()
        case .capcutFolder:
            showExportSheet = false
            exportDirectorCapCut()
        case .hevc10MOV, .h264MP4, .social9x16, .audioFLAC:
            if let codec = preset.codec { applyExportFormat(codec) }
            exportAspectMode = preset.aspectMode ?? .source
            exportNotice = nil
        }
    }

    func isVideoSheetPresetActive(_ preset: VideoExportSheetPreset) -> Bool {
        preset.matches(codec: exportCodec, aspectMode: exportAspectMode)
    }

    func chooseVideoExportDestination() {
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Use Folder"
        panel.message = "Choose destination folder for the exported video"
        if panel.runModal() == .OK, let url = panel.url {
            videoExportDestination = url
        }
        restoreMainWindowFocus()
    }

    func beginVideoSheetExport() {
        guard !videoClips.isEmpty, !exporter.isExporting else { return }
        let folder = videoExportDestination
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        let raw = videoExportFileName.trimmingCharacters(in: .whitespacesAndNewlines)
        let input = raw.isEmpty ? defaultVideoExportStem : raw
        let parsed = URL(fileURLWithPath: input).deletingPathExtension().lastPathComponent
        let stem = parsed.isEmpty ? defaultVideoExportStem : parsed
        let ext = exportCodec.fileExtension
        var url = folder.appendingPathComponent("\(stem).\(ext)")
        var index = 2
        while FileManager.default.fileExists(atPath: url.path) {
            url = folder.appendingPathComponent("\(stem)_\(index).\(ext)")
            index += 1
        }
        startExport(to: url)
    }

    func exportPhotoFromSheet() {
        let options = photoExportOptions
        let started = photoStudio.exportBatchAsync(
            formatName: options.format.exportFormat.rawValue,
            to: photoStudio.exportFolder.path,
            mode: options.scope.exportMode,
            maxDimension: options.resize.maxDimension,
            quality: options.clampedQuality,
            includeEXIF: options.includeEXIF,
            watermarkText: options.effectiveWatermarkText
        )
        if !started { statusMessage = photoStudio.status }
    }

    // MARK: - Video sheet

    var videoExportSheet: some View {
        HStack(spacing: 0) {
            videoExportPreviewColumn
                .frame(width: 310)
                .background(palette.surfacePanel)
            Rectangle().fill(palette.borderHairline).frame(width: 1)
            videoExportControlsColumn
                .frame(maxWidth: .infinity)
                .background(palette.canvasBg)
        }
    }

    var videoExportPreviewColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("VIDEO EXPORT")
                .font(NuruTypography.mono(size: 9, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(palette.accentText)
            ZStack {
                palette.stageBg
                if !videoClips.isEmpty {
                    PlayerSurface(engine: engine)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "film")
                            .font(.system(size: 22))
                            .foregroundStyle(palette.textMuted)
                        Text("No clip loaded")
                            .font(NuruTypography.ui(size: 11))
                            .foregroundStyle(palette.textMuted)
                    }
                }
            }
            .aspectRatio(16.0 / 9.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusCard)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
            Text(projectTitle)
                .font(NuruTypography.ui(size: 12, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
            VStack(spacing: 7) {
                videoSummaryRow("Resolution", videoSheetResolutionText)
                videoSummaryRow("Frame rate", String(format: "%.3g fps", timelineFPS))
                videoSummaryRow("Duration", VideoPlaybackEngine.format(seconds: exportSheetDuration, fps: timelineFPS))
                videoSummaryRow("Estimated size", videoSheetEstimatedSizeText)
            }
            .padding(10)
            .background(palette.surfaceWell)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusCard)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
            if exportAspectMode != .source {
                Text(aspectTargetSummary)
                    .font(NuruTypography.mono(size: 9, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    var videoSheetResolutionText: String {
        if let plan = exportPlan { return "\(plan.width) × \(plan.height)" }
        if let size = exportOutputSize { return "\(size.width) × \(size.height)" }
        return "—"
    }

    var videoSheetEstimatedSizeText: String {
        if let estimate = exportPlan?.estimatedBytes {
            return String(format: "%.1f MB", estimate / 1_048_576.0)
        }
        return "—"
    }

    func videoSummaryRow(_ label: String, _ value: String) -> some View {
        HStack(spacing: 8) {
            Text(label)
                .font(NuruTypography.ui(size: 10))
                .foregroundStyle(palette.textMuted)
            Spacer(minLength: 6)
            Text(value)
                .font(NuruTypography.mono(size: 10, weight: .semibold))
                .foregroundStyle(palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.75)
        }
    }

    var videoExportControlsColumn: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Export Video")
                            .font(NuruTypography.ui(size: 15, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Button {
                            showExportSheet = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 24, height: 24)
                                .background(palette.surfacePanel)
                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                        }
                        .buttonStyle(.plain)
                        .help("Close")
                    }
                    Text("Quick Presets")
                        .font(NuruTypography.mono(size: 9, weight: .bold))
                        .foregroundStyle(palette.textMuted)
                    LazyVGrid(
                        columns: [GridItem(.flexible(), spacing: 6), GridItem(.flexible(), spacing: 6)],
                        spacing: 6
                    ) {
                        ForEach(VideoExportSheetPreset.allCases) { preset in
                            ExportSheetPill(
                                title: preset.title,
                                active: isVideoSheetPresetActive(preset),
                                palette: palette
                            ) {
                                applyVideoExportPreset(preset)
                            }
                            .disabled(exporter.isExporting)
                        }
                    }
                    Divider().overlay(palette.borderHairline)
                    VStack(alignment: .leading, spacing: 5) {
                        Text("FILENAME")
                            .font(NuruTypography.mono(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                        HStack(spacing: 6) {
                            TextField(defaultVideoExportStem, text: $videoExportFileName)
                                .textFieldStyle(.plain)
                                .font(NuruTypography.ui(size: 11, weight: .medium))
                                .foregroundStyle(palette.textPrimary)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 6)
                                .background(palette.surfaceWell)
                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.radiusControl)
                                        .strokeBorder(palette.borderHairline, lineWidth: 1)
                                )
                                .disabled(exporter.isExporting)
                            Text(".\(exportCodec.fileExtension)")
                                .font(NuruTypography.mono(size: 10, weight: .semibold))
                                .foregroundStyle(palette.textSecondary)
                        }
                    }
                    VStack(alignment: .leading, spacing: 5) {
                        Text("DESTINATION")
                            .font(NuruTypography.mono(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                        HStack(spacing: 8) {
                            Image(systemName: "folder")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.textSecondary)
                            Text(videoExportDestination.path)
                                .font(NuruTypography.mono(size: 9.5))
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 4)
                            Button("Choose…") { chooseVideoExportDestination() }
                                .buttonStyle(.plain)
                                .font(NuruTypography.ui(size: 10, weight: .semibold))
                                .foregroundStyle(palette.accentText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.surfacePanel)
                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.radiusControl)
                                        .strokeBorder(palette.borderHairline, lineWidth: 1)
                                )
                                .disabled(exporter.isExporting)
                        }
                        .padding(8)
                        .background(palette.surfaceWell)
                        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                        .overlay(
                            RoundedRectangle(cornerRadius: palette.radiusControl)
                                .strokeBorder(palette.borderHairline, lineWidth: 1)
                        )
                    }
                    VStack(alignment: .leading, spacing: 8) {
                        Text("MORE OPTIONS")
                            .font(NuruTypography.mono(size: 9, weight: .bold))
                            .foregroundStyle(palette.textMuted)
                        HStack(spacing: 12) {
                            Picker("Format", selection: Binding(
                                get: { exportCodec },
                                set: { applyExportFormat($0) }
                            )) {
                                ForEach(ExportCodec.allCases) { codec in
                                    Text(codec.displayName).tag(codec)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .disabled(exporter.isExporting)
                            Picker("Aspect", selection: $exportAspectMode) {
                                ForEach(ExportAspectMode.allCases) { mode in
                                    Text(mode.label).tag(mode)
                                }
                            }
                            .pickerStyle(.menu)
                            .labelsHidden()
                            .disabled(exporter.isExporting)
                            Spacer(minLength: 0)
                        }
                        .font(NuruTypography.ui(size: 10))
                        if let range = rangeSelection {
                            Toggle(
                                "Selected range only (\(String(format: "%.2f", range.lowerBound))s – \(String(format: "%.2f", range.upperBound))s)",
                                isOn: $exportRangeOnly
                            )
                            .font(NuruTypography.ui(size: 10))
                            .toggleStyle(.checkbox)
                            .disabled(exporter.isExporting)
                        }
                        if shellLayout.experienceMode != .essential {
                            Toggle("Normalize audio to −14 LUFS", isOn: $normalizeExportLUFS)
                                .font(NuruTypography.ui(size: 10))
                                .toggleStyle(.checkbox)
                                .disabled(exporter.isExporting)
                        }
                        if !exportCodec.isFFmpeg {
                            HStack(spacing: 10) {
                                Text("Also write:")
                                    .font(NuruTypography.ui(size: 10))
                                    .foregroundStyle(palette.textMuted)
                                ForEach(["1080p", "720p", "480p"], id: \.self) { id in
                                    Button {
                                        if exportBatchSizes.contains(id) { exportBatchSizes.remove(id) }
                                        else { exportBatchSizes.insert(id) }
                                    } label: {
                                        Label(id, systemImage: exportBatchSizes.contains(id) ? "checkmark.square.fill" : "square")
                                    }
                                    .buttonStyle(.plain)
                                    .font(NuruTypography.mono(size: 9, weight: .medium))
                                    .foregroundStyle(exportBatchSizes.contains(id) ? palette.accentText : palette.textSecondary)
                                    .disabled(exporter.isExporting)
                                }
                            }
                        }
                        if exportAspectMode == .dual {
                            Text("Writes 16:9 and 9:16 side by side files. Drag the 9:16 guide in the viewer to reframe.")
                                .font(NuruTypography.ui(size: 9.5))
                                .foregroundStyle(palette.textMuted)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                        if let preset = currentCropPreset {
                            Text("Crop: \(preset.label) — \(preset.social)")
                                .font(NuruTypography.ui(size: 9.5))
                                .foregroundStyle(palette.textMuted)
                        }
                        if let plan = exportPlan, plan.needsFfmpeg && FFmpeg.locate() == nil {
                            Text("ffmpeg was not found on PATH — install with: brew install ffmpeg")
                                .font(NuruTypography.ui(size: 10, weight: .medium))
                                .foregroundStyle(palette.accentText)
                        }
                    }
                    if let notice = exportNotice {
                        Text(notice)
                            .font(NuruTypography.ui(size: 10, weight: .medium))
                            .foregroundStyle(palette.accentText)
                    }
                    if let message = exporter.errorMessage {
                        Text(message)
                            .font(NuruTypography.ui(size: 10, weight: .medium))
                            .foregroundStyle(palette.accentRedText)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                    if let summary = exporter.summary {
                        Text(summary)
                            .font(NuruTypography.mono(size: 9.5))
                            .foregroundStyle(palette.textSecondary)
                            .textSelection(.enabled)
                            .fixedSize(horizontal: false, vertical: true)
                    }
                }
                .padding(20)
            }
            Divider().overlay(palette.borderHairline)
            videoExportFooter
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(palette.surfaceRail)
        }
    }

    var videoExportFooter: some View {
        HStack(spacing: 10) {
            if exporter.isExporting {
                ProgressView(value: exporter.progress)
                    .frame(width: 150)
                    .tint(palette.accentAmber)
                Text("\(Int(exporter.progress * 100))%")
                    .font(NuruTypography.mono(size: 10, weight: .bold))
                    .foregroundStyle(palette.textPrimary)
                Button("Cancel") { exporter.cancel() }
                    .buttonStyle(.plain)
                    .font(NuruTypography.ui(size: 11, weight: .semibold))
                    .foregroundStyle(palette.accentRedText)
                    .keyboardShortcut(.cancelAction)
            } else {
                if exporter.lastOutputURL != nil {
                    Button("Reveal") { exporter.revealInFinder() }
                        .buttonStyle(.plain)
                        .font(NuruTypography.ui(size: 10, weight: .semibold))
                        .foregroundStyle(palette.accentText)
                }
                Spacer()
                Button("Close") { showExportSheet = false }
                    .buttonStyle(.plain)
                    .font(NuruTypography.ui(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .keyboardShortcut(.cancelAction)
                Button {
                    beginVideoSheetExport()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10, weight: .bold))
                        Text("Export")
                            .font(NuruTypography.ui(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .foregroundStyle(palette.accentOnAmber)
                    .background(videoClips.isEmpty ? palette.textMuted.opacity(0.45) : palette.accentAmber)
                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(videoClips.isEmpty)
            }
        }
    }

    // MARK: - Photo sheet

    var photoExportSheet: some View {
        HStack(spacing: 0) {
            photoExportPreviewColumn
                .frame(width: 310)
                .background(palette.surfacePanel)
            Rectangle().fill(palette.borderHairline).frame(width: 1)
            photoExportControlsColumn
                .frame(maxWidth: .infinity)
                .background(palette.canvasBg)
        }
    }

    var photoExportScopeCount: Int {
        let options = photoExportOptions
        if options.scope == .allPicks { return photoStudio.picks.count }
        return photoStudio.selectedItem == nil ? 0 : 1
    }

    var photoExportPreviewColumn: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("PHOTO EXPORT")
                .font(NuruTypography.mono(size: 9, weight: .bold))
                .tracking(1.4)
                .foregroundStyle(palette.accentText)
            ZStack {
                palette.stageBg
                if let image = photoStudio.preview {
                    Image(decorative: image, scale: 1)
                        .resizable()
                        .scaledToFit()
                        .padding(8)
                } else {
                    VStack(spacing: 6) {
                        Image(systemName: "camera")
                            .font(.system(size: 22))
                            .foregroundStyle(palette.textMuted)
                        Text("No photo preview")
                            .font(NuruTypography.ui(size: 11))
                            .foregroundStyle(palette.textMuted)
                    }
                }
            }
            .aspectRatio(4.0 / 3.0, contentMode: .fit)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusCard)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
            VStack(alignment: .leading, spacing: 5) {
                Text(photoExportOptions.scope == .allPicks ? "ALL PICKS" : "SELECTED")
                    .font(NuruTypography.mono(size: 9, weight: .bold))
                    .foregroundStyle(palette.accentText)
                Text(photoExportOptions.scope == .allPicks
                     ? "\(photoStudio.picks.count) picked photo\(photoStudio.picks.count == 1 ? "" : "s")"
                     : (photoStudio.selectedItem?.name ?? "No photo selected"))
                    .font(NuruTypography.ui(size: 12, weight: .semibold))
                    .foregroundStyle(palette.textPrimary)
                    .lineLimit(2)
                if let size = photoStudio.selectedItem {
                    Text("\(size.width) × \(size.height) source")
                        .font(NuruTypography.mono(size: 9))
                        .foregroundStyle(palette.textMuted)
                }
            }
            .padding(10)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(palette.surfaceWell)
            .clipShape(RoundedRectangle(cornerRadius: palette.radiusCard))
            .overlay(
                RoundedRectangle(cornerRadius: palette.radiusCard)
                    .strokeBorder(palette.borderHairline, lineWidth: 1)
            )
            Text("Grade, LUT, crop, and border frame are baked into each export.")
                .font(NuruTypography.ui(size: 10))
                .foregroundStyle(palette.textMuted)
                .fixedSize(horizontal: false, vertical: true)
            Spacer(minLength: 0)
        }
        .padding(20)
    }

    var photoExportControlsColumn: some View {
        VStack(spacing: 0) {
            ScrollView {
                VStack(alignment: .leading, spacing: 12) {
                    HStack {
                        Text("Export Photos")
                            .font(NuruTypography.ui(size: 15, weight: .bold))
                            .foregroundStyle(palette.textPrimary)
                        Spacer()
                        Button {
                            showExportSheet = false
                        } label: {
                            Image(systemName: "xmark")
                                .font(.system(size: 10, weight: .bold))
                                .foregroundStyle(palette.textSecondary)
                                .frame(width: 24, height: 24)
                                .background(palette.surfacePanel)
                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                        }
                        .buttonStyle(.plain)
                        .help("Close")
                    }
                    photoOptionGroup("SCOPE") {
                        HStack(spacing: 6) {
                            ForEach(PhotoExportSheetScope.allCases) { scope in
                                ExportSheetPill(
                                    title: scope.title,
                                    active: photoExportOptions.scope == scope,
                                    palette: palette
                                ) {
                                    photoExportOptions.scope = scope
                                }
                                .disabled(photoStudio.isBusy || (scope == .selected && photoStudio.selectedItem == nil))
                            }
                        }
                    }
                    photoOptionGroup("FORMAT") {
                        HStack(spacing: 6) {
                            ForEach(PhotoExportSheetFormat.allCases) { format in
                                ExportSheetPill(
                                    title: format.title,
                                    active: photoExportOptions.format == format,
                                    palette: palette
                                ) {
                                    photoExportOptions.format = format
                                }
                                .disabled(photoStudio.isBusy)
                            }
                        }
                    }
                    photoOptionGroup("RESIZE") {
                        HStack(spacing: 6) {
                            ForEach(PhotoExportSheetResize.allCases) { resize in
                                ExportSheetPill(
                                    title: resize.title,
                                    active: photoExportOptions.resize == resize,
                                    palette: palette
                                ) {
                                    photoExportOptions.resize = resize
                                }
                                .disabled(photoStudio.isBusy)
                            }
                        }
                    }
                    photoOptionGroup("QUALITY") {
                        HStack(spacing: 10) {
                            NuruScrubber(
                                value: $photoExportOptions.quality,
                                range: 0.3...1.0,
                                defaultValue: 0.9,
                                step: 0.01,
                                palette: palette
                            )
                            Text("\(Int((photoExportOptions.clampedQuality * 100).rounded()))%")
                                .font(NuruTypography.mono(size: 10, weight: .semibold))
                                .foregroundStyle(palette.textPrimary)
                                .frame(width: 36, alignment: .trailing)
                        }
                        .disabled(photoStudio.isBusy)
                    }
                    photoOptionGroup("METADATA & WATERMARK") {
                        VStack(alignment: .leading, spacing: 8) {
                            Toggle("Keep EXIF metadata", isOn: $photoExportOptions.includeEXIF)
                                .font(NuruTypography.ui(size: 10, weight: .medium))
                                .toggleStyle(.checkbox)
                                .foregroundStyle(palette.textPrimary)
                            Toggle("Add watermark", isOn: $photoExportOptions.watermarkEnabled)
                                .font(NuruTypography.ui(size: 10, weight: .medium))
                                .toggleStyle(.checkbox)
                                .foregroundStyle(palette.textPrimary)
                            if photoExportOptions.watermarkEnabled {
                                TextField("Watermark text", text: $photoExportOptions.watermarkText)
                                    .textFieldStyle(.plain)
                                    .font(NuruTypography.ui(size: 10.5))
                                    .foregroundStyle(palette.textPrimary)
                                    .padding(.horizontal, 8)
                                    .padding(.vertical, 5)
                                    .background(palette.surfaceWell)
                                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: palette.radiusControl)
                                            .strokeBorder(palette.borderHairline, lineWidth: 1)
                                    )
                            }
                        }
                        .disabled(photoStudio.isBusy)
                    }
                    photoOptionGroup("DESTINATION") {
                        HStack(spacing: 8) {
                            Image(systemName: "folder")
                                .font(.system(size: 11))
                                .foregroundStyle(palette.textSecondary)
                            Text(photoStudio.exportFolder.path)
                                .font(NuruTypography.mono(size: 9.5))
                                .foregroundStyle(palette.textSecondary)
                                .lineLimit(1)
                                .truncationMode(.middle)
                            Spacer(minLength: 4)
                            Button("Choose…") { photoStudio.chooseExportFolder() }
                                .buttonStyle(.plain)
                                .font(NuruTypography.ui(size: 10, weight: .semibold))
                                .foregroundStyle(palette.accentText)
                                .padding(.horizontal, 8)
                                .padding(.vertical, 4)
                                .background(palette.surfacePanel)
                                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                                .overlay(
                                    RoundedRectangle(cornerRadius: palette.radiusControl)
                                        .strokeBorder(palette.borderHairline, lineWidth: 1)
                                )
                                .disabled(photoStudio.isBusy)
                        }
                        .padding(8)
                        .background(palette.surfaceWell)
                        .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                        .overlay(
                            RoundedRectangle(cornerRadius: palette.radiusControl)
                                .strokeBorder(palette.borderHairline, lineWidth: 1)
                        )
                    }
                    Text(photoStudio.status)
                        .font(NuruTypography.ui(size: 10))
                        .foregroundStyle(photoStudio.lastErrors.isEmpty ? palette.textSecondary : palette.accentRedText)
                        .fixedSize(horizontal: false, vertical: true)
                }
                .padding(20)
            }
            Divider().overlay(palette.borderHairline)
            photoExportFooter
                .padding(.horizontal, 20)
                .padding(.vertical, 12)
                .background(palette.surfaceRail)
        }
    }

    func photoOptionGroup<Content: View>(
        _ title: String, @ViewBuilder content: () -> Content
    ) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .font(NuruTypography.mono(size: 9, weight: .bold))
                .foregroundStyle(palette.textMuted)
            content()
        }
    }

    var photoExportAvailable: Bool {
        photoExportScopeCount > 0 || photoStudio.isBusy
    }

    var photoExportFooter: some View {
        HStack(spacing: 10) {
            if photoStudio.isBusy {
                ProgressView(value: photoStudio.progress)
                    .frame(width: 150)
                    .tint(palette.accentAmber)
                Text("Exporting…")
                    .font(NuruTypography.mono(size: 10, weight: .semibold))
                    .foregroundStyle(palette.textSecondary)
                Spacer()
                Button("Close") { showExportSheet = false }
                    .buttonStyle(.plain)
                    .font(NuruTypography.ui(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
            } else {
                Spacer()
                Button("Close") { showExportSheet = false }
                    .buttonStyle(.plain)
                    .font(NuruTypography.ui(size: 11, weight: .medium))
                    .foregroundStyle(palette.textSecondary)
                    .keyboardShortcut(.cancelAction)
                Button {
                    exportPhotoFromSheet()
                } label: {
                    HStack(spacing: 5) {
                        Image(systemName: "square.and.arrow.up")
                            .font(.system(size: 10, weight: .bold))
                        Text("Export")
                            .font(NuruTypography.ui(size: 11, weight: .bold))
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 6)
                    .foregroundStyle(palette.accentOnAmber)
                    .background(photoExportAvailable ? palette.accentAmber : palette.textMuted.opacity(0.45))
                    .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                }
                .buttonStyle(.plain)
                .keyboardShortcut(.defaultAction)
                .disabled(!photoExportAvailable)
            }
        }
    }
}

private struct ExportSheetPill: View {
    let title: String
    let active: Bool
    let palette: NuruPalette
    let action: () -> Void

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(NuruTypography.ui(size: 10, weight: active ? .bold : .medium))
                .foregroundStyle(active ? palette.accentOnAmber : palette.textPrimary)
                .lineLimit(1)
                .minimumScaleFactor(0.8)
                .frame(maxWidth: .infinity)
                .padding(.horizontal, 8)
                .padding(.vertical, 6)
                .background(active ? palette.accentAmber : palette.surfacePanel)
                .clipShape(RoundedRectangle(cornerRadius: palette.radiusControl))
                .overlay(
                    RoundedRectangle(cornerRadius: palette.radiusControl)
                        .strokeBorder(active ? palette.accentAmber.opacity(0.01) : palette.borderHairline, lineWidth: 1)
                )
        }
        .buttonStyle(.plain)
    }
}
