// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice D3: machined vs. smooth scrubber preference.

import Combine
import Foundation

public enum SliderStyle: String, CaseIterable, Codable, Sendable {
    case machined
    case smooth

    public var label: String {
        switch self {
        case .machined: return "Machined"
        case .smooth: return "Smooth"
        }
    }

    public var summary: String {
        switch self {
        case .machined: return "Recessed tick ruler with a centre detent."
        case .smooth: return "Classic continuous slider with accent fill."
        }
    }
}

@MainActor
public final class SliderStyleSettings: ObservableObject {
    public static let shared = SliderStyleSettings()
    public static let defaultsKey = "nuru.sliderStyle.v1"

    private let defaults: UserDefaults
    @Published public var style: SliderStyle {
        didSet {
            guard style != oldValue else { return }
            defaults.set(style.rawValue, forKey: Self.defaultsKey)
        }
    }

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        style = SliderStyle(rawValue: defaults.string(forKey: Self.defaultsKey) ?? "") ?? .machined
    }

    public func setStyle(_ style: SliderStyle) {
        self.style = style
    }
}
