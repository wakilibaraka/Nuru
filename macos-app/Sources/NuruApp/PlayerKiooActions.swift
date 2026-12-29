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
        panel.message = "Choose a Kioo session folder or kioo_session_v1.json / KIOO_takes_*.json"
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
            kiooStatusMessage = "Loaded \(loaded.session.sessionName): \(loaded.session.takes.count) take(s)."
            statusMessage = kiooStatusMessage
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func buildKiooRoughCut(result: KiooSessionLoadResult, includeKeep: Bool, includeBCam: Bool) {
        let active = ensureProject()
        do {
            let report = try active.importKiooRoughCut(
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
            let msg = "Rough cut: \(report.videoClipsAdded) video, \(report.overlayClipsAdded) B-Cam, "
                + "\(report.skippedNg) NG skipped (\(report.canvasWidth)×\(report.canvasHeight))\(voiceNote)."
            kiooStatusMessage = msg
            statusMessage = msg
            DiagnosticsLog.log("Kioo rough cut: \(msg)")
            scheduleAutosave()
        } catch {
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
    }

    func relinkKiooProxies() {
        guard project != nil else { return }
        saveRecoveryNow()
        let panel = NSOpenPanel()
        panel.canChooseDirectories = true
        panel.canChooseFiles = false
        panel.allowsMultipleSelection = false
        panel.prompt = "Relink Originals"
        panel.message = "Choose the folder containing full-resolution S5II originals (.MOV / .MP4)"
        guard panel.runModal() == .OK, let folder = panel.url else {
            restoreMainWindowFocus()
            return
        }
        restoreMainWindowFocus()
        let source = SessionStore.recoveryProjectURL
        let temp = SessionStore.supportDirectory.appendingPathComponent("kioo-relink-\(UUID().uuidString).pfilm")
        do {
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
            kiooStatusMessage = report.summary
            statusMessage = "Kioo relink: \(report.summary)"
            DiagnosticsLog.log("Kioo proxy relink: \(report.summary)")
            scheduleAutosave()
            try? FileManager.default.removeItem(at: temp)
        } catch {
            try? FileManager.default.removeItem(at: temp)
            kiooStatusMessage = error.localizedDescription
            engine.setError(error.localizedDescription)
        }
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
                kiooStatusMessage = "Received \(loaded.session.sessionName) (\(loaded.session.takes.count) takes) via LAN."
                statusMessage = kiooStatusMessage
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
