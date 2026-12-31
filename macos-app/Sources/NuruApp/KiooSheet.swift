// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 7.2 + 7.3: Kioo session ingest, proxy relink & LAN handoff sheet.

import NuruCore
import NuruPlayer
import SwiftUI

struct KiooSheet: View {
    enum Tab: String, CaseIterable, Identifiable {
        case ingest = "Ingest & Relink"
        case lan = "LAN Handoff"
        var id: String { rawValue }
    }

    enum RatingFilter: String, CaseIterable, Identifiable {
        case all = "All"
        case circle = "CIRCLE"
        case keep = "KEEP"
        case ng = "NG"
        var id: String { rawValue }
    }

    let sessionResult: KiooSessionLoadResult?
    let statusMessage: String?
    @Binding var includeKeep: Bool
    @Binding var includeBCam: Bool
    let hasProjectClips: Bool

    let lanRunning: Bool
    let lanPort: UInt16
    let lanToken: String
    let lanAddresses: [String]
    let lanBonjourActive: Bool
    let lanError: String?
    let receivedSessions: [KiooSessionLoadResult]

    var onChooseSession: () -> Void
    var onBuildRoughCut: (KiooSessionLoadResult, Bool, Bool) -> Void
    var onBuildDirectorCut: (KiooSessionLoadResult, Bool, Bool) -> Void
    var onIngestGallery: (KiooSessionLoadResult) -> Void
    var onRelinkProxies: () -> Void
    var onExportFcpxml: () -> Void
    var onExportCapCut: () -> Void
    var onLoadReferenceStill: (URL) -> Void
    var onToggleLanServer: (Bool) -> Void
    var onRegenerateToken: () -> Void
    var onCopyToken: () -> Void
    var onSelectReceivedSession: (KiooSessionLoadResult) -> Void
    var onClose: () -> Void

