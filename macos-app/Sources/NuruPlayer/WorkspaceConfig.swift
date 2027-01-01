// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slices 8.2–8.3: Clipchamp-inspired modular shell layout, use-case workspaces,
// 3 experience modes (matching Kioo), and quick Export dropdown presets.

import Foundation

public enum LeftRailTab: String, CaseIterable, Codable, Identifiable, Sendable {
    case mediaPool = "media_pool"
    case audio = "audio"
    case templates = "templates"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .mediaPool: return "Media Pool"
        case .audio: return "Audio"
        case .templates: return "Templates"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var systemImage: String {
        switch self {
        case .mediaPool: return "photo.on.rectangle.angled"
        case .audio: return "waveform"
        case .templates: return "textformat"
        }
    }
}

public enum RightRailTab: String, CaseIterable, Codable, Identifiable, Sendable {
    case luts = "luts"
    case desqueeze = "desqueeze"
    case color = "color"
    case effects = "effects"
    case crop = "crop"
    case export = "export"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .luts: return "LUTs"
        case .desqueeze: return "Desqueeze"
        case .color: return "Color"
        case .effects: return "Effects"
        case .crop: return "Crop"
        case .export: return "Export"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var systemImage: String {
        switch self {
        case .luts: return "camera.filters"
        case .desqueeze: return "arrow.left.and.right.square"
        case .color: return "slider.horizontal.3"
        case .effects: return "sparkles"
        case .crop: return "crop"
        case .export: return "square.and.arrow.up"
        }
    }
}

public enum NuruExperienceMode: String, CaseIterable, Codable, Identifiable, Sendable {
    case essential = "essential"
    case creator = "creator"
    case cinemaPro = "cinema_pro"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .essential: return "Essential"
        case .creator: return "Creator"
        case .cinemaPro: return "Cinema Pro"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var defaultPreviewQuality: PreviewQuality {
        switch self {
        case .essential: return .quarter
        case .creator: return .half
        case .cinemaPro: return .full
        }
    }

    public var performanceNote: String {
        switch self {
        case .essential: return "Lightest preview · 2 picture + 2 audio clips · no desqueeze"
        case .creator: return "Balanced preview · more tracks and effects can slow playback"
        case .cinemaPro: return "All tools · full preview uses more power"
        }
    }

    public var visibleLeftTabs: [LeftRailTab] {
        switch self {
        case .essential: return [.mediaPool, .audio]
        case .creator, .cinemaPro: return [.mediaPool, .audio, .templates]
        }
    }

    public var visibleRightTabs: [RightRailTab] {
        switch self {
        case .essential: return [.color, .luts, .crop, .export]
        case .creator: return [.luts, .color, .effects, .crop, .export]
        case .cinemaPro: return [.luts, .desqueeze, .color, .effects, .crop, .export]
        }
    }

    public var showsAdvancedMonitoring: Bool {
        self == .cinemaPro
    }

    public var showsProTools: Bool {
        self == .cinemaPro
    }

    public var showsFrameStepButtons: Bool {
        self != .essential
    }
}

