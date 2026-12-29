// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 12.3b: Offline LocalAssetLibrary, Handwriting draw-in/erase-out + texture cache,
// Sticker compositing, whisper-cli -ojf word-level token parsing & Kinetic Captions.

import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import Metal
@testable import NuruPlayer
import XCTest

final class CreativeOverlaysTests: XCTestCase {
    private func makeFrame(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8) throws -> CVPixelBuffer {
        var buffer: CVPixelBuffer?
        let attrs: [String: Any] = [
            kCVPixelBufferCGImageCompatibilityKey as String: true,
            kCVPixelBufferCGBitmapContextCompatibilityKey as String: true,
            kCVPixelBufferMetalCompatibilityKey as String: true,
        ]
        let status = CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            attrs as CFDictionary, &buffer
        )
        XCTAssertEqual(status, kCVReturnSuccess)
        let pb = try XCTUnwrap(buffer)
        CVPixelBufferLockBaseAddress(pb, [])
        defer { CVPixelBufferUnlockBaseAddress(pb, []) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(pb))
        let stride = CVPixelBufferGetBytesPerRow(pb)
        let ptr = base.assumingMemoryBound(to: UInt8.self)
        for y in 0..<height {
            for x in 0..<width {
                let p = y * stride + x * 4
                ptr[p] = b
                ptr[p + 1] = g
                ptr[p + 2] = r
                ptr[p + 3] = 255
            }
        }
        return pb
    }

    private func renderFrame(
        _ frame: CVPixelBuffer,
        renderer: MetalFrameRenderer,
        params: RenderParameters,
        width: Int,
        height: Int
    ) throws -> (pixels: [UInt8], stride: Int) {
        var target: CVPixelBuffer?
        CVPixelBufferCreate(
            kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA,
            [kCVPixelBufferMetalCompatibilityKey as String: true] as CFDictionary,
            &target
        )
        let out = try XCTUnwrap(target)
        try renderer.render(pixelBuffer: frame, into: out, parameters: params, wait: true)
        CVPixelBufferLockBaseAddress(out, .readOnly)
        defer { CVPixelBufferUnlockBaseAddress(out, .readOnly) }
        let base = try XCTUnwrap(CVPixelBufferGetBaseAddress(out))
        let stride = CVPixelBufferGetBytesPerRow(out)
        let bytes = Array(UnsafeBufferPointer(start: base.assumingMemoryBound(to: UInt8.self), count: stride * height))
        return (bytes, stride)
    }

    private func nonEmptyAlphaPixels(_ texture: MTLTexture) -> Int {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        var count = 0
        for i in 0..<(w * h) where bytes[i * 4 + 3] > 20 {
            count += 1
        }
        return count
    }

    private func textureBytes(_ texture: MTLTexture) -> [UInt8] {
        let w = texture.width, h = texture.height
        var bytes = [UInt8](repeating: 0, count: w * h * 4)
        texture.getBytes(&bytes, bytesPerRow: w * 4, from: MTLRegionMake2D(0, 0, w, h), mipmapLevel: 0)
        return bytes
    }

    // MARK: 1. LocalAssetLibrary Discovery, Search & Offline Synthesis

    func testLocalAssetLibraryBundledAndDropInDiscovery() throws {
        let fm = FileManager.default
        let tmpRoot = fm.temporaryDirectory.appendingPathComponent("nuru-assets-\(UUID().uuidString)")
        let lutsRoot = tmpRoot.appendingPathComponent("luts-root")
        try fm.createDirectory(at: tmpRoot, withIntermediateDirectories: true)
        try fm.createDirectory(at: lutsRoot.appendingPathComponent("Film"), withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmpRoot) }

        LocalAssetLibrary.ensureAssetPackDirectories(root: tmpRoot)
        for cat in LocalAssetCategory.allCases {
            var isDir: ObjCBool = false
            XCTAssertTrue(
                fm.fileExists(atPath: LocalAssetLibrary.directory(for: cat, root: tmpRoot).path, isDirectory: &isDir) && isDir.boolValue,
                "Missing folder for \(cat.rawValue)"
            )
        }

        // Drop-in files across categories
        try "TITLE \"DropLUT\"\nLUT_3D_SIZE 2\n".write(
            to: lutsRoot.appendingPathComponent("Film/WarmGold.cube"), atomically: true, encoding: .utf8
        )
        try "TITLE \"PackLUT\"\nLUT_3D_SIZE 2\n".write(
            to: LocalAssetLibrary.directory(for: .luts, root: tmpRoot).appendingPathComponent("SunsetPack.cube"),
            atomically: true, encoding: .utf8
        )
        try "{\"name\":\"Custom Prism\",\"kind\":\"light_leak\",\"duration\":0.9}".write(
            to: LocalAssetLibrary.directory(for: .transitions, root: tmpRoot).appendingPathComponent("prism.json"),
            atomically: true, encoding: .utf8
        )
        try Data([0x89, 0x50, 0x4E, 0x47]).write(
            to: LocalAssetLibrary.directory(for: .stickers, root: tmpRoot).appendingPathComponent("CameraBadge.png")
        )
        try Data("RIFF".utf8).write(
            to: LocalAssetLibrary.directory(for: .sfx, root: tmpRoot).appendingPathComponent("WhipCustom.wav")
        )
        let customMotion = MotionPresetSpec(
            id: "bounce_pop", name: "Bounce Pop",
            keyframes: [MotionKeyframeSpec(progress: 0, scaleX: 0.5, scaleY: 0.5), MotionKeyframeSpec(progress: 1, scaleX: 1, scaleY: 1)]
        )
        try JSONEncoder().encode(customMotion).write(
            to: LocalAssetLibrary.directory(for: .motionPresets, root: tmpRoot).appendingPathComponent("bounce.json")
        )

        let allA = LocalAssetLibrary.scanAll(assetPacksRoot: tmpRoot, lutsDirectory: lutsRoot)
        let allB = LocalAssetLibrary.scanAll(assetPacksRoot: tmpRoot, lutsDirectory: lutsRoot)
        XCTAssertEqual(allA.map(\.id), allB.map(\.id), "Deterministic ordering across scans")

        XCTAssertTrue(allA.contains { $0.category == .luts && $0.name == "WarmGold" && $0.source == .lutLibrary })
        XCTAssertTrue(allA.contains { $0.category == .luts && $0.name == "SunsetPack" && $0.source == .dropIn })
        XCTAssertTrue(allA.contains { $0.category == .transitions && $0.name == "Custom Prism" && $0.transitionKind == .lightLeak })
        XCTAssertTrue(allA.contains { $0.category == .stickers && $0.name == "CameraBadge" && $0.source == .dropIn })
        XCTAssertTrue(allA.contains { $0.category == .sfx && $0.name == "WhipCustom" && $0.source == .dropIn })
        XCTAssertTrue(allA.contains { $0.category == .motionPresets && $0.name == "Bounce Pop" && $0.source == .dropIn })
        XCTAssertGreaterThanOrEqual(LocalAssetLibrary.search(query: "prism", category: .transitions, in: allA).count, 1)
        XCTAssertGreaterThanOrEqual(LocalAssetLibrary.search(query: "open gate", category: .stickers, in: allA).count, 1)

        // Built-in offline SFX materialization writes valid 48 kHz mono WAV
        let wavURL = try XCTUnwrap(LocalAssetLibrary.ensureBuiltInSFXFile(id: "sfx.whoosh", assetPacksRoot: tmpRoot))
        let audio = try AVAudioFile(forReading: wavURL)
        XCTAssertEqual(audio.processingFormat.sampleRate, 48_000, accuracy: 1)
        XCTAssertEqual(audio.processingFormat.channelCount, 1)
        XCTAssertGreaterThan(audio.length, 10_000)

        // Procedural offline sticker renders non-empty transparent CGImage
        let cg = try XCTUnwrap(LocalAssetLibrary.renderStickerCGImage(assetID: "sticker.rec", tintARGB: 0xFFFF_3B30, size: 128))
        XCTAssertEqual(cg.width, 128)
        XCTAssertGreaterThan(cg.height, 40)
    }

    // MARK: 2. Handwriting Draw-In / Erase-Out & Texture Cache Reuse

    func testHandwritingDrawInEraseOutAndTextureCacheReuse() throws {
        let renderer = try MetalFrameRenderer()
        let compositor = OverlayCompositor(device: renderer.device)
        let strokes = [
            HandwritingStroke(
                points: [
                    HandwritingPoint(x: 0.1, y: 0.5),
                    HandwritingPoint(x: 0.5, y: 0.5),
                    HandwritingPoint(x: 0.9, y: 0.5),
                ],
                colorARGB: 0xFFFF_D60A,
                lineWidth: 14.0
            ),
        ]
        let hw = OverlayItem(
            id: 101, trackIndex: 1, start: 0.0, duration: 2.0,
            content: .handwriting(HandwritingOverlaySpec(
                strokes: strokes, drawInSeconds: 1.0, eraseOutSeconds: 0.5
            ))
        )

        var pEarly = RenderParameters()
        compositor.compose(items: [hw], at: 0.2, pictureAspect: 16.0 / 9.0, into: &pEarly)
        XCTAssertEqual(pEarly.overlays.count, 1)
        let earlyAlpha = nonEmptyAlphaPixels(pEarly.overlays[0].texture)

        var pLate = RenderParameters()
        compositor.compose(items: [hw], at: 0.8, pictureAspect: 16.0 / 9.0, into: &pLate)
        XCTAssertEqual(pLate.overlays.count, 1)
        let lateAlpha = nonEmptyAlphaPixels(pLate.overlays[0].texture)

        XCTAssertGreaterThan(earlyAlpha, 50)
        XCTAssertGreaterThan(lateAlpha, earlyAlpha * 2, "t=0.8 must draw significantly more stroke than t=0.2")

        // Erase-out near end (t=1.9 -> 0.1s remaining of 0.5s erase-out) retracts/fades compared to t=0.8
        var pErase = RenderParameters()
        compositor.compose(items: [hw], at: 1.9, pictureAspect: 16.0 / 9.0, into: &pErase)
        XCTAssertEqual(pErase.overlays.count, 1)
        let eraseAlpha = nonEmptyAlphaPixels(pErase.overlays[0].texture)
        XCTAssertLessThan(eraseAlpha, lateAlpha, "erase-out must reduce visible stroke")

        // Re-evaluating at t=0.8 must reuse cached Metal texture with zero new misses
        let missesBefore = compositor.handwritingCacheMisses
        let hitsBefore = compositor.handwritingCacheHits
        var pRepeat = RenderParameters()
        compositor.compose(items: [hw], at: 0.8, pictureAspect: 16.0 / 9.0, into: &pRepeat)
        XCTAssertEqual(compositor.handwritingCacheMisses, missesBefore)
        XCTAssertEqual(compositor.handwritingCacheHits, hitsBefore + 1)
        XCTAssertTrue(pRepeat.overlays[0].texture === pLate.overlays[0].texture, "Same Metal texture instance reused from cache")
    }

    // MARK: 3. Sticker Overlay Compositing & Motion Preset

    func testStickerOverlayCompositingAndCacheReuse() throws {
        let renderer = try MetalFrameRenderer()
        let compositor = OverlayCompositor(device: renderer.device)
        let motion = LocalAssetLibrary.builtInMotionPresets.first { $0.id == "motion.pop_in" }!
        let sticker = OverlayItem(
            id: 202, trackIndex: 0, start: 0.0, duration: 2.0,
            content: .sticker(StickerOverlaySpec(assetID: "sticker.star", tintARGB: 0xFFE6_A740, widthShare: 0.25)),
            transform: OverlayTransform(posX: 0.0, posY: 0.0, scaleX: 1.2, scaleY: 1.2, rotationDeg: 10, opacity: 1.0),
            motionPreset: motion
        )

        // At t=0.0 motion.pop_in starts at opacity 0; at t=1.0 opacity is 1.0
        var pStart = RenderParameters()
        compositor.compose(items: [sticker], at: 0.0, pictureAspect: 16.0 / 9.0, into: &pStart)
        XCTAssertEqual(pStart.overlays.first?.opacity ?? 1, 0, accuracy: 0.01)

        var pMid = RenderParameters()
        compositor.compose(items: [sticker], at: 1.0, pictureAspect: 16.0 / 9.0, into: &pMid)
        XCTAssertEqual(pMid.overlays.count, 1)
        XCTAssertEqual(pMid.overlays[0].opacity, 1.0, accuracy: 0.01)
        XCTAssertEqual(pMid.overlays[0].rotationDeg, 10.0, accuracy: 0.1)

        let w = 160, h = 90
        let baseFrame = try makeFrame(width: w, height: h, r: 20, g: 25, b: 30)
        let out = try renderFrame(baseFrame, renderer: renderer, params: pMid, width: w, height: h)
        let centerPixelOffset = (h / 2) * out.stride + (w / 2) * 4
        let centerR = Int(out.pixels[centerPixelOffset + 2])
        let cornerR = Int(out.pixels[4 * out.stride + 4 * 4 + 2])
        XCTAssertGreaterThan(centerR, cornerR + 40, "Sticker pixels composite cleanly over center of frame")

        // Second compose reuses cached sticker texture
        let hitsBefore = compositor.stickerCacheHits
        var pAgain = RenderParameters()
        compositor.compose(items: [sticker], at: 1.2, pictureAspect: 16.0 / 9.0, into: &pAgain)
        XCTAssertEqual(compositor.stickerCacheHits, hitsBefore + 1)
    }

    // MARK: 4. whisper-cli -ojf Word Token Merging, Fallback & Kinetic Captions

    func testWhisperCppJSONSubwordMergingAndProportionalFallback() throws {
        // Case A: BPE/SentencePiece sub-word tokens + punctuation + leading/trailing silence tightening
        let jsonWithTokens: [String: Any] = [
            "transcription": [
                [
                    "offsets": ["from": 1000, "to": 3500],
                    "text": " Lumix cinema, ready!",
                    "tokens": [
                        ["text": "[_BEG_]", "offsets": ["from": 1000, "to": 1000]],
                        ["text": " Lu", "offsets": ["from": 1200, "to": 1450]],
                        ["text": "mix", "offsets": ["from": 1450, "to": 1700]],
                        ["text": "▁cine", "offsets": ["from": 1800, "to": 2100]],
                        ["text": "ma", "offsets": ["from": 2100, "to": 2350]],
                        ["text": ",", "offsets": ["from": 2350, "to": 2400]],
                        ["text": " ready", "offsets": ["from": 2500, "to": 2950]],
                        ["text": " !", "offsets": ["from": 2950, "to": 3000]],
                        ["text": "[_TT_100]", "offsets": ["from": 3000, "to": 3500]],
                    ],
                ],
                // Case B: tokens present but all timestamps collapsed (0..0) -> deterministic proportional fallback
                [
                    "offsets": ["from": 4000, "to": 6000],
                    "text": "Open gate five",
                    "tokens": [
                        ["text": " Open", "offsets": ["from": 0, "to": 0]],
                        ["text": " gate", "offsets": ["from": 0, "to": 0]],
                        ["text": " five", "offsets": ["from": 0, "to": 0]],
                    ],
                ],
            ],
        ]
        let data = try JSONSerialization.data(withJSONObject: jsonWithTokens)
        let segments = SpeechCaptioner.whisperCppJSON(data)
        XCTAssertEqual(segments.count, 2)

        let first = segments[0]
        XCTAssertEqual(first.words.map(\.word), ["Lumix", "cinema,", "ready!"])
        XCTAssertEqual(first.start, 1.2, accuracy: 0.001, "Leading silence tightened to first word start")
        XCTAssertEqual(first.end, 3.0, accuracy: 0.001, "Trailing silence tightened to last word end")
        XCTAssertEqual(first.words[0].start, 1.2, accuracy: 0.001)
        XCTAssertEqual(first.words[0].end, 1.7, accuracy: 0.001)
        XCTAssertEqual(first.words[1].end, 2.4, accuracy: 0.001)

        let second = segments[1]
        XCTAssertEqual(second.words.map(\.word), ["Open", "gate", "five"])
        XCTAssertEqual(second.words.first?.start ?? -1, 4.0, accuracy: 0.001)
        XCTAssertEqual(second.words.last?.end ?? -1, 6.0, accuracy: 0.001)
        for i in 1..<second.words.count {
            XCTAssertGreaterThan(second.words[i].end, second.words[i].start)
            XCTAssertGreaterThanOrEqual(second.words[i].start, second.words[i - 1].end - 1e-6)
        }

        // Kinetic Caption active-word sync & texture differentiation
        let captions = CaptionText.captions(from: segments)
        XCTAssertEqual(captions.count, 2)
        let cap = captions[0]
        XCTAssertEqual(KineticCaptionRenderer.activeWordIndex(in: cap, at: 1.4), 0)
        XCTAssertEqual(KineticCaptionRenderer.activeWordIndex(in: cap, at: 2.0), 1)
        XCTAssertEqual(KineticCaptionRenderer.activeWordIndex(in: cap, at: 2.7), 2)

        let renderer = try MetalFrameRenderer()
        let compositor = OverlayCompositor(device: renderer.device)
        let kineticItem = OverlayItem(
            id: 303, trackIndex: 2, start: cap.start, duration: cap.end - cap.start,
            content: .kineticCaption(KineticCaptionSpec(item: cap))
        )
        var k1 = RenderParameters()
        compositor.compose(items: [kineticItem], at: 1.4, pictureAspect: 16.0 / 9.0, into: &k1)
        var k2 = RenderParameters()
        compositor.compose(items: [kineticItem], at: 2.7, pictureAspect: 16.0 / 9.0, into: &k2)
        XCTAssertEqual(k1.overlays.count, 1)
        XCTAssertEqual(k2.overlays.count, 1)
        XCTAssertNotEqual(
            textureBytes(k1.overlays[0].texture),
            textureBytes(k2.overlays[0].texture),
            "Active word highlight must change rendered caption pixels as playhead advances"
        )
    }
}
