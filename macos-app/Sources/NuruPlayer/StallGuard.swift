// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.0: StallGuard — notice when an external SD/SSD stops feeding playback.

import Foundation

public struct StallGuard: Equatable, Sendable {
    public let threshold: TimeInterval
    public private(set) var lastTime: Double?
    public private(set) var lastAdvanceAt: Date?
    public private(set) var isStalled = false
    public private(set) var stallCount = 0
    public private(set) var lastWaitingReason: String?

    public init(threshold: TimeInterval = 1.5) {
        self.threshold = max(0.1, threshold)
    }

    public mutating func reset() {
        lastTime = nil
        lastAdvanceAt = nil
        isStalled = false
        stallCount = 0
        lastWaitingReason = nil
    }

    /// Feed one clock tick. Returns `true` when playback has stopped advancing
    /// for at least `threshold` seconds. `waitingReason` is
    /// `AVPlayerItem.reasonForWaitingToPlay` (`"toMinimizeStalls"`, etc.).
    @discardableResult
    public mutating func update(
        time: Double, isPlaying: Bool, waitingReason: String? = nil, now: Date = Date()
    ) -> Bool {
        lastWaitingReason = waitingReason
        guard isPlaying else {
            lastTime = time
            lastAdvanceAt = now
            isStalled = false
            return false
        }
        if let last = lastTime, abs(time - last) > 0.0005 {
            lastTime = time
            lastAdvanceAt = now
            isStalled = false
        } else {
            if lastTime == nil { lastTime = time }
            if lastAdvanceAt == nil { lastAdvanceAt = now }
            if let since = lastAdvanceAt, now.timeIntervalSince(since) >= threshold {
                if !isStalled { stallCount += 1 }
                isStalled = true
            }
        }
        return isStalled
    }
}