public enum NuruWorkspacePreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case youtube16x9 = "youtube_16_9"
    case socialVertical = "social_vertical"
    case openGate3x2 = "open_gate_3_2"
    case photoStudio = "photo_studio"

    /// Video-editing aspect workspaces shown in the center header switcher.
    /// Photo Studio is toggled from the top-right Photo/Video control.
    public static let videoPresets: [NuruWorkspacePreset] = [
        .youtube16x9, .socialVertical, .openGate3x2,
    ]

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .youtube16x9: return "YouTube 16:9"
        case .socialVertical: return "Social 9:16·4:5"
        case .openGate3x2: return "Open Gate 3:2"
        case .photoStudio: return "Photo Studio"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var shortLabel: String {
        switch self {
        case .youtube16x9: return "16:9"
        case .socialVertical: return "9:16"
        case .openGate3x2: return "3:2 OG"
        case .photoStudio: return "Photo"
        }
    }

    public var systemImage: String {
        switch self {
        case .youtube16x9: return "rectangle"
        case .socialVertical: return "rectangle.portrait"
        case .openGate3x2: return "aspectratio"
        case .photoStudio: return "camera"
        }
    }

    public var cropAspect: Double? {
        switch self {
        case .youtube16x9: return 16.0 / 9.0
        case .socialVertical: return 9.0 / 16.0
        case .openGate3x2: return nil
        case .photoStudio: return 3.0 / 2.0
        }
    }

    public var canvasSize: (width: UInt32, height: UInt32)? {
        switch self {
        case .youtube16x9: return (1920, 1080)
        case .socialVertical: return (1080, 1920)
        case .openGate3x2, .photoStudio: return nil
        }
    }

    public var defaultLeftTab: LeftRailTab { .mediaPool }

    public var defaultRightTab: RightRailTab {
        switch self {
        case .youtube16x9: return .color
        case .socialVertical: return .crop
        case .openGate3x2: return .desqueeze
        case .photoStudio: return .luts
        }
    }

    public var defaultGuideModeRaw: String {
        switch self {
        case .youtube16x9: return "off"
        case .socialVertical: return "social"
        case .openGate3x2, .photoStudio: return "thirds"
        }
    }
}

public enum QuickExportPreset: String, CaseIterable, Codable, Identifiable, Sendable {
    case p480 = "480p"
    case p720 = "720p"
    case p1080 = "1080p"
    case uhd4k = "4k"
    case gif = "gif"
    case master10Bit = "master_10bit"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .p480: return "480p"
        case .p720: return "720p"
        case .p1080: return "1080p"
        case .uhd4k: return "4K UHD"
        case .gif: return "GIF"
        case .master10Bit: return "10-bit Master"
        }
    }

    @MainActor
    public var localizedLabel: String { NuruL10n.t(label) }

    public var subtitle: String {
        switch self {
        case .p480: return "Draft · H.264 MP4"
        case .p720: return "Web HD · H.264 MP4"
        case .p1080: return "Full HD · H.264 MP4"
        case .uhd4k: return "2160p · H.264 MP4"
        case .gif: return "480 px loop · ffmpeg"
        case .master10Bit: return "HEVC 10-bit MOV · Lumix"
        }
    }

    public var codec: ExportCodec {
        switch self {
        case .p480, .p720, .p1080, .uhd4k: return .h264MP4
        case .gif: return .gif
        case .master10Bit: return .hevc10MOV
        }
    }

    public var sizeId: String? {
        switch self {
        case .p480: return "480p"
        case .p720: return "720p"
        case .p1080: return "1080p"
        case .uhd4k: return "4k"
        case .gif, .master10Bit: return nil
        }
    }
}

public struct ShellLayoutPreferences: Codable, Equatable, Sendable {
    public static let defaultsKey = "nuru.shellLayout.v1"
    public static let sidebar1Range: ClosedRange<Double> = 190...400
    public static let sidebar2Range: ClosedRange<Double> = 220...420

    public var sidebar1Width: Double = 248
    public var sidebar1Collapsed: Bool = false
    public var sidebar1Tab: LeftRailTab = .mediaPool
    public var sidebar2Width: Double = 276
    public var sidebar2Collapsed: Bool = false
    public var sidebar2Tab: RightRailTab = .color
    public var workspace: NuruWorkspacePreset = .youtube16x9
    public var lastVideoWorkspace: NuruWorkspacePreset = .youtube16x9
    public var experienceMode: NuruExperienceMode = .creator
    public var themeID: NuruThemeID = .darkroomFilm
    /// Studio v2 surface preset; `nil` keeps the legacy `themeID` pair.
    public var surfaceID: NuruSurfaceID? = nil
    /// Explicit corner style override; `nil` follows the active experience mode default.
    public var cornerStyle: NuruCornerStyle? = nil

