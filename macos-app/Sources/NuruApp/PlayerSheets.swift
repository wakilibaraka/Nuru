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
    // MARK: - Sheets

    var renameSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Rename Clip")
                .font(.headline)
            TextField("Clip name", text: $renameText)
                .textFieldStyle(.roundedBorder)
                .frame(width: 280)
                .onSubmit { commitRename() }
            HStack {
                Spacer()
                Button("Cancel") { showRenameSheet = false }
                    .keyboardShortcut(.cancelAction)
                Button("Rename") { commitRename() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(renameText.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding(20)
        .frame(width: 320)
    }

    var exportOutputSize: (width: Int, height: Int)? {
        guard let first = videoClips.first else { return nil }
        return ExportGeometry.outputSize(
            sourceWidth: Int(first.sourceWidth), sourceHeight: Int(first.sourceHeight),
            desqueeze: engine.renderParameters.desqueeze,
            crop: engine.renderParameters.crop
        )
    }

    var exportPlan: ExportPlanInfo? {
        guard let size = exportOutputSize else { return nil }
        var duration = videoClips.map { $0.start + $0.duration }.max() ?? 0
        if exportRangeOnly, let range = rangeSelection {
            duration = min(duration, range.upperBound) - max(0, range.lowerBound)
        }
        return try? ExportPlanner.plan(
            codec: exportCodec, duration: duration,
            canvasWidth: size.width, canvasHeight: size.height, sizeId: nil
        )
    }

    /// Target pixel sizes for each aspect version of the current picture.
    var aspectTargetSummary: String {
        guard let first = videoClips.first else { return "" }
        let base = engine.renderParameters.crop
        let targets = exportAspectMode.targets
        var lines: [String] = []
        for target in targets {
            var crop = base
            if let ratio = target.ratio {
                crop.aspect = ratio
                crop.centerX = target.id == "9x16" ? portraitReframeX : base.centerX
            }
            let size = ExportGeometry.outputSize(
                sourceWidth: Int(first.sourceWidth), sourceHeight: Int(first.sourceHeight),
                desqueeze: engine.renderParameters.desqueeze, crop: crop
            )
            lines.append("\(target.label): \(size.width) × \(size.height)")
        }
        return lines.joined(separator: "\n")
    }

    var legacyExportSheet: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Export Video")
                .font(.headline)
            Text("Bakes the grade, per-clip LUT looks, desqueeze, crop, GPU effects, titles, PiP and captions into the file.")
                .font(.caption)
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            Picker("Preset", selection: Binding(
                get: { exportPresetName },
                set: { applyExportPreset($0) }
            )) {
                if exportPresetName.hasPrefix("Custom") {
                    Text(exportPresetName).tag(exportPresetName)
                }
                ForEach(["Master — HEVC 10-bit", "Web — H.264 MP4", "Editing — ProRes 422", "Animation — GIF"], id: \.self) { name in
                    Text(name).tag(name)
                }
            }
            .pickerStyle(.menu)
            .disabled(exporter.isExporting)
            Picker("Format", selection: Binding(
                get: { exportCodec },
                set: { applyExportFormat($0) }
            )) {
                ForEach(ExportCodec.allCases) { codec in
                    Text(codec.displayName).tag(codec)
                }
            }
            .pickerStyle(.radioGroup)
            .disabled(exporter.isExporting)
            Picker("Aspect", selection: $exportAspectMode) {
                ForEach(ExportAspectMode.allCases) { mode in
                    Text(mode.label).tag(mode)
                }
            }
            .pickerStyle(.menu)
            .disabled(exporter.isExporting)
            if exportAspectMode != .source {
                Text(aspectTargetSummary)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if exportAspectMode == .dual {
                Text("Writes two files next to each other: 16:9 and 9:16. Drag the 9:16 guide in the viewer (Guides → 16:9 + 9:16) to reframe the vertical crop.")
                    .font(.caption2)
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
            }
            if let range = rangeSelection {
                Toggle("Export selected range only (\(String(format: "%.2f", range.lowerBound))s – \(String(format: "%.2f", range.upperBound))s)", isOn: $exportRangeOnly)
                    .font(.caption)
                    .disabled(exporter.isExporting)
            }
            if shellLayout.experienceMode != .essential {
                Toggle("Normalize audio to −14 LUFS", isOn: $normalizeExportLUFS)
                    .font(.caption)
                    .disabled(exporter.isExporting)
            }
            if let notice = exportNotice {
                Text(notice)
                    .font(.caption)
                    .foregroundStyle(.orange)
            }
            if let plan = exportPlan {
                Text("Planned by nuru-core export.rs: \(plan.width) × \(plan.height) · \(exportCodec.shortName)")
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .fixedSize(horizontal: false, vertical: true)
                if let estimate = plan.estimatedBytes {
                    Text("Estimated size: \(String(format: "%.1f", estimate / 1_048_576.0)) MB · \(plan.notes.joined(separator: "; "))")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                } else {
                    Text(plan.notes.joined(separator: "; "))
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                }
                if plan.needsFfmpeg && FFmpeg.locate() == nil {
                    Text("ffmpeg was not found on PATH — install with: brew install ffmpeg")
                        .font(.caption)
                        .foregroundStyle(.orange)
                }
            }
            if !exportCodec.isFFmpeg {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Multi-size batch (also writes these next to the file):")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    HStack(spacing: 14) {
                        ForEach(["1080p", "720p", "480p"], id: \.self) { id in
                            Button {
                                if exportBatchSizes.contains(id) {
                                    exportBatchSizes.remove(id)
                                } else {
                                    exportBatchSizes.insert(id)
                                }
                            } label: {
                                Label(id, systemImage: exportBatchSizes.contains(id) ? "checkmark.square.fill" : "square")
                            }
                            .buttonStyle(.plain)
                            .font(.caption)
                            .disabled(exporter.isExporting)
                        }
                    }
                }
            }
            if let preset = currentCropPreset {
                Text("Crop: \(preset.label) — \(preset.social)")
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            if exporter.isExporting {
                ProgressView(value: exporter.progress)
                    .frame(width: 320)
                Text("Exporting… \(Int(exporter.progress * 100)) %")
                    .font(.caption)
            }
            if let message = exporter.errorMessage {
                Text(message)
                    .font(.caption)
                    .foregroundStyle(.red)
            }
            if let summary = exporter.summary {
                Text(summary)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .textSelection(.enabled)
                    .fixedSize(horizontal: false, vertical: true)
            }
            HStack {
                if !exporter.isExporting, exporter.lastOutputURL != nil {
                    Button("Reveal in Finder") { exporter.revealInFinder() }
                }
                Spacer()
                if exporter.isExporting {
                    Button("Cancel Export") { exporter.cancel() }
                        .keyboardShortcut(.cancelAction)
                } else {
                    Button("Close") { showExportSheet = false }
                        .keyboardShortcut(.cancelAction)
                }
                Button("Export…") { beginExport() }
                    .keyboardShortcut(.defaultAction)
                    .disabled(exporter.isExporting || videoClips.isEmpty)
            }
        }
        .padding(20)
        .frame(width: 450)
    }

}
