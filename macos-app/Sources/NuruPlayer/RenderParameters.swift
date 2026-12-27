// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.2: grade controls + uploaded 3D LUT handed to the Metal renderer.

import CoreGraphics
import Metal

/// Mirrors `nuru-core`'s `GradeParams` (core-rs/src/grade.rs). `exposure` is in
/// stops (the core field is `brightness`). `bypass` is the A/B switch: when
/// true the renderer shows the raw decoded picture with no LUT or grade.
public struct GradeSettings: Codable, Equatable, Sendable {
    public var lutStrength: Float = 1.0
    public var temperature: Float = 0.0
    public var tint: Float = 0.0
    public var exposure: Float = 0.0
    public var shadows: Float = 0.0
    public var highlights: Float = 0.0
    public var contrast: Float = 0.0
    public var saturation: Float = 0.0
    public var bypass: Bool = false

    public init() {}

    public static let neutral = GradeSettings()

    public var isNeutral: Bool {
        lutStrength == 1.0 && temperature == 0 && tint == 0 && exposure == 0
            && shadows == 0 && highlights == 0 && contrast == 0 && saturation == 0
    }
}

/// A 3D LUT uploaded to Metal as `MTLTextureType.type3D`, RGBA16Float,
/// trilinear filtering. `size^3` entries, red fastest (r + g*size + b*size^2).
public final class Lut3DTexture {
    public let title: String
    public let size: Int
    public let domainMin: [Float]
    public let domainMax: [Float]
    public let texture: MTLTexture

    init(title: String, size: Int, domainMin: [Float], domainMax: [Float], texture: MTLTexture) {
        self.title = title
        self.size = size
        self.domainMin = domainMin
        self.domainMax = domainMax
        self.texture = texture
    }
}

/// Anamorphic desqueeze for the viewer. `factor` is the lens squeeze (1.0 =
/// off, 1.01×–3.00× anamorphic); `keep*` is the normalised source crop from
/// `nuru-core`'s desqueeze geometry; `outputAspect` is `out_w / out_h` from the
/// same geometry. The renderer applies the keep crop in the vertex shader and
/// the stretch in the viewport — zero re-encoding.
public struct DesqueezeParameters: Equatable, Sendable {
    public var factor: Double = 1.0
    public var keepX: Float = 0
    public var keepY: Float = 0
    public var keepW: Float = 1
    public var keepH: Float = 1
    public var outputAspect: Double?

    public init() {}

    public var isActive: Bool {
        factor > 1.0 || keepX != 0 || keepY != 0 || keepW != 1 || keepH != 1 || outputAspect != nil
    }
}

/// Viewer/output crop: a centred crop of the displayed picture to one aspect
/// ratio (nil = off). The renderer combines it with the desqueeze keep rect and
/// uses the crop aspect for the viewer viewport and the export frame size.
public struct CropParameters: Codable, Equatable, Sendable {
    public var aspect: Double?
    /// Optional reframe centre in displayed picture coordinates (0...1).
    public var centerX: Double = 0.5
    public var centerY: Double = 0.5

    public init(aspect: Double? = nil, centerX: Double = 0.5, centerY: Double = 0.5) {
        self.aspect = aspect
        self.centerX = centerX
        self.centerY = centerY
    }

    public var isActive: Bool { aspect != nil }
}

/// GPU effects applied in the Metal fragment shader (Slice 4.2).
public struct FXSettings: Equatable, Sendable {
    /// 100 % desaturated picture.
    public var blackAndWhite: Bool = false
    /// 0...1 film grain.
    public var grain: Float = 0
    /// 0...1 darkened corners.
    public var vignette: Float = 0
    /// 0...1 5-tap blur.
    public var blur: Float = 0
    /// Replaces green-screen pixels with black.
    public var chromaKey: Bool = false

    public init() {}

    public var isNeutral: Bool {
        !blackAndWhite && grain == 0 && vignette == 0 && blur == 0 && !chromaKey
    }
}

/// One texture drawn over the graded picture. `rect` is normalised in picture
/// coordinates (origin top-left, 1 × 1 = full picture).
public struct OverlayLayer {
    public var texture: MTLTexture
    public var rect: CGRect
    public var opacity: Float

