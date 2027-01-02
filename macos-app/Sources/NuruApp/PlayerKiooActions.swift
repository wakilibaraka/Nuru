// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Kioo session import, proxy relink, reference wipe, and LAN handoff actions split from PlayerScreen.

import AppKit
import Foundation
import ImageIO
import NuruCore
import NuruPlayer
import UniformTypeIdentifiers

extension PlayerScreen {
    func chooseKiooSession() {
        let panel = NSOpenPanel()
        panel.canChooseFiles = true
        panel.canChooseDirectories = true
        panel.allowsMultipleSelection = false
        panel.allowedContentTypes = [.json]
        panel.message = "Choose a Kioo session folder or JSON (kioo_session_v1, KIOO_takes_*, shot_list, scene_plan_v1, sequence stack, moodboard)"
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        openKiooSession(url: url)
    }

    func openKiooSession(url: URL) {
        do {
            let loaded = try KiooSessionLoader.load(from: url)
            kiooSession = loaded
            if !loaded.session.galleryItems.isEmpty {
                ingestKiooGallery(result: loaded)
            } else {
                kiooStatusMessage = "Loaded \(loaded.session.sessionName): \(kiooLoadSummary(loaded.session))."
                statusMessage = kiooStatusMessage
            }
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func ingestKiooGallery(result: KiooSessionLoadResult) {
        let poolReport = mediaOrganizer.ingestKiooSession(
            result,
            photoStore: photoStudio.store,
            lutEntries: lutEntries
        )
        let photoReport = photoStudio.ingestKiooGallery(result: result)
        let total = max(poolReport.totalItems, photoReport.totalItems)
        let msg = "Loaded \(result.session.sessionName): \(total) item(s) · \(poolReport.summary)"
        kiooStatusMessage = msg
        statusMessage = msg
        DiagnosticsLog.log("Kioo gallery ingest: \(poolReport.summary)")
    }

    func buildKiooRoughCut(result: KiooSessionLoadResult, includeKeep: Bool, includeBCam: Bool) {
        runKiooAssembly(result: result, includeKeep: includeKeep, includeBCam: includeBCam, directorMode: result.session.scenePlan != nil)
    }

    func buildKiooDirectorCut(result: KiooSessionLoadResult, includeKeep: Bool, includeBCam: Bool) {
        runKiooAssembly(result: result, includeKeep: includeKeep, includeBCam: includeBCam, directorMode: true)
    }

    private func runKiooAssembly(
        result: KiooSessionLoadResult,
        includeKeep: Bool,
        includeBCam: Bool,
        directorMode: Bool
    ) {
        let active = ensureProject()
        do {
            let report = directorMode
                ? try active.importKiooDirectorCut(
                    sessionPath: result.sessionURL.path,
                    mediaDir: result.mediaDir.path,
                    includeKeep: includeKeep,
                    includeBcam: includeBCam
                )
                : try active.importKiooRoughCut(
                    sessionPath: result.sessionURL.path,
                    mediaDir: result.mediaDir.path,
                    includeKeep: includeKeep,
                    includeBcam: includeBCam
                )
            appliedLookClipID = nil
            reloadTimeline(seekTo: 0)
            applyScheduledClipLookIfNeeded()
            refreshMissingMedia()
            autoRunKiooVoiceCleanupIfNeeded()
            let presetTag = result.session.voiceStudioPreset
                ?? result.session.takes.compactMap(\.voiceStudioPreset).first
            let voiceNote = presetTag.flatMap { VoiceStudioPreset(kiooKey: $0)?.label }.map { " · Voice Studio: \($0)" } ?? ""
            let voNote = report.voMarkersAdded > 0 ? " · \(report.voMarkersAdded) VO marker(s)" : ""
            let kindLabel = directorMode ? "Director cut" : "Rough cut"
            let msg = "\(kindLabel): \(report.videoClipsAdded) video, \(report.overlayClipsAdded) B-Cam, "
                + "\(report.skippedNg) NG skipped (\(report.canvasWidth)×\(report.canvasHeight))\(voNote)\(voiceNote)."
            kiooStatusMessage = msg
            statusMessage = msg
            DiagnosticsLog.log("Kioo \(kindLabel): \(msg)")
            scheduleAutosave()
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    // MARK: - Slice 13.1 VO Markers, 1-Click Enhance & Universal NLE Export

    var voMarkers: [VoiceoverMarker] {
        VoiceRecorder.voMarkers(from: projectBookmarks)
    }

    var activeVOMarker: VoiceoverMarker? {
        voMarkers.first { abs($0.timeSeconds - engine.currentTime) <= 0.15 }
    }

    var enhanceTargetNarrationClip: ClipInfo? {
        guard let clips = timeline?.clips else { return nil }
        if let selID = selectedClipID,
           let selected = clips.first(where: { $0.id == selID && $0.track == .narration && $0.hasAudio }) {
            return selected
        }
        if let lastID = lastRecordedNarrationClipID,
           let last = clips.first(where: { $0.id == lastID && $0.hasAudio }) {
            return last
        }
        return clips.last(where: { $0.track == .narration && $0.hasAudio })
    }

    func jumpToNextVOMarker() {
        guard let target = VoiceRecorder.nextVOMarker(in: voMarkers, after: engine.currentTime) else {
            statusMessage = "No [VO_LATER] markers on timeline"
            return
        }
        engine.seek(to: target.timeSeconds)
        statusMessage = target.label
    }

    func jumpToPreviousVOMarker() {
        guard let target = VoiceRecorder.previousVOMarker(in: voMarkers, before: engine.currentTime) else {
            statusMessage = "No [VO_LATER] markers on timeline"
            return
        }
        engine.seek(to: target.timeSeconds)
        statusMessage = target.label
    }

    func enhanceLastVoiceoverClip() {
        guard let clip = enhanceTargetNarrationClip else {
            statusMessage = "Record or select a Narration clip first"
            return
        }
        applyVoiceStudioPreset(.cleanVoiceover, to: clip)
    }

    func exportDirectorFcpxml() {
        guard let timeline else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "fcpxml") ?? .xml]
        let defaultName = (kiooSession?.session.sessionName ?? timeline.name)
            .replacingOccurrences(of: "/", with: "-")
        panel.nameFieldStringValue = "\(defaultName.isEmpty ? "Nuru_Director" : defaultName).fcpxml"
        panel.message = "Export Final Cut Pro / DaVinci Resolve FCPXML 1.10 with scene and [VO_LATER] markers"
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        do {
            try DirectorExport.exportFcpxml(
                timeline: timeline,
                bookmarks: projectBookmarks,
                session: kiooSession?.session,
                projectName: kiooSession?.session.sessionName ?? timeline.name,
                to: url
            )
            let msg = "Exported FCPXML → \(url.lastPathComponent)"
            kiooStatusMessage = msg
            statusMessage = msg
            DiagnosticsLog.log(msg)
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func exportDirectorCapCut() {
        guard let timeline else { return }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.canCreateDirectories = true
        panel.allowsMultipleSelection = false
        panel.prompt = "Export CapCut Folder"
        panel.message = "Choose destination folder for CapCut ordered scene clips + .srt cue sheet"
        guard panel.runModal() == .OK, let root = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        let rawName = (kiooSession?.session.sessionName ?? timeline.name)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        let folderName = "CapCut_" + (rawName.isEmpty ? "Director" : rawName.replacingOccurrences(of: "/", with: "-"))
        let destFolder = root.appendingPathComponent(folderName, isDirectory: true)
        do {
            let report = try DirectorExport.exportCapCutFolder(
                timeline: timeline,
                bookmarks: projectBookmarks,
                session: kiooSession?.session,
                projectName: rawName.isEmpty ? timeline.name : rawName,
                to: destFolder
            )
            kiooStatusMessage = report.summary
            statusMessage = report.summary
            DiagnosticsLog.log(report.summary)
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func relinkKiooProxies() {
        let hasGalleryItems = !mediaOrganizer.items.isEmpty
            || !photoStudio.items.isEmpty
            || !(kiooSession?.session.galleryItems.isEmpty ?? true)
        guard project != nil || hasGalleryItems else { return }
        if project != nil { saveRecoveryNow() }
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Relink Originals"
        panel.message = "Choose the folder containing full-resolution S5II originals (.MOV / .MP4 / .JPG / .RW2)"
        guard panel.runModal() == .OK, let folder = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        var parts: [String] = []
        let source = SessionStore.recoveryProjectURL
        let temp = SessionStore.supportDirectory.appendingPathComponent("kioo-relink-\(UUID().uuidString).pfilm")
        do {
            if project != nil {
                let report = try KiooProxyRelinker.relink(
                    pfilmAt: source,
                    originalsFolder: folder,
                    session: kiooSession?.session,
                    outputAt: temp
                )
                let loaded = try NuruCore.loadPfilm(path: temp.path)
                project?.autosaveEnd()
                project = loaded
                try? loaded.savePfilm(path: source.path)
                startCoreAutosave(loaded)
                if let url = projectURL { try? loaded.savePfilm(path: url.path) }
                missingMedia = MediaRelink.missingPaths(pfilmAt: source)
                reloadTimeline(seekTo: engine.currentTime)
                parts.append("Timeline: \(report.summary)")
                scheduleAutosave()
                try? FileManager.default.removeItem(at: temp)
            }
            if !mediaOrganizer.items.isEmpty {
                let poolReport = mediaOrganizer.relinkProxies(
                    originalsFolder: folder,
                    session: kiooSession?.session,
                    photoStore: photoStudio.store
                )
                parts.append("Media Pool: \(poolReport.summary)")
            }
            if !photoStudio.items.isEmpty {
                let photoReport = photoStudio.relinkProxies(
                    originalsFolder: folder,
                    session: kiooSession?.session
                )
                parts.append("Photo Studio: \(photoReport.summary)")
            }
            let summary = parts.isEmpty ? "No proxy items to relink" : parts.joined(separator: " | ")
            kiooStatusMessage = summary
            statusMessage = "Kioo relink: \(summary)"
            DiagnosticsLog.log("Kioo proxy relink: \(summary)")
        } catch {
            try? FileManager.default.removeItem(at: temp)
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func kiooLoadSummary(_ session: KiooSessionInfo) -> String {
        var parts = ["\(session.takes.count) take(s)"]
        if let plan = session.scenePlan, !plan.scenes.isEmpty {
            parts.append("\(plan.scenes.count) scene(s)")
        }
        let beats = session.sequenceBlocks.reduce(0) { $0 + $1.beats.count }
        if !session.sequenceBlocks.isEmpty {
            parts.append("\(session.sequenceBlocks.count) sequence block(s), \(beats) beat(s)")
        }
        if !session.moodboards.isEmpty {
            parts.append("\(session.moodboards.count) moodboard(s)")
        }
        if !session.galleryItems.isEmpty {
            parts.append("\(session.galleryItems.count) gallery item(s)")
        }
        return parts.joined(separator: ", ")
    }

    // MARK: - Slice 7.3 Reference Wipe & LAN Handoff

    func chooseReferenceStill() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [.png, .jpeg, .image]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        panel.message = "Choose a Kioo reference still for GPU Split/Diff wipe"
        guard panel.runModal() == .OK, let url = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        loadReferenceStill(url)
    }

    func loadReferenceStill(_ url: URL) {
        guard let renderer = engine.renderer else {
            kiooStatusMessage = "Metal renderer not ready."
            return
        }
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let cg = CGImageSourceCreateImageAtIndex(source, 0, nil) else {
            let msg = "Could not decode reference image: \(url.lastPathComponent)"
            kiooStatusMessage = msg
            engine.setError(msg)
            return
        }
        do {
            let tex = try renderer.makeTexture(cgImage: cg)
            var wipe = engine.renderParameters.referenceWipe
            wipe.texture = tex
            wipe.label = url.lastPathComponent
            if wipe.mode == .off { wipe.mode = .splitLR }
            wipe.revision &+= 1
            engine.renderParameters.referenceWipe = wipe
            kiooStatusMessage = "Reference wipe active: \(url.lastPathComponent)"
            statusMessage = kiooStatusMessage
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func setReferenceWipeMode(_ mode: ReferenceWipeMode) {
        guard shellLayout.experienceMode.showsAdvancedMonitoring else { return }
        if mode != .off && engine.renderParameters.referenceWipe.texture == nil {
            chooseReferenceStill()
            return
        }
        var wipe = engine.renderParameters.referenceWipe
        wipe.mode = mode
        wipe.revision &+= 1
        engine.renderParameters.referenceWipe = wipe
    }

    func clearReferenceWipe() {
        var wipe = ReferenceWipeParameters()
        wipe.revision = engine.renderParameters.referenceWipe.revision &+ 1
        engine.renderParameters.referenceWipe = wipe
        statusMessage = "Reference wipe cleared"
    }

    func toggleKiooLanServer(_ enabled: Bool) {
        if !enabled {
            kiooLanServer.stop()
            syncKiooLanState()
            kiooStatusMessage = "LAN receiver stopped."
            return
        }
        kiooLanServer.lutProvider = { LutLibrary.scan() }
        // Async hop avoids deadlocking the server's serial queue with MainActor start().
        kiooLanServer.referencePNGProvider = { done in
            Task { @MainActor in
                guard let renderer = engine.renderer, let buffer = analysisFrame() else {
                    done(nil)
                    return
                }
                let data = try? renderer.renderCurrentPNG(
                    pixelBuffer: buffer,
                    parameters: engine.renderParameters
                )
                done(data)
            }
        }
        kiooLanServer.onSessionReceived = { loaded in
            MainActor.assumeIsolated {
                receivedKiooSessions.removeAll { $0.sessionURL == loaded.sessionURL }
                receivedKiooSessions.insert(loaded, at: 0)
                kiooSession = loaded
                if !loaded.session.galleryItems.isEmpty {
                    ingestKiooGallery(result: loaded)
                } else {
                    kiooStatusMessage = "Received \(loaded.session.sessionName) via LAN: \(kiooLoadSummary(loaded.session))."
                    statusMessage = kiooStatusMessage
                }
                DiagnosticsLog.log("Kioo LAN session received: \(loaded.session.sessionName)")
            }
        }
        kiooLanServer.onStateChanged = {
            MainActor.assumeIsolated { syncKiooLanState() }
        }
        do {
            try kiooLanServer.start(port: KiooLanServer.defaultPort)
            syncKiooLanState()
            kiooStatusMessage = "LAN receiver active on port \(kiooLanServer.port)."
            DiagnosticsLog.log("Kioo LAN server started on :\(kiooLanServer.port)")
        } catch {
            kiooLanError = error.localizedDescription
            kiooLanRunning = false
            kiooStatusMessage = "LAN server failed: \(error.localizedDescription)"
        }
    }

    func syncKiooLanState() {
        kiooLanRunning = kiooLanServer.isRunning
        kiooLanPort = kiooLanServer.port
        kiooLanToken = kiooLanServer.token
        kiooLanBonjour = kiooLanServer.bonjourActive
        kiooLanError = kiooLanServer.lastError
        kiooLanAddresses = KiooLanServer.localIPv4Addresses()
    }
}
