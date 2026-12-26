// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.1–9.4 completion actions: organizer insert, EQ, auto-duck, freeze,
// reverse, speed ramps, and detachable utility windows.

import AppKit
import Foundation
import NuruCore
import NuruPlayer
import SwiftUI

extension PlayerScreen {
    func organizerStatePayload() -> [String: Any] {
        [
            "busy": mediaOrganizer.busy,
            "count": mediaOrganizer.items.count,
            "dimension": mediaOrganizer.dimension.rawValue,
            "groups": mediaOrganizer.groups.count,
            "group_titles": mediaOrganizer.groups.prefix(12).map(\.title),
            "smart_bins": mediaOrganizer.smartBins.count,
            "status": mediaOrganizer.status ?? "",
            "folder": mediaOrganizer.scannedFolder?.path ?? "",
        ]
    }

    func voStatusPayload() -> [String: Any] {
        let stateText: String
        switch voiceRecorder.state {
        case .idle: stateText = "idle"
        case .countdown(let n): stateText = "countdown(\(n))"
        case .recording: stateText = "recording"
        case .finished(let url, let duration): stateText = "finished:\(url.path):\(duration)"
        case .failed(let message): stateText = "failed:\(message)"
        }
        return [
            "state": stateText,
            "recording": voiceRecorder.isRecording,
            "counting_down": voiceRecorder.isCountingDown,
            "peak": voiceRecorder.peak,
            "rms": voiceRecorder.rms,
            "clipped": voiceRecorder.clipped,
            "monitor_muted": voiceRecorder.monitorMuted,
        ]
    }

    func addOrganizerMedia(_ url: URL) {
        guard let kind = MediaPoolOrganizer.kind(for: url) else { return }
        if kind == .audio {
            addAudioFile(url, trackIndex: 0, narration: false, at: engine.currentTime, inpoint: 0)
        } else if kind == .video {
            addClips([url])
            statusMessage = "Added \(url.lastPathComponent) from Media Pool"
        } else {
            statusMessage = "\(kind.title) items are not supported on the timeline yet"
        }
    }

    func refreshLiveAudioMix() {
        engine.updateAudioMixClips(liveAudioMixClips())
    }

    func toggleAutoDuck() {
        autoDuckEnabled.toggle()
        refreshLiveAudioMix()
        statusMessage = autoDuckEnabled ? "Auto-Duck on (music −8 dB under narration)" : "Auto-Duck off"
    }

