// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.0: PlaybackGate + bounded BlockingWork queue.
// Background thumbnails, waveforms, scrubbing pages and AI read from the same
// decoders and disks as playback. While a player is active they wait in a
// bounded queue and run when playback ends, so playback keeps its frames.

import Foundation

public final class PlaybackGate: @unchecked Sendable {
    public static let shared = PlaybackGate()

    public enum WorkKind: String, Sendable {
        case thumbnail, waveform, scrub, analysis, ai
    }

    public let maxConcurrent: Int
    private let lock = NSLock()
    private var playing = false
    private var pending: [(kind: WorkKind, work: @Sendable () -> Void)] = []
    private let queue: OperationQueue
    /// Number of queued or running blocking jobs (diagnostics + tests).
    public private(set) var totalScheduled = 0
    /// Number of jobs that had to wait for playback to end.
    public private(set) var totalDeferred = 0

    public init(maxConcurrent: Int = 2) {
        self.maxConcurrent = max(1, maxConcurrent)
        queue = OperationQueue()
        queue.name = "baraka.nuru.blocking-work"
        queue.qualityOfService = .utility
        queue.maxConcurrentOperationCount = self.maxConcurrent
    }

    public var isPlaying: Bool {
        lock.lock(); defer { lock.unlock() }
        return playing
    }

    public var pendingCount: Int {
        lock.lock(); defer { lock.unlock() }
        return pending.count
    }

    /// Playback started: new blocking jobs are deferred.
    public func beginPlayback() {
        lock.lock()
        playing = true
        lock.unlock()
    }

    /// Playback stopped: release every deferred job onto the bounded queue.
    public func endPlayback() {
        lock.lock()
        playing = false
        let waiting = pending
        pending.removeAll()
        lock.unlock()
        for item in waiting { queue.addOperation(item.work) }
    }

    /// Enqueue background work. Returns `true` when it is on the queue now,
    /// `false` when it waits for playback to stop.
    @discardableResult
    public func enqueue(
        _ kind: WorkKind = .thumbnail, _ work: @escaping @Sendable () -> Void
    ) -> Bool {
        lock.lock()
        totalScheduled += 1
        if playing {
            pending.append((kind, work))
            totalDeferred += 1
            lock.unlock()
            return false
        }
        lock.unlock()
        queue.addOperation(work)
        return true
    }

    /// Test helper: wait until queued operations finish (does not drain `pending`).
    public func waitUntilIdle() {
        queue.waitUntilAllOperationsAreFinished()
    }
}