    @State private var tab: Tab = .ingest
    @State private var ratingFilter: RatingFilter = .all

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text(NuruL10n.t("Kioo Session & LAN Handoff")).font(.headline)
                Spacer()
                Picker("", selection: $tab) {
                    ForEach(Tab.allCases) { t in
                        Text(NuruL10n.t(t.rawValue)).tag(t)
                    }
                }
                .pickerStyle(.segmented)
                .frame(width: 260)
            }

            if tab == .ingest {
                ingestTab
            } else {
                lanPlaceholderTab
            }

            if let statusMessage, !statusMessage.isEmpty {
                Text(statusMessage)
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .lineLimit(2)
            }

            HStack {
                Spacer()
                Button(NuruL10n.t("Close"), action: onClose).keyboardShortcut(.cancelAction)
            }
        }
        .padding(18)
        .frame(width: 680, height: 500)
    }

    private var ingestTab: some View {
        VStack(alignment: .leading, spacing: 10) {
            HStack(spacing: 8) {
                Button(NuruL10n.t("Open Session / Folder…"), action: onChooseSession)
                if let result = sessionResult {
                    Text(result.sessionURL.lastPathComponent)
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                        .lineLimit(1)
                }
                Spacer()
                let canRelink = hasProjectClips || (sessionResult.map { !$0.session.galleryItems.isEmpty || !$0.session.takes.isEmpty } ?? false)
                Button(NuruL10n.t("Relink Proxies → S5II Originals…"), action: onRelinkProxies)
                    .disabled(!canRelink)
                Button("FCPXML…", action: onExportFcpxml)
                    .disabled(!hasProjectClips)
                Button("CapCut + .srt…", action: onExportCapCut)
                    .disabled(!hasProjectClips)
            }

            if let result = sessionResult {
                let s = result.session
                let circleCount = s.takes.filter { $0.rating == "circle" }.count
                let keepCount = s.takes.filter { $0.rating == "keep" }.count
                let ngCount = s.takes.filter { $0.rating == "ng" }.count

                HStack(spacing: 12) {
                    summaryBadge("Session", s.sessionName)
                    summaryBadge("Camera", "\(s.cameraModel) fw \(s.cameraFirmware)")
                    summaryBadge("Aspect", s.deliveryAspect)
                    summaryBadge("CIRCLE", "\(circleCount)", tint: .green)
                    summaryBadge("KEEP", "\(keepCount)", tint: .orange)
                    summaryBadge("NG", "\(ngCount)", tint: .red)
                    if let plan = s.scenePlan, !plan.scenes.isEmpty {
                        summaryBadge("Scenes", "\(plan.scenes.count)", tint: .cyan)
                    }
                    if !s.galleryItems.isEmpty {
                        summaryBadge("Gallery", "\(s.galleryItems.count)", tint: .yellow)
                    } else if s.photoCullCount > 0 {
                        summaryBadge("Photos", "\(s.photoCullCount)")
                    }
                    if let tz = s.capturedTzOffset, !tz.isEmpty {
                        summaryBadge("TZ", tz)
                    }
                    if let place = s.location?.placeLabel, !place.isEmpty {
                        summaryBadge("GPS", place)
                    }
                    if s.lookRecipeCount > 0 {
                        summaryBadge("Looks", "\(s.lookRecipeCount)")
                    }
                    let editCount = s.galleryItems.filter { $0.mediaEditMeta != nil }.count
                    if editCount > 0 {
                        summaryBadge("Recipes", "\(editCount)", tint: .purple)
                    }
                    if !s.mediaEdits.isEmpty {
                        summaryBadge("Media Edits", "\(s.mediaEdits.count)", tint: .purple)
                    }
                }

                HStack(spacing: 10) {
                    Picker("Filter", selection: $ratingFilter) {
                        ForEach(RatingFilter.allCases) { f in
                            Text(f.rawValue).tag(f)
                        }
                    }
                    .labelsHidden()
                    .pickerStyle(.segmented)
                    .frame(width: 220)
                    Spacer()
                    Toggle("Include KEEP", isOn: $includeKeep).controlSize(.small)
                    Toggle("B-Cam → Overlay 1", isOn: $includeBCam).controlSize(.small)
                    if !s.galleryItems.isEmpty {
                        Button("Ingest Gallery (\(s.galleryItems.count))") {
                            onIngestGallery(result)
                        }
                        .controlSize(.small)
                    }
                    Button(NuruL10n.t(s.scenePlan != nil ? "Build Director Cut" : "Build Rough Cut")) {
                        if s.scenePlan != nil {
                            onBuildDirectorCut(result, includeKeep, includeBCam)
                        } else {
                            onBuildRoughCut(result, includeKeep, includeBCam)
                        }
                    }
                    .buttonStyle(.borderedProminent)
                    .tint(Color(red: 0.90, green: 0.65, blue: 0.25))
                    .disabled(s.takes.isEmpty)
                }

                let visibleTakes = filteredTakes(s.takes)
                let visibleGallery = filteredGallery(s.galleryItems)
                List {
                    if !visibleTakes.isEmpty {
                        Section("Takes (\(visibleTakes.count))") {
                            ForEach(visibleTakes, id: \.id) { take in
                                HStack(spacing: 10) {
                                    ratingPill(take.rating)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(take.takeLabel ?? take.slate)
                                                .font(.system(.caption, design: .monospaced).bold())
                                            Text(String(format: "%.1fs", take.durationSeconds))
                                                .font(.system(.caption2, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                            if take.squeezeFactor > 1.01 {
                                                Text(String(format: "%.2f×", take.squeezeFactor))
                                                    .font(.caption2)
                                                    .foregroundStyle(.orange)
                                            }
                                            if let lut = take.lutName, !lut.isEmpty {
                                                Text(lut)
                                                    .font(.caption2)
                                                    .foregroundStyle(.cyan)
                                            }
                                            if let vo = take.voiceoverCue, !vo.isEmpty {
                                                Text("VO_LATER")
                                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                                    .foregroundStyle(.cyan)
                                            }
                                            let cueCount = take.slateMarkersMs.count + take.takeMarkers.count + take.settingMarkers.count
                                            if cueCount > 0 {
                                                Text("\(cueCount) cue\(cueCount == 1 ? "" : "s")")
                                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                                    .foregroundStyle(.orange)
                                            }
                                        }
                                        Text([take.cameraFile, take.proxyFile].compactMap { $0 }.joined(separator: " ← "))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                        if !take.notes.isEmpty {
                                            Text(take.notes)
                                                .font(.caption2)
                                                .foregroundStyle(.secondary)
                                                .lineLimit(1)
                                        }
                                    }
                                    Spacer()
                                    if take.audioOffsetMs != 0 {
                                        Text("\(take.audioOffsetMs > 0 ? "+" : "")\(take.audioOffsetMs) ms")
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                    if !visibleGallery.isEmpty {
                        Section("Gallery & Proxies (\(visibleGallery.count))") {
                            ForEach(Array(visibleGallery.enumerated()), id: \.offset) { _, g in
                                HStack(spacing: 10) {
                                    ratingPill(g.rating)
                                    VStack(alignment: .leading, spacing: 2) {
                                        HStack(spacing: 6) {
                                            Text(g.customLabel ?? g.fileName)
                                                .font(.system(.caption, design: .monospaced).bold())
                                            Text(g.mediaType.uppercased())
                                                .font(.system(size: 9, weight: .bold, design: .monospaced))
                                                .foregroundStyle(.secondary)
                                            if let summary = KiooMediaEditSummary.short(for: g.mediaEditMeta) {
                                                Text(summary)
                                                    .font(.caption2)
                                                    .foregroundStyle(.cyan)
                                                    .lineLimit(1)
                                            } else if let look = g.lookRecipe, !look.isEmpty {
                                                Text(look)
                                                    .font(.caption2)
                                                    .foregroundStyle(.cyan)
                                                    .lineLimit(1)
                                            }
                                            if g.mediaEditMeta != nil {
                                                Text("RECIPE")
                                                    .font(.system(size: 8.5, weight: .bold, design: .monospaced))
                                                    .foregroundStyle(.purple)
                                            }
                                            if let vo = g.voiceNoteFile, !vo.isEmpty {
                                                Text("VO")
                                                    .font(.system(size: 9, weight: .bold, design: .monospaced))
                                                    .foregroundStyle(.orange)
                                            }
                                            if let place = g.location?.placeLabel, !place.isEmpty {
                                                Text(place)
                                                    .font(.caption2)
                                                    .foregroundStyle(.secondary)
                                            }
                                        }
                                        Text([g.relativePath ?? g.fileName, g.proxyPath].compactMap { $0 }.joined(separator: " ← "))
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                            .lineLimit(1)
                                    }
                                    Spacer()
                                    if let tz = g.capturedTzOffset, !tz.isEmpty {
                                        Text(tz)
                                            .font(.system(size: 10, design: .monospaced))
                                            .foregroundStyle(.secondary)
                                    }
                                }
                                .padding(.vertical, 2)
                            }
                        }
                    }
                }
                .listStyle(.inset)

                if !s.referenceStills.isEmpty {
                    HStack(spacing: 8) {
                        Text("Reference stills:")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                        ForEach(s.referenceStills, id: \.self) { file in
                            Button(file) {
                                onLoadReferenceStill(result.mediaDir.appendingPathComponent(file))
                            }
                            .controlSize(.mini)
                        }
                        Spacer()
                    }
                }
            } else {
                Spacer()
                VStack(spacing: 8) {
                    Image(systemName: "square.and.arrow.down")
                        .font(.system(size: 28))
                        .foregroundStyle(.secondary)
                    Text("Drop or open a Kioo session folder (`kioo_session_v1.json` or `KIOO_takes_*.json`).")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                    Text("Nuru builds a single-undo rough cut with LUT opacity, desqueeze, and B-Cam overlays.")
                        .font(.caption2)
                        .foregroundStyle(.secondary)
                }
                .frame(maxWidth: .infinity)
                Spacer()
            }
        }
    }

    private var lanPlaceholderTab: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Toggle("Enable LAN Receiver (_nuru._tcp)", isOn: Binding(
                    get: { lanRunning },
                    set: { onToggleLanServer($0) }
                ))
                .toggleStyle(.switch)
                Spacer()
                if lanRunning {
                    Text(lanBonjourActive ? "Bonjour ON · :\(String(lanPort))" : "Listening :\(String(lanPort))")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.green)
                } else {
                    Text("OFF")
                        .font(.system(.caption, design: .monospaced))
                        .foregroundStyle(.secondary)
                }
            }

            if let lanError, !lanError.isEmpty {
                Text(lanError)
                    .font(.caption)
                    .foregroundStyle(.red)
            }

            HStack(spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PAIRING TOKEN")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                    HStack(spacing: 8) {
                        Text(lanToken)
                            .font(.system(size: 24, weight: .bold, design: .monospaced))
                            .tracking(3)
                            .padding(.horizontal, 10)
                            .padding(.vertical, 4)
                            .background(Color.black.opacity(0.28))
                            .clipShape(RoundedRectangle(cornerRadius: 6))
                        Button("Copy", action: onCopyToken).controlSize(.small)
                        Button("New Token", action: onRegenerateToken).controlSize(.small)
                    }
                }
                Divider().frame(height: 44)
                VStack(alignment: .leading, spacing: 4) {
                    Text("LOCAL ENDPOINT(S)")
                        .font(.system(size: 9, weight: .bold))
                        .foregroundStyle(.secondary)
                    if lanAddresses.isEmpty {
                        Text("127.0.0.1:\(String(lanPort > 0 ? lanPort : KiooLanServer.defaultPort))")
                            .font(.system(.caption, design: .monospaced))
                    } else {
                        ForEach(lanAddresses, id: \.self) { ip in
                            Text("\(ip):\(String(lanPort > 0 ? lanPort : KiooLanServer.defaultPort))")
                                .font(.system(.caption, design: .monospaced))
                                .textSelection(.enabled)
                        }
                    }
                }
                Spacer()
            }
            .padding(10)
            .background(Color.black.opacity(0.18))
            .clipShape(RoundedRectangle(cornerRadius: 8))

            Text("Accepts LAN/loopback only with X-Nuru-Token: POST /kioo/session · GET /kioo/luts · GET /kioo/reference.")
                .font(.caption2)
                .foregroundStyle(.secondary)

            Divider()

            Text("Received Sessions (\(receivedSessions.count))")
                .font(.caption.bold())
            if receivedSessions.isEmpty {
                Text("No sessions pushed yet. Pair Kioo on S22+ via Tools → Nuru Handoff.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Spacer()
            } else {
                List(receivedSessions, id: \.sessionURL) { item in
                    let takes = item.session.takes
                    let circle = takes.filter { $0.rating == "circle" }.count
                    let keep = takes.filter { $0.rating == "keep" }.count
                    let ng = takes.filter { $0.rating == "ng" }.count
                    let cues = takes.reduce(0) { sum, t in
                        sum + t.slateMarkersMs.count + t.takeMarkers.count + t.settingMarkers.count
                            + ((t.voiceoverCue?.isEmpty == false) ? 1 : 0)
                    }
                    let recipes = item.session.galleryItems.filter { $0.mediaEditMeta != nil }.count
                    HStack {
                        VStack(alignment: .leading, spacing: 2) {
                            Text(item.session.sessionName).font(.caption.bold())
                            Text("\(takes.count) take(s) · C\(circle) K\(keep) NG\(ng) · \(cues) cue(s)"
                                 + (recipes > 0 ? " · \(recipes) recipe(s)" : ""))
                                .font(.system(size: 10, design: .monospaced))
                                .foregroundStyle(.secondary)
                            Text(item.sessionURL.lastPathComponent)
                                .font(.system(size: 9, design: .monospaced))
                                .foregroundStyle(.secondary)
                        }
                        Spacer()
                        Button("Load in Ingest") {
                            onSelectReceivedSession(item)
                            tab = .ingest
                        }
                        .controlSize(.small)
                    }
                }
                .listStyle(.inset)
            }
        }
    }

    private func filteredTakes(_ takes: [KiooTakeInfo]) -> [KiooTakeInfo] {
        switch ratingFilter {
        case .all: return takes
        case .circle: return takes.filter { $0.rating == "circle" }
        case .keep: return takes.filter { $0.rating == "keep" }
        case .ng: return takes.filter { $0.rating == "ng" }
        }
    }

    private func filteredGallery(_ items: [KiooGalleryItemInfo]) -> [KiooGalleryItemInfo] {
        switch ratingFilter {
        case .all: return items
        case .circle: return items.filter { $0.rating == "circle" }
        case .keep: return items.filter { $0.rating == "keep" }
        case .ng: return items.filter { $0.rating == "ng" }
        }
    }

    private func summaryBadge(_ label: String, _ value: String, tint: Color? = nil) -> some View {
        VStack(alignment: .leading, spacing: 1) {
            Text(label.uppercased())
                .font(.system(size: 8.5, weight: .bold))
                .foregroundStyle(.secondary)
            Text(value)
                .font(.system(size: 11, weight: .semibold, design: .monospaced))
                .foregroundStyle(tint ?? .primary)
                .lineLimit(1)
        }
    }

    private func ratingPill(_ rating: String) -> some View {
        let (label, color): (String, Color) = switch rating {
        case "circle": ("CIRCLE", .green)
        case "keep": ("KEEP", .orange)
        case "ng": ("NG", .red)
        default: ("—", .secondary)
        }
        return Text(label)
            .font(.system(size: 9, weight: .bold, design: .monospaced))
            .foregroundStyle(color)
            .padding(.horizontal, 5)
            .padding(.vertical, 2)
            .background(color.opacity(0.15))
            .clipShape(RoundedRectangle(cornerRadius: 4))
            .frame(width: 52)
    }
}