    /// Slice D1: one unified shell — legacy mode values are accepted on load and
    /// map to the full toolset; rounded corners are the unified default.
    public static let unifiedExperienceMode: NuruExperienceMode = .cinemaPro

    public var activeCornerStyle: NuruCornerStyle {
        cornerStyle ?? .rounded
    }

    public var activePalette: NuruPalette {
        let base = surfaceID.map(NuruDesignTokens.surfacePalette(for:)) ?? NuruDesignTokens.palette(for: themeID)
        return base.withCornerStyle(activeCornerStyle)
    }

    public var isLightTheme: Bool { surfaceID?.isLight ?? themeID.isLight }

    public var activeThemeLabel: String { surfaceID?.label ?? themeID.label }

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        sidebar1Width = try c.decodeIfPresent(Double.self, forKey: .sidebar1Width) ?? 248
        sidebar1Collapsed = try c.decodeIfPresent(Bool.self, forKey: .sidebar1Collapsed) ?? false
        sidebar1Tab = try c.decodeIfPresent(LeftRailTab.self, forKey: .sidebar1Tab) ?? .mediaPool
        sidebar2Width = try c.decodeIfPresent(Double.self, forKey: .sidebar2Width) ?? 276
        sidebar2Collapsed = try c.decodeIfPresent(Bool.self, forKey: .sidebar2Collapsed) ?? false
        sidebar2Tab = try c.decodeIfPresent(RightRailTab.self, forKey: .sidebar2Tab) ?? .color
        let decodedWorkspace = try c.decodeIfPresent(NuruWorkspacePreset.self, forKey: .workspace) ?? .youtube16x9
        workspace = decodedWorkspace
        let fallbackVideo: NuruWorkspacePreset = decodedWorkspace == .photoStudio ? .youtube16x9 : decodedWorkspace
        let decodedLastVideo = try c.decodeIfPresent(NuruWorkspacePreset.self, forKey: .lastVideoWorkspace) ?? fallbackVideo
        lastVideoWorkspace = decodedLastVideo == .photoStudio ? .youtube16x9 : decodedLastVideo
        let legacyModeRaw = try c.decodeIfPresent(String.self, forKey: .experienceMode) ?? ""
        _ = NuruExperienceMode(rawValue: legacyModeRaw)
        // Map legacy essential/creator/cinema_pro to the unified shell.
        experienceMode = Self.unifiedExperienceMode
        themeID = try c.decodeIfPresent(NuruThemeID.self, forKey: .themeID) ?? .darkroomFilm
        surfaceID = try c.decodeIfPresent(NuruSurfaceID.self, forKey: .surfaceID)
        cornerStyle = try c.decodeIfPresent(NuruCornerStyle.self, forKey: .cornerStyle)
    }

    public var isPhotoMode: Bool { workspace == .photoStudio }

    public var activeVideoWorkspace: NuruWorkspacePreset {
        if workspace != .photoStudio { return workspace }
        return lastVideoWorkspace == .photoStudio ? .youtube16x9 : lastVideoWorkspace
    }

    public mutating func selectWorkspace(_ preset: NuruWorkspacePreset) {
        if preset != .photoStudio {
            lastVideoWorkspace = preset
        } else if workspace != .photoStudio {
            lastVideoWorkspace = workspace
        }
        workspace = preset
        sidebar1Tab = preset.defaultLeftTab
        sidebar2Tab = preset.defaultRightTab
        sidebar1Collapsed = false
        sidebar2Collapsed = false
    }

    public mutating func setPhotoMode(_ enabled: Bool) {
        selectWorkspace(enabled ? .photoStudio : activeVideoWorkspace)
    }

    public mutating func setTheme(_ id: NuruThemeID) {
        themeID = id
        surfaceID = nil
    }

    public mutating func setSurface(_ id: NuruSurfaceID) {
        surfaceID = id
    }

    public mutating func toggleTheme() {
        if let id = surfaceID {
            surfaceID = id.toggled
        } else {
            themeID = themeID.toggled
        }
    }

    public mutating func clampWidths() {
        sidebar1Width = min(max(sidebar1Width, Self.sidebar1Range.lowerBound), Self.sidebar1Range.upperBound)
        sidebar2Width = min(max(sidebar2Width, Self.sidebar2Range.lowerBound), Self.sidebar2Range.upperBound)
        if lastVideoWorkspace == .photoStudio {
            lastVideoWorkspace = .youtube16x9
        }
    }

    public static func load(from defaults: UserDefaults = .standard) -> ShellLayoutPreferences {
        guard let data = defaults.data(forKey: defaultsKey),
              var decoded = try? JSONDecoder().decode(ShellLayoutPreferences.self, from: data) else {
            var fresh = ShellLayoutPreferences()
            fresh.experienceMode = unifiedExperienceMode
            return fresh
        }
        decoded.experienceMode = unifiedExperienceMode
        decoded.clampWidths()
        return decoded
    }

    public func save(to defaults: UserDefaults = .standard) {
        var copy = self
        copy.clampWidths()
        if let data = try? JSONEncoder().encode(copy) {
            defaults.set(data, forKey: Self.defaultsKey)
        }
    }
}

