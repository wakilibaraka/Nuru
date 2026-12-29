// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.2: grade controls + uploaded 3D LUT handed to the Metal renderer.

import CoreGraphics
import CoreVideo
import Metal
import NuruCore

/// One-click look matching `core-rs/src/grade.rs::Style`.
public enum GradeStyle: String, Codable, CaseIterable, Equatable, Sendable {
    case none
    case blackWhite = "black_white"
    case sepia
    case vintage
    case cinema
    case cold

    public init(coreName: String) {
        self = GradeStyle(rawValue: coreName) ?? .none
    }

    public var displayName: String {
        switch self {
        case .none: return "None"
        case .blackWhite: return "Black & White"
        case .sepia: return "Sepia"
        case .vintage: return "Vintage"
        case .cinema: return "Cinema"
        case .cold: return "Cold"
        }
    }

    var shaderValue: Float {
        switch self {
        case .none: return 0
        case .blackWhite: return 1
        case .sepia: return 2
        case .vintage: return 3
        case .cinema: return 4
        case .cold: return 5
        }
    }
}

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
    public var vibrance: Float = 0.0
    public var hue: Float = 0.0
    public var lift: Float = 0.0
    public var gamma: Float = 0.0
    public var gain: Float = 0.0
    public var style: GradeStyle = .none
    public var styleAmount: Float = 1.0
    public var bypass: Bool = false

    public init() {}

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        lutStrength = try c.decodeIfPresent(Float.self, forKey: .lutStrength) ?? 1.0
        temperature = try c.decodeIfPresent(Float.self, forKey: .temperature) ?? 0.0
        tint = try c.decodeIfPresent(Float.self, forKey: .tint) ?? 0.0
        exposure = try c.decodeIfPresent(Float.self, forKey: .exposure) ?? 0.0
        shadows = try c.decodeIfPresent(Float.self, forKey: .shadows) ?? 0.0
        highlights = try c.decodeIfPresent(Float.self, forKey: .highlights) ?? 0.0
        contrast = try c.decodeIfPresent(Float.self, forKey: .contrast) ?? 0.0
        saturation = try c.decodeIfPresent(Float.self, forKey: .saturation) ?? 0.0
        vibrance = try c.decodeIfPresent(Float.self, forKey: .vibrance) ?? 0.0
        hue = try c.decodeIfPresent(Float.self, forKey: .hue) ?? 0.0
        lift = try c.decodeIfPresent(Float.self, forKey: .lift) ?? 0.0
        gamma = try c.decodeIfPresent(Float.self, forKey: .gamma) ?? 0.0
        gain = try c.decodeIfPresent(Float.self, forKey: .gain) ?? 0.0
        style = try c.decodeIfPresent(GradeStyle.self, forKey: .style) ?? .none
        styleAmount = try c.decodeIfPresent(Float.self, forKey: .styleAmount) ?? 1.0
        bypass = try c.decodeIfPresent(Bool.self, forKey: .bypass) ?? false
    }

    public static let neutral = GradeSettings()

    public var isNeutral: Bool {
        lutStrength == 1.0 && temperature == 0 && tint == 0 && exposure == 0
            && shadows == 0 && highlights == 0 && contrast == 0 && saturation == 0
            && vibrance == 0 && hue == 0 && lift == 0 && gamma == 0 && gain == 0
            && style == .none
    }
}

/// Tunable YCbCr chroma key matching `core-rs/src/grade.rs::ChromaKey`.
public struct ChromaKeySettings: Codable, Equatable, Sendable {
    /// 0xRRGGBB key color.
    public var color: UInt32
    /// 0..100
    public var strength: Float
    /// 0..100
    public var softness: Float
    /// 0..100
    public var spill: Float
    public var enabled: Bool

    public init(
        color: UInt32 = 0x00B140,
        strength: Float = 50,
        softness: Float = 30,
        spill: Float = 70,
        enabled: Bool = true
    ) {
        self.color = color
        self.strength = strength
        self.softness = softness
        self.spill = spill
        self.enabled = enabled
    }

    public init(info: ChromaKeyInfo, enabled: Bool = true) {
        self.color = info.color
        self.strength = info.strength
        self.softness = info.softness
        self.spill = info.spill
        self.enabled = enabled
    }
}

/// Parametric SDF mask shapes matching `core-rs/src/fx.rs::ShapeMaskKind`.
public enum ShapeMaskKind: String, Codable, CaseIterable, Equatable, Sendable {
    case rect
    case roundedRect = "rounded_rect"
    case circle
    case ellipse
    case heart
    case star
    case splitLine = "split_line"
    case gradientLinear = "gradient_linear"
    case gradientRadial = "gradient_radial"