    func setClipAudioFx(
        _ id: UInt64, low: Double, mid: Double, high: Double, voiceIsolation: Bool
    ) {
        guard let project else { return }
        do {
            _ = try project.setClipAudioFx(
                id: id, low: low, mid: mid, high: high, voiceIsolation: voiceIsolation
            )
            reloadTimeline(seekTo: engine.currentTime)
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func toggleScopesUtility() {
        scopeWindowModel.mode = scopeMode
        UtilityWindowController.shared.toggleScopes(model: scopeWindowModel)
        if UtilityWindowController.shared.isScopesOpen {
            if let buffer = analysisFrame() {
                let analyzed = FrameAnalysis.analyze(pixelBuffer: buffer)
                scopeData = analyzed
                scopeWindowModel.data = analyzed
            }
            refreshOverlayAnalysis(isPlaying: engine.isPlaying)
        }
        statusMessage = UtilityWindowController.shared.isScopesOpen
            ? "Scopes detached to utility window" : "Scopes window closed"
    }

    func toggleMediaPoolUtility() {
        UtilityWindowController.shared.toggleMediaPool(model: mediaOrganizer)
        statusMessage = UtilityWindowController.shared.isMediaPoolOpen
            ? "Media Pool detached to utility window" : "Media Pool window closed"
    }

    private func appSupportFolder(_ name: String) -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        let folder = base.appendingPathComponent("Nuru/\(name)", isDirectory: true)
        try? FileManager.default.createDirectory(at: folder, withIntermediateDirectories: true)
        return folder
    }

    /// Freeze the frame under the playhead and place it on V2 as a 2 s still.
    func freezeFrameAtPlayhead() {
        guard !clipToolBusy else { return }
        let playhead = engine.currentTime
        let clip = clipAtPlayhead ?? selectedVideoClip ?? videoClips.first { $0.start <= playhead && playhead < $0.start + $0.duration }
        guard let clip, clip.kind == "media", let path = clip.path else {
            statusMessage = "Freeze Frame needs a video clip under the playhead"
            return
        }
        let local = max(0, min(playhead - clip.start, clip.duration))
        let sourceTime = clip.inpoint + local * clip.speed
        let still = appSupportFolder("Freezes")
            .appendingPathComponent("freeze-\(clip.id)-\(Int((playhead * 1000).rounded())).png")
        clipToolBusy = true
        Task { @MainActor in
            defer { clipToolBusy = false }
            do {
                let size = try await FreezeFrame.render(
                    url: URL(fileURLWithPath: path), at: sourceTime, to: still
                )
                let created = ensureProject()
                _ = try created.addOverlayImage(
                    path: still.path, overlayIndex: 0, at: playhead, duration: 2.0,
                    srcWidth: UInt32(size.width), srcHeight: UInt32(size.height)
                )
                reloadTimeline(seekTo: playhead)
                statusMessage = "Freeze Frame on V2 at \(String(format: "%.2f", playhead)) s"
                scheduleAutosave()
            } catch {
                engine.setError(error.localizedDescription)
                statusMessage = "Freeze Frame failed: \(error.localizedDescription)"
            }
        }
    }

    /// Three-step speed ramp (`0.5× → 1× → 2×` or reverse) on the selected
    /// video clip. Uses existing split + speed edits, reloaded once.
    func applySpeedRamp(_ speeds: [Double]) {
        guard let project else { return }
        guard let clip = selectedVideoClip ?? clipAtPlayhead else {
            statusMessage = "Select a video clip for a speed ramp"
            return
        }
        guard clip.duration >= 0.6 else {
            statusMessage = "Speed ramp needs a clip of at least 0.6 s"
            return
        }
        let id = clip.id
        let start = clip.start
        let end = start + clip.duration
        let at = engine.currentTime
        engine.pause()
        do {
            let t1 = start + clip.duration / 3
            let t2 = start + clip.duration * 2 / 3
            _ = try project.splitClip(id: id, at: t1)
            let afterFirst = project.timeline()
            guard let right = afterFirst.clips.first(where: {
                $0.track == .video && abs($0.start - t1) < 0.02 && $0.id != id
            }) else {
                throw ClipToolError.message("Could not split the speed ramp")
            }
            _ = try project.splitClip(id: right.id, at: t2)
            let afterSecond = project.timeline()
            let segments = afterSecond.clips.filter {
                $0.track == .video && $0.start >= start - 0.02 && $0.start + $0.duration <= end + 0.05
            }.sorted { $0.start < $1.start }
            guard segments.count == speeds.count else {
                throw ClipToolError.message("Speed ramp split produced \(segments.count) segments")
            }
            for (segment, speed) in zip(segments, speeds) {
                _ = try project.setClipSpeed(id: segment.id, speed: speed)
            }
            reloadTimeline(seekTo: at)
            statusMessage = "Speed ramp " + speeds.map { String(format: "%g×", $0) }.joined(separator: " → ")
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
            reloadTimeline(seekTo: at)
        }
    }

    /// Reverse the selected media clip's own source range in place with ffmpeg.
    func closeGap(on slot: TrackSlot) {
        guard let project else { return }
        do {
            let n = try project.closeGaps(track: slot)
            reloadTimeline(seekTo: engine.currentTime)
            statusMessage = n == 0 ? "No gaps to close" : "Closed \(n) gap\(n == 1 ? "" : "s")"
            scheduleAutosave()
        } catch {
            engine.setError(error.localizedDescription)
        }
    }

    func reverseSelectedClip() {
        guard !clipToolBusy else { return }
        guard let project else { return }
        guard let clip = selectedAudioClip ?? selectedVideoClip ?? clipAtPlayhead,
              clip.kind == "media", let path = clip.path else {
            statusMessage = "Select a media clip to reverse"
            return
        }
        let url = URL(fileURLWithPath: path)
        let isVideo: Bool
        switch clip.track {
        case .video, .overlay: isVideo = true
        case .audio, .narration: isVideo = false
        }
        let ext = isVideo ? "mov" : "m4a"
        let stem = url.deletingPathExtension().lastPathComponent
        let output = appSupportFolder("Reversed")
            .appendingPathComponent("\(stem)-reversed-\(UUID().uuidString.prefix(8)).\(ext)")
        let playhead = engine.currentTime
        clipToolBusy = true
        Task { @MainActor in
            defer { clipToolBusy = false }
            do {
                let range = clip.inpoint...(clip.inpoint + clip.duration * max(clip.speed, 0.1))
                let meta = try await ReverseClip.reverse(
                    url: url, hasVideo: isVideo, hasAudio: clip.hasAudio, range: range, to: output
                )
                _ = try project.replaceClipMedia(
                    id: clip.id, path: output.path, srcDuration: meta.duration,
                    srcWidth: UInt32(max(0, meta.width)), srcHeight: UInt32(max(0, meta.height)), hasAudio: meta.hasAudio
                )
                reloadTimeline(seekTo: playhead)
                statusMessage = "Reversed \(clip.name)"
                scheduleAutosave()
            } catch {
                engine.setError(error.localizedDescription)
                statusMessage = "Reverse failed: \(error.localizedDescription)"
            }
        }
    }
}
