// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D3: dual-display layout state and screen fallback rules.

import Foundation

public enum DualDisplayLayout: String, CaseIterable, Codable, Sendable {
    case single
    case mediaViewerSplit = "media_viewer"
    case cleanFeed = "clean_feed"

    public var label: String {
        switch self {
        case .single: return "Single Screen"
        case .mediaViewerSplit: return "Media + Viewer Split"
        case .cleanFeed: return "Clean Feed"
        }
    }
}

public enum DualDisplayPolicy {
    /// Screen 0 is primary and screen 1 is secondary; Swap flips the two.
    public static func ordered(displays: [DisplayInfo], swapped: Bool) -> (primary: DisplayInfo?, secondary: DisplayInfo?) {
        guard !displays.isEmpty else { return (nil, nil) }
        guard displays.count > 1 else { return (displays[0], nil) }
        return swapped ? (displays[1], displays[0]) : (displays[0], displays[1])
    }

    public static func fallbackLayout(_ layout: DualDisplayLayout, targetConnected: Bool) -> DualDisplayLayout {
        layout == .single || targetConnected ? layout : .single
    }
}

public struct DualDisplayState: Equatable, Sendable {
    public var layout: DualDisplayLayout
    public var swapped: Bool
    public var targetDisplayID: UInt32?

    public init(layout: DualDisplayLayout = .single, swapped: Bool = false, targetDisplayID: UInt32? = nil) {
        self.layout = layout
        self.swapped = swapped
        self.targetDisplayID = targetDisplayID
    }

    /// Reconcile layout with the current screens. If the target screen is gone,
    /// fall back to Single Screen and drop the swap. Returns the effective layout.
    @discardableResult
    public mutating func sync(displays: [DisplayInfo]) -> DualDisplayLayout {
        guard layout != .single else {
            targetDisplayID = nil
            return layout
        }
        let pair = DualDisplayPolicy.ordered(displays: displays, swapped: swapped)
        guard let secondary = pair.secondary else {
            layout = .single
            swapped = false
            targetDisplayID = nil
            return layout
        }
        targetDisplayID = secondary.id
        return layout
    }
}