    public init(coreName: String) {
        self = ShapeMaskKind(rawValue: coreName) ?? .roundedRect
    }

    var shaderValue: Int32 {
        switch self {
        case .rect: return 0
        case .roundedRect: return 1
        case .circle: return 2
        case .ellipse: return 3
        case .heart: return 4
        case .star: return 5
        case .splitLine: return 6
        case .gradientLinear: return 7
        case .gradientRadial: return 8
        }
    }
}

/// Parametric shape mask in the locked center-origin normalized coordinate contract:
/// `(cx, cy) = (0, 0)` is the canvas center; `w, h` are canvas width/height fractions.
public struct ShapeMaskSettings: Codable, Equatable, Sendable {
    public var kind: ShapeMaskKind
    public var cx: Float
    public var cy: Float
    public var w: Float
    public var h: Float
    public var rotationDeg: Float
    public var cornerRadius: Float
    public var feather: Float
    public var invert: Bool

    public init(
        kind: ShapeMaskKind = .roundedRect,
        cx: Float = 0,
        cy: Float = 0,
        w: Float = 0.6,
        h: Float = 0.6,
        rotationDeg: Float = 0,
        cornerRadius: Float = 0.08,
        feather: Float = 0.02,
        invert: Bool = false
    ) {
        self.kind = kind
        self.cx = cx
        self.cy = cy
        self.w = w
        self.h = h
        self.rotationDeg = rotationDeg
        self.cornerRadius = cornerRadius
        self.feather = feather
        self.invert = invert
    }

    public init(info: ShapeMaskInfo) {
        self.kind = ShapeMaskKind(coreName: info.kind)
        self.cx = info.cx
        self.cy = info.cy
        self.w = info.w
        self.h = info.h
        self.rotationDeg = info.rotationDeg
        self.cornerRadius = info.cornerRadius
        self.feather = info.feather
        self.invert = info.invert
    }
}

/// 24 standard compositing blend modes matching `core-rs/src/fx.rs::BlendMode`.
public enum BlendModeKind: String, Codable, CaseIterable, Equatable, Sendable {
    case normal
    case multiply
    case screen
    case overlay
    case darken
    case lighten
    case colorDodge = "color_dodge"
    case colorBurn = "color_burn"
    case hardLight = "hard_light"
    case softLight = "soft_light"
    case difference
    case exclusion
    case hue
    case saturation
    case color
    case luminosity
    case add
    case subtract
    case divide
    case linearBurn = "linear_burn"
    case linearDodge = "linear_dodge"
    case vividLight = "vivid_light"
    case pinLight = "pin_light"
    case hardMix = "hard_mix"

    public init(coreName: String) {
        self = BlendModeKind(rawValue: coreName) ?? .normal
    }

    var shaderValue: Int32 {
        switch self {
        case .normal: return 0
        case .multiply: return 1
        case .screen: return 2
        case .overlay: return 3
        case .darken: return 4
        case .lighten: return 5
        case .colorDodge: return 6
        case .colorBurn: return 7
        case .hardLight: return 8
        case .softLight: return 9
        case .difference: return 10
        case .exclusion: return 11
        case .hue: return 12
        case .saturation: return 13
        case .color: return 14
        case .luminosity: return 15
        case .add: return 16
        case .subtract: return 17
        case .divide: return 18
        case .linearBurn: return 19
        case .linearDodge: return 20
        case .vividLight: return 21
        case .pinLight: return 22
        case .hardMix: return 23
        }
    }
}

/// Region GPU effect operating on the flattened composite beneath an EffectLayer.
public enum RegionEffectKind: String, Codable, CaseIterable, Equatable, Sendable {
    case gaussianBlur = "gaussian_blur"
    case mosaic
    case glow
    case chromaticAberration = "chromatic_aberration"
    case glitch
    case sharpen
    case vignette

    public init(coreName: String) {
        self = RegionEffectKind(rawValue: coreName) ?? .gaussianBlur
    }

    var shaderValue: Int32 {
        switch self {
        case .gaussianBlur: return 0
        case .mosaic: return 1
        case .glow: return 2
        case .chromaticAberration: return 3
        case .glitch: return 4
        case .sharpen: return 5
        case .vignette: return 6
        }
    }
}

/// 11 GPU transitions matching `core-rs/src/fx.rs::TransitionKind`.
public enum TransitionEffectKind: String, Codable, CaseIterable, Equatable, Sendable {
    case crossfade
    case dipBlack = "dip_black"
    case slideLeft = "slide_left"
    case slideUp = "slide_up"
    case push
    case zoom
    case wipeLeft = "wipe_left"
    case circleIris = "circle_iris"
    case whipPanBlur = "whip_pan_blur"
    case glitchCut = "glitch_cut"
    case lightLeak = "light_leak"