/// Responsive pane widths for the embedded Photo Studio workspace.
/// Slice D2: smart drawer sizing so 9:16 / 16:9 stages keep maximum preview room.
public struct DrawerLayoutMetrics: Equatable, Sendable {
    public let leftWidth: Double
    public let rightWidth: Double

    public static func effectiveWidths(
        workspace: NuruWorkspacePreset,
        availableWidth: Double,
        sidebar1Width: Double,
        sidebar2Width: Double
    ) -> DrawerLayoutMetrics {
        let w = max(availableWidth, 760)
        let rails = 104.0
        let caps: (left: Double, right: Double)
        let budgetFraction: Double
        switch workspace {
        case .socialVertical:
            caps = (196, 216)
            budgetFraction = 0.30
        case .youtube16x9:
            caps = (232, 260)
            budgetFraction = 0.36
        case .openGate3x2:
            caps = (220, 248)
            budgetFraction = 0.34
        case .photoStudio:
            caps = (220, 260)
            budgetFraction = 0.34
        }
        let budget = max(240, (w - rails) * budgetFraction)
        var left = min(
            max(sidebar1Width, ShellLayoutPreferences.sidebar1Range.lowerBound),
            caps.left
        )
        var right = min(
            max(sidebar2Width, ShellLayoutPreferences.sidebar2Range.lowerBound),
            caps.right
        )
        let total = left + right
        if total > budget, total > 0 {
            let scale = budget / total
            left *= scale
            right *= scale
        }
        return DrawerLayoutMetrics(leftWidth: left.rounded(), rightWidth: right.rounded())
    }
}

public struct PhotoWorkspaceLayout: Equatable, Sendable {
    public let gridWidth: Double
    public let inspectorWidth: Double
    public let compact: Bool

    /// Keep the photo grid and inspector proportional on wide windows and
    /// compact them together on narrow or short windows so the preview keeps room.
    public static func forSize(width: Double, height: Double) -> PhotoWorkspaceLayout {
        let w = max(width, 760)
        let compact = width < 1080 || height < 620
        let grid = compact
            ? min(max(w * 0.18, 170), 220)
            : min(max(w * 0.205, 220), 310)
        let inspector = compact
            ? min(max(w * 0.26, 236), 300)
            : min(max(w * 0.255, 288), 372)
        return PhotoWorkspaceLayout(
            gridWidth: grid.rounded(),
            inspectorWidth: inspector.rounded(),
            compact: compact
        )
    }
}
