// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 4.2: overlay/PiP compositor for the viewer. Maps timeline title and
// image clips on Overlay 1/2 to cached Metal textures and overlay rects.

import CoreGraphics
import Foundation
import Metal

public enum OverlayContent: Equatable, Sendable {
    case title(TitleRenderSpec)
    case image(URL)
}

public struct OverlayItem: Equatable, Sendable {
    public var id: UInt64
    /// 0 = Overlay 1, 1 = Overlay 2.
    public var trackIndex: Int
    public var start: Double
    public var duration: Double
    public var content: OverlayContent

    public init(id: UInt64, trackIndex: Int, start: Double, duration: Double, content: OverlayContent) {
        self.id = id
        self.trackIndex = trackIndex
        self.start = start
        self.duration = duration
        self.content = content
    }

    public var end: Double { start + duration }
}

public final class OverlayCompositor {
    private let device: MTLDevice
    private var titleCache: [String: MTLTexture] = [:]
    private var imageCache: [String: MTLTexture?] = [:]
    private let maxCachedTitles = 8
    private let maxCachedImages = 8
    private var titleOrder: [String] = []
    private var imageOrder: [String] = []

    public init(device: MTLDevice) {
        self.device = device
    }

    /// Fill `parameters.overlays` with the clips active at `time` (seconds).
    /// `pictureAspect` is width/height of the visible (desqueezed/cropped) picture.
    public func compose(
        items: [OverlayItem], at time: Double, pictureAspect: Double,
        into parameters: inout RenderParameters
    ) {
        let aspect = pictureAspect.isFinite && pictureAspect > 0.05 ? pictureAspect : 16.0 / 9.0
        var layers: [OverlayLayer] = []
        let active = items
            .filter { time >= $0.start - 0.0005 && time < $0.end + 0.0005 }
            .sorted { $0.trackIndex < $1.trackIndex }
        for item in active {
            let elapsed = time - item.start
            let remaining = item.end - time
            switch item.content {
            case .title(let spec):
                let pixelWidth = 1280
                var pixelHeight = Int((Double(pixelWidth) / aspect).rounded())
                pixelHeight -= pixelHeight % 2
                pixelHeight = max(64, pixelHeight)
                let key = "\(spec.text)|\(spec.fontFamily)|\(spec.sizeFraction)|\(spec.bold)|\(spec.italic)|\(spec.colorARGB)|\(spec.backgroundARGB)|\(spec.halign)|\(spec.valign)|\(spec.boxed)|\(pixelWidth)x\(pixelHeight)"
                let texture: MTLTexture?
                if let hit = titleCache[key] {
                    texture = hit
                } else if let made = try? TitleRenderer.makeTitleTexture(
                    spec: spec, pixelWidth: pixelWidth, pixelHeight: pixelHeight, device: device
                ) {
                    titleCache[key] = made
                    titleOrder.append(key)
                    while titleOrder.count > maxCachedTitles {
                        let old = titleOrder.removeFirst()
                        titleCache.removeValue(forKey: old)
                    }
                    texture = made
                } else {
                    texture = nil
                }
                guard let texture else { continue }
                var opacity: Float = 1
                if spec.animation != "none" {
                    let fadeIn = Float(min(max(elapsed / 0.4, 0), 1))
                    let fadeOut = Float(min(max(remaining / 0.4, 0), 1))
                    opacity = min(fadeIn, fadeOut)
                }
                var rect = CGRect(x: 0, y: 0, width: 1, height: 1)
                if spec.animation == "rise" {
                    rect.origin.y = CGFloat(1 - min(max(elapsed / 0.4, 0), 1)) * 0.04
                } else if spec.animation == "drop" {
                    rect.origin.y = CGFloat(1 - min(max(remaining / 0.4, 0), 1)) * 0.04
                } else if spec.animation == "drift" {
                    rect.origin.y = -CGFloat(min(elapsed / max(item.duration, 0.1), 1)) * 0.03
                }
                layers.append(OverlayLayer(texture: texture, rect: rect, opacity: opacity))
            case .image(let url):
                let texture: MTLTexture?
                let key = url.path
                if let cached = imageCache[key] {
                    texture = cached
                } else if let made = try? TitleRenderer.makeImageTexture(url: url, device: device) {
                    imageCache[key] = made
                    imageOrder.append(key)
                    while imageOrder.count > maxCachedImages {
                        let old = imageOrder.removeFirst()
                        imageCache.removeValue(forKey: old)
                    }
                    texture = made
                } else {
                    imageCache[key] = MTLTexture?.none
                    texture = nil
                }
                guard let texture else { continue }
                let margin: CGFloat = 0.035
                let widthShare: CGFloat = 0.27
                let imageAspect = CGFloat(texture.width) / CGFloat(max(texture.height, 1))
                let w = widthShare
                let h = min(max(w * imageAspect / CGFloat(aspect), 0.05), 0.75)
                let x = 1 - margin - w
                // Overlay 1 sits bottom-right; Overlay 2 sits top-right so two PiPs do not cover each other.
                let y: CGFloat = item.trackIndex == 0 ? (1 - margin - h) : margin
                layers.append(OverlayLayer(
                    texture: texture,
                    rect: CGRect(x: x, y: y, width: w, height: h),
                    opacity: 1
                ))
            }
        }
        parameters.overlays = layers
    }
}