    public init(coreName: String) {
        self = TransitionEffectKind(rawValue: coreName) ?? .crossfade
    }

    var shaderValue: Int32 {
        switch self {
        case .crossfade: return 0
        case .dipBlack: return 1
        case .slideLeft: return 2
        case .slideUp: return 3
        case .push: return 4
        case .zoom: return 5
        case .wipeLeft: return 6
        case .circleIris: return 7
        case .whipPanBlur: return 8
        case .glitchCut: return 9
        case .lightLeak: return 10
        }
    }
}

/// Super-resolution mode matching `core-rs/src/fx.rs::UpscaleMode`.
public enum UpscaleMode: String, CaseIterable, Codable, Equatable, Sendable {
    case off = "none"
    case metalFx2x = "metalfx_2x"
    case coreMl2x = "coreml_esrgan_2x"

    public init(coreName: String) {
        self = UpscaleMode(rawValue: coreName) ?? .off
    }

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .metalFx2x: return "Fast Spatial 2×"
        case .coreMl2x: return "CoreML 2× (Local)"
        }
    }

    public var isEnabled: Bool { self != .off }
}

/// On-device Vision AI mask mode (Slice 12.6).
public enum AiMaskModeKind: String, CaseIterable, Codable, Equatable, Sendable {
    case off
    case magicMask = "magic_mask"
    case magicRemover = "magic_remover"

    public init(coreName: String) {
        switch coreName {
        case "magic_mask", "person_cutout", "object_track", "coreml_matting":
            self = .magicMask
        case "magic_remover":
            self = .magicRemover
        default:
            self = .off
        }
    }

    public var displayName: String {
        switch self {
        case .off: return "Off"
        case .magicMask: return "Magic Mask"
        case .magicRemover: return "Magic Remover"
        }
    }

    var shaderValue: Int32 {
        switch self {
        case .off: return 0
        case .magicMask: return 1
        case .magicRemover: return 2
        }
    }
}

/// Source-media-indexed AI mask & remover settings (`roiNorm` uses top-left
/// normalized `0...1` coordinates when set).
public struct AiMaskSettings: Codable, Equatable, Sendable {
    public var mode: AiMaskModeKind
    public var feather: Float
    public var invert: Bool
    public var roiNorm: CGRect?
    public var cacheKey: String
    public var temporalSmoothing: Int

    public init(
        mode: AiMaskModeKind = .off,
        feather: Float = 0.08,
        invert: Bool = false,
        roiNorm: CGRect? = nil,
        cacheKey: String = "",
        temporalSmoothing: Int = 3
    ) {
        self.mode = mode
        self.feather = min(max(feather, 0), 1)
        self.invert = invert
        self.roiNorm = roiNorm
        self.cacheKey = cacheKey
        self.temporalSmoothing = min(max(temporalSmoothing, 0), 5)
    }

    public init(info: AiMaskInfo, roiNorm: CGRect? = nil) {
        self.mode = AiMaskModeKind(coreName: info.mode)
        self.feather = min(max(info.feather, 0), 1)
        self.invert = info.invert
        self.roiNorm = roiNorm
        self.cacheKey = info.cacheKey
        self.temporalSmoothing = Int(info.temporalSmoothing)
    }

    public var ffiInfo: AiMaskInfo? {
        guard mode != .off, !cacheKey.isEmpty else { return nil }
        return AiMaskInfo(
            mode: mode.rawValue,
            cacheKey: cacheKey,
            feather: min(max(feather, 0), 1),
            invert: invert,
            temporalSmoothing: UInt8(min(max(temporalSmoothing, 0), 5))
        )
    }

    public var isEnabled: Bool { mode != .off && !cacheKey.isEmpty }
}

/// One media layer fed into `MetalFrameRenderer.compositeFrame(...)`.
/// Uses the locked center-origin normalized coordinate contract: `(0, 0)` is
/// canvas center, `pos` is a canvas fraction, and `scale = (1, 1)` is fit-to-canvas.
public struct CompositorLayerFrame {
    public var pixelBuffer: CVPixelBuffer?
    public var texture: MTLTexture?
    public var desqueeze = DesqueezeParameters()
    public var stabilizationTransform = StabilizationTransform()
    public var upscaleMode: UpscaleMode = .off
    public var chromaKey: ChromaKeySettings?
    public var shapeMask: ShapeMaskSettings?
    public var aiMaskTexture: MTLTexture?
    public var aiMaskPixelBuffer: CVPixelBuffer?
    public var aiMaskMode: AiMaskModeKind = .magicMask
    public var aiMaskFeather: Float = 0
    public var aiMaskInvert: Bool = false
    public var grade = GradeSettings()
    public var lut: Lut3DTexture?
    public var fx = FXSettings()
    public var posX: Float = 0
    public var posY: Float = 0
    public var scaleX: Float = 1
    public var scaleY: Float = 1
    public var rotationDeg: Float = 0
    public var opacity: Float = 1
    public var blendMode: BlendModeKind = .normal
    public var flipH: Bool = false
    public var flipV: Bool = false
    /// Left, Top, Right, Bottom fractions cut off (`0...0.9`).
    public var crop: (Float, Float, Float, Float) = (0, 0, 0, 0)
    /// `nil` or `false` = aspect-fit; `true` = aspect-fill.
    public var fill: Bool?
    public var time: Double = 0

