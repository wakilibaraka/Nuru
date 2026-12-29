// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Session lifecycle, autosave, recovery, and project file actions split from PlayerScreen.

import AppKit
import Foundation
import NuruCore
import NuruPlayer
import UniformTypeIdentifiers

extension PlayerScreen {
    func saveRecoveryNow(forceSnapshot: Bool = false) {
        guard let project else { return }
        SessionStore.ensureDirectory(SessionStore.recoveryDirectory)
        do {
            try project.autosaveWrite()
        } catch {
            // Autosave may not have started yet (e.g. project replaced); start then write.
            startCoreAutosave(project)
            try? project.autosaveWrite()
        }
        do {
            try project.savePfilm(path: SessionStore.recoveryProjectURL.path)
        } catch {
            if forceSnapshot { statusMessage = "Could not save snapshot" }
            return
        }
        SessionStore.saveViewer(recoverySnapshot())
        if forceSnapshot || Date().timeIntervalSince(lastSnapshotAt) >= 60 {
            if SessionStore.saveSnapshot() != nil {
                lastSnapshotAt = Date()
                if forceSnapshot { statusMessage = "Snapshot saved" }
            } else if forceSnapshot {
                statusMessage = "Could not save snapshot"
            }
        }
    }

    func scheduleAutosave() {
        hasUnsavedChanges = true
        autosaveTask?.cancel()
        autosaveTask = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 700_000_000)
            guard !Task.isCancelled else { return }
            saveRecoveryNow()
        }
    }

    func restoreSession() {
        let fm = FileManager.default
        if fm.fileExists(atPath: SessionStore.recoveryDirectory.path) {
            _ = try? NuruCore.recoverAutosave(
                dir: SessionStore.recoveryDirectory.path,
                saveTo: SessionStore.recoveryProjectURL.path
            )
        }
        if fm.fileExists(atPath: SessionStore.recoveryProjectURL.path),
           let loaded = try? NuruCore.loadPfilm(path: SessionStore.recoveryProjectURL.path) {
            project = loaded
            startCoreAutosave(loaded)
            if let savedPath = UserDefaults.standard.string(forKey: "nuru.lastProjectPath"),
               fm.fileExists(atPath: savedPath) {
                projectURL = URL(fileURLWithPath: savedPath)
            }
            if let snapshot = SessionStore.loadViewer() {
                engine.renderParameters.grade = snapshot.gradeSettings()
                desqueezeFactor = snapshot.desqueezeFactor
                cropAspect = snapshot.cropAspect
                engine.renderParameters.crop = CropParameters(aspect: snapshot.cropAspect)
                engine.renderParameters.stabilization.strength = snapshot.stabilization ?? .off
                if let quality = snapshot.previewQuality.flatMap(PreviewQuality.init(rawValue:)) {
                    previewQuality = quality
                    engine.previewQuality = quality
                }
                engine.isMuted = snapshot.isMuted
                markers = snapshot.markers ?? []
                if let lutPath = snapshot.lutPath, fm.fileExists(atPath: lutPath) {
                    loadLUTFile(URL(fileURLWithPath: lutPath), schedule: false)
                }
                reloadTimeline(seekTo: snapshot.playhead)
                applyDesqueeze(factor: desqueezeFactor)
                statusMessage = "Restored last session"
            } else {
                reloadTimeline()
                statusMessage = "Restored last session"
            }
            refreshMissingMedia()
            if !missingMedia.isEmpty {
                showRelink = true
                DiagnosticsLog.log("Recovery restored with \(missingMedia.count) missing media file(s)")
            } else {
                DiagnosticsLog.log("Recovery restored")
            }
            return
        }
        if project == nil {
            let created = NuruCore.createProject(name: "Untitled film")
            project = created
            startCoreAutosave(created)
        }
    }

    func newProject() {
        autosaveTask?.cancel()
        autosaveTask = nil
        engine.pause()
        project?.autosaveEnd()
        // Clear active recovery copy BEFORE starting autosave for the new project,
        // while preserving timestamped snapshots in snapshots/.
        SessionStore.clearRecovery(preserveSnapshots: true)
        let created = NuruCore.createProject(name: "Untitled film")
        project = created
        startCoreAutosave(created)
        rangeSelection = nil
        thumbnails = [:]
        thumbnailOrder = []
        projectURL = nil
        timeline = nil
        selectedClipID = nil
        hasCopiedClip = false
        voiceStudioCleanedURLs = [:]
        voiceCleanupBusyClipIDs = []
        vocalSeparationModes = [:]
        voiceStudioSoundIsolationClips = []
        loadedLutPath = nil
        engine.renderParameters.lut = nil
        engine.renderParameters.grade = NuruPlayer.GradeSettings()
        engine.renderParameters.crop = CropParameters(aspect: nil)
        cropAspect = nil
        desqueezeFactor = 1.0
        engine.renderParameters.desqueeze = DesqueezeParameters()
        engine.renderParameters.stabilization.strength = .off
        engine.unload()
        configureModePlayback()
        UserDefaults.standard.removeObject(forKey: "nuru.lastProjectPath")
        appliedLookClipID = nil
        hasUnsavedChanges = false
        statusMessage = "New project"
    }

    func openProject() {
        let panel = NSOpenPanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "pfilm") ?? .json]
        panel.allowsMultipleSelection = false
        panel.canChooseDirectories = false
        guard panel.runModal() == .OK, let url = panel.url else { return }
        loadProjectFile(url)
    }

    /// Files opened from Finder, the Dock, `open -a Nuru`, or a drop.
    func openURLs(_ urls: [URL]) {
        let projects = urls.filter { $0.pathExtension.lowercased() == "pfilm" }
        var media: [URL] = []
        for url in urls where url.pathExtension.lowercased() != "pfilm" {
            var isDir: ObjCBool = false
            let exists = FileManager.default.fileExists(atPath: url.path, isDirectory: &isDir)
            if exists && (KiooSessionLoader.looksLikeSessionFile(url)
                || (isDir.boolValue && KiooSessionLoader.findSessionFile(in: url) != nil)) {
                openKiooSession(url: url)
                showKiooSheet = true
            } else {
                media.append(url)
            }
        }
        for url in projects where FileManager.default.fileExists(atPath: url.path) {
            loadProjectFile(url)
        }
        if !media.isEmpty { addClips(media) }
    }

    func loadProjectFile(_ url: URL) {
        autosaveTask?.cancel()
        autosaveTask = nil
        engine.pause()
        do {
            project?.autosaveEnd()
            let loaded = try NuruCore.loadPfilm(path: url.path)
            project = loaded
            startCoreAutosave(loaded)
            rangeSelection = nil
            projectURL = url
            UserDefaults.standard.set(url.path, forKey: "nuru.lastProjectPath")
            selectedClipID = nil
            hasCopiedClip = false
            reloadTimeline(seekTo: 0)
            applyDesqueeze(factor: desqueezeFactor)
            statusMessage = "Opened \(url.lastPathComponent)"
            hasUnsavedChanges = false
            appliedLookClipID = nil
            DiagnosticsLog.log("Opened project \(url.lastPathComponent)")
            refreshMissingMedia()
            if !missingMedia.isEmpty {
                showRelink = true
                DiagnosticsLog.log("Opened project has \(missingMedia.count) missing media file(s)")
            }
            scheduleAutosave()
            hasUnsavedChanges = false
        } catch {
            engine.setError(error.localizedDescription)
            DiagnosticsLog.log("Open failed for \(url.lastPathComponent): \(error.localizedDescription)")
        }
    }

    func saveProject() {
        guard let project else { return }
        if let projectURL {
            save(project: project, to: projectURL)
        } else {
            saveProjectAs()
        }
    }

    func saveProjectAs() {
        guard let project else { return }
        let panel = NSSavePanel()
        panel.allowedContentTypes = [UTType(filenameExtension: "pfilm") ?? .json]
        panel.nameFieldStringValue = "\(project.name()).pfilm"
        guard panel.runModal() == .OK, var url = panel.url else { restoreMainWindowFocus(); return }
        restoreMainWindowFocus()
        if url.pathExtension.lowercased() != "pfilm" {
            url = url.appendingPathExtension("pfilm")
        }
        save(project: project, to: url)
    }

    func save(project: ProjectHandle, to url: URL) {
        do {
            try project.savePfilm(path: url.path)
            projectURL = url
            UserDefaults.standard.set(url.path, forKey: "nuru.lastProjectPath")
            hasUnsavedChanges = false
            statusMessage = "Saved \(url.lastPathComponent)"
            DiagnosticsLog.log("Saved project \(url.lastPathComponent)")
            scheduleAutosave()
            hasUnsavedChanges = false
        } catch {
            engine.setError(error.localizedDescription)
        }
    }
}
