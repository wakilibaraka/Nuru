// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 2.2: grade controls + uploaded 3D LUT handed to the Metal renderer.

import Metal

/// Mirrors `nuru-core`'s `GradeParams` (core-rs/src/grade.rs). `exposure` is in
/// stops (the core field is `brightness`). `bypass` is the A/B switch: when
/// true the renderer shows the raw decoded picture with no LUT or grade.
public struct GradeSettings: Equatable, Sendable {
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
public struct CropParameters: Equatable, Sendable {
    public var aspect: Double?

    public init(aspect: Double? = nil) {
        self.aspect = aspect
    }

    public var isActive: Bool { aspect != nil }
}

/// Per-frame render inputs. Defaults show the raw decoded picture.
public struct RenderParameters {
    public var grade = GradeSettings()
    public var lut: Lut3DTexture?
    public var desqueeze = DesqueezeParameters()
    public var crop = CropParameters()

    public init() {}

    public init(grade: GradeSettings, lut: Lut3DTexture? = nil) {
        self.grade = grade
        self.lut = lut
    }
}