    public init(pixelBuffer: CVPixelBuffer) {
        self.pixelBuffer = pixelBuffer
    }

    public init(texture: MTLTexture) {
        self.texture = texture
    }
}

/// One region effect layer applied to the flattened composite beneath it.
public struct CompositorRegionEffect: Equatable, Sendable {
    public var kind: RegionEffectKind
    public var intensity: Float
    public var opacity: Float
    public var shapeMask: ShapeMaskSettings?
    public var time: Double

    public init(
        kind: RegionEffectKind,
        intensity: Float = 0.5,
        opacity: Float = 1.0,
        shapeMask: ShapeMaskSettings? = nil,
        time: Double = 0
    ) {
        self.kind = kind
        self.intensity = intensity
        self.opacity = opacity
        self.shapeMask = shapeMask
        self.time = time
    }
}

/// Active GPU transition between two evaluated layers on `TrackRef::Video`.
public struct CompositorTransitionFrame {
    public var kind: TransitionEffectKind
    public var progress: Float
    public var from: CompositorLayerFrame
    public var to: CompositorLayerFrame
    public var time: Double

    public init(
        kind: TransitionEffectKind,
        progress: Float,
        from: CompositorLayerFrame,
        to: CompositorLayerFrame,
        time: Double = 0
    ) {
        self.kind = kind
        self.progress = progress
        self.from = from
        self.to = to
        self.time = time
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
    public var rotationDeg: Float

    public init(
        texture: MTLTexture,
        rect: CGRect = CGRect(x: 0, y: 0, width: 1, height: 1),
        opacity: Float = 1,
        rotationDeg: Float = 0
    ) {
        self.texture = texture
        self.rect = rect
        self.opacity = opacity
        self.rotationDeg = rotationDeg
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
    public private(set) var savedUpscaleMode: UpscaleMode?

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
        let full = resolveAll(
            mode: mode,
            currentFX: currentFX,
            currentWipeMode: currentWipeMode,
            currentStabilization: currentStabilization,
            currentUpscaleMode: savedUpscaleMode ?? .off
        )
        return (full.fx, full.wipeMode, full.stabilization)
    }

    public mutating func resolveAll(
        mode: NuruExperienceMode,
        currentFX: FXSettings,
        currentWipeMode: ReferenceWipeMode,
        currentStabilization: StabilizationSettings = StabilizationSettings(),
        currentUpscaleMode: UpscaleMode = .off
    ) -> (fx: FXSettings, wipeMode: ReferenceWipeMode, stabilization: StabilizationSettings, upscaleMode: UpscaleMode) {
        if mode == .essential {
            if !currentFX.isNeutral { savedFX = currentFX }
            if currentWipeMode != .off { savedWipeMode = currentWipeMode }
            if currentStabilization.isEnabled { savedStabilization = currentStabilization }
            if currentUpscaleMode.isEnabled { savedUpscaleMode = currentUpscaleMode }
            return (FXSettings(), .off, StabilizationSettings(), .off)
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
        let upscaleMode: UpscaleMode
        if let saved = savedUpscaleMode {
            upscaleMode = saved
            savedUpscaleMode = nil
        } else {
            upscaleMode = currentUpscaleMode
        }
        return (fx, wipeMode, stabilization, upscaleMode)
    }

    public var hasSavedEffects: Bool {
        (savedFX.map { !$0.isNeutral } ?? false)
            || (savedStabilization?.isEnabled ?? false)
            || (savedUpscaleMode?.isEnabled ?? false)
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
    /// Per-frame crop transform computed by `VideoStabilizer` or 2-pass Vision cache.
    public var stabilizationTransform = StabilizationTransform()
    /// Active 2-pass stabilization cache key (source-time lookup when non-nil).
    public var stabilizationCacheKey: String?
    /// Super-resolution upscale mode (Creator / Cinema Pro only; off in Essential).
    public var upscaleMode: UpscaleMode = .off
    /// On-device Vision Magic Mask / Remover settings (Creator / Cinema Pro only; off in Essential).
    public var aiMask = AiMaskSettings()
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