    public init(texture: MTLTexture, rect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1), opacity: Float = 1) {
        self.texture = texture
        self.rect = rect
        self.opacity = opacity
    }
}

/// GPU reference wipe mode against a still loaded from Kioo or disk (Slice 7.3).
public enum ReferenceWipeMode: String, CaseIterable, Sendable, Equatable {
    case off
    case splitLR
    case splitTB
    case diff

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .splitLR: return "Split L/R"
        case .splitTB: return "Split T/B"
        case .diff: return "Diff ×2"
        }
    }

    var shaderValue: Float {
        switch self {
        case .off: return 0
        case .splitLR: return 1
        case .splitTB: return 2
        case .diff: return 3
        }
    }
}

/// Keeps effects that Essential hides, so a mode switch does not erase them.
public struct ModeEffectsKeeper: Equatable, Sendable {
    public private(set) var savedFX: FXSettings?
    public private(set) var savedWipeMode: ReferenceWipeMode?
    public private(set) var savedStabilization: StabilizationSettings?

    public init() {}

    /// Effects to use in `mode`. Entering Essential hides FX, wipe and
    /// stabilization and keeps them for the return to Creator or Cinema Pro;
    /// wipe modes return only in Cinema Pro.
    public mutating func resolve(
        mode: NuruExperienceMode,
        currentFX: FXSettings,
        currentWipeMode: ReferenceWipeMode,
        currentStabilization: StabilizationSettings = StabilizationSettings()
    ) -> (fx: FXSettings, wipeMode: ReferenceWipeMode, stabilization: StabilizationSettings) {
        if mode == .essential {
            if !currentFX.isNeutral { savedFX = currentFX }
            if currentWipeMode != .off { savedWipeMode = currentWipeMode }
            if currentStabilization.isEnabled { savedStabilization = currentStabilization }
            return (FXSettings(), .off, StabilizationSettings())
        }
        let fx: FXSettings
        if let saved = savedFX {
            fx = saved
            savedFX = nil
        } else {
            fx = currentFX
        }
        let wipeMode: ReferenceWipeMode
        if mode.showsAdvancedMonitoring {
            wipeMode = savedWipeMode ?? currentWipeMode
            savedWipeMode = nil
        } else {
            if currentWipeMode != .off { savedWipeMode = currentWipeMode }
            wipeMode = .off
        }
        let stabilization: StabilizationSettings
        if let saved = savedStabilization {
            stabilization = saved
            savedStabilization = nil
        } else {
            stabilization = currentStabilization
        }
        return (fx, wipeMode, stabilization)
    }

    public var hasSavedEffects: Bool {
        (savedFX.map { !$0.isNeutral } ?? false) || (savedStabilization?.isEnabled ?? false)
    }
}

/// GPU reference wipe inputs. Export paths keep `mode == .off`.
public struct ReferenceWipeParameters: @unchecked Sendable {
    public var mode: ReferenceWipeMode = .off
    public var fraction: Float = 0.5
    public var texture: MTLTexture?
    public var label: String?
    public var revision: Int = 0

    public init() {}

    public var isActive: Bool {
        mode != .off && texture != nil
    }
}

/// Per-frame render inputs. Defaults show the raw decoded picture.
public struct RenderParameters {
    public var grade = GradeSettings()
    public var lut: Lut3DTexture?
    public var desqueeze = DesqueezeParameters()
    public var crop = CropParameters()
    public var fx = FXSettings()
    /// User-selected stabilization strength (preview + export).
    public var stabilization = StabilizationSettings()
    /// Per-frame crop transform computed by `VideoStabilizer`.
    public var stabilizationTransform = StabilizationTransform()
    public var referenceWipe = ReferenceWipeParameters()
    /// Title / PiP textures, drawn in order after the picture.
    public var overlays: [OverlayLayer] = []
    /// Timeline time in seconds, used for grain animation.
    public var time: Double = 0

    public init() {}

    public init(grade: GradeSettings, lut: Lut3DTexture? = nil) {
        self.grade = grade
        self.lut = lut
    }
}
