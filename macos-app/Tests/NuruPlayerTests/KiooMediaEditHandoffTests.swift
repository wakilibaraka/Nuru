// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice N2 tests: Kioo MediaEditMeta + NuruTakeRecord contract (LAN POST,
// Photo Studio mapping, and DirectorExport FCPXML/SRT cues).

import CoreGraphics
import Foundation
import NuruCore
import NuruPlayer
import XCTest

final class KiooMediaEditHandoffTests: XCTestCase {
    private func fixtureURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("core-rs/tests/data/kioo_media_edit_session.json")
    }

    private func sendHTTP(
        method: String,
        url: URL,
        token: String?,
        body: Data? = nil
    ) async throws -> (status: Int, data: Data) {
        var req = URLRequest(url: url)
        req.httpMethod = method
        if let token { req.setValue(token, forHTTPHeaderField: "X-Nuru-Token") }
        if let body {
            req.httpBody = body
            req.setValue("application/json", forHTTPHeaderField: "Content-Type")
        }
        let (data, response) = try await URLSession.shared.data(for: req)
        let http = try XCTUnwrap(response as? HTTPURLResponse)
        return (http.statusCode, data)
    }

    func testLiveLanPostAcceptsKiooMediaEditMetaAndTakeRecordPayload() async throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-lan-n2-\(UUID().uuidString)")
        let inbox = tmp.appendingPathComponent("Inbox")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        final class Box: @unchecked Sendable {
            var received: KiooSessionLoadResult?
        }
        let box = Box()
        let server = KiooLanServer(
            inboxDir: inbox,
            token: "123456",
            advertiseBonjour: false,
            lutProvider: { [] },
            referencePNGProvider: { $0(nil) }
        )
        let got = expectation(description: "session callback")
        server.onSessionReceived = { loaded in
            box.received = loaded
            got.fulfill()
        }
        try server.start(port: 0)
        defer { server.stop() }

        let body = try Data(contentsOf: fixtureURL())
        let base = "http://127.0.0.1:\(server.port)"
        let res = try await sendHTTP(
            method: "POST",
            url: URL(string: "\(base)/kioo/session")!,
            token: "123456",
            body: body
        )
        XCTAssertEqual(res.status, 200)
        let reply = try XCTUnwrap(JSONSerialization.jsonObject(with: res.data) as? [String: Any])
        XCTAssertEqual(reply["ok"] as? Bool, true)
        XCTAssertEqual(reply["takes"] as? Int, 1)
        XCTAssertEqual(reply["gallery_items"] as? Int, 1)
        XCTAssertEqual(reply["media_edits"] as? Int, 1)
        XCTAssertEqual(reply["recipes"] as? Int, 1)

        await fulfillment(of: [got], timeout: 3.0)
        let session = try XCTUnwrap(box.received).session
        let item = try XCTUnwrap(session.galleryItems.first)
        XCTAssertEqual(item.lookId, "warm400")
        XCTAssertEqual(item.trimInSec, 1.5)
        XCTAssertEqual(item.trimOutSec, 4.0)
        let meta = try XCTUnwrap(item.mediaEditMeta)
        XCTAssertEqual(meta.lookId, "warm400")
        XCTAssertEqual(meta.lookStrength, 0.75, accuracy: 1e-6)
        XCTAssertEqual(meta.adjustParams?.contrast, 12.0)
        XCTAssertEqual(meta.adjustParams?.brightness, -8.0)
        XCTAssertEqual(meta.filmEffects?.halation, 15.0)
        XCTAssertEqual(meta.filmEffects?.blurKind, "zoom")
        XCTAssertEqual(meta.filmEffects?.dxFile, "S5II_0002.JPG")
        XCTAssertEqual(meta.coverFrameUri, "content://media/external/images/media/42")
        XCTAssertTrue(meta.rawJson?.contains("\"kioo_only\"") == true)
        XCTAssertEqual(session.mediaEdits.count, 1)
        XCTAssertEqual(session.mediaEdits.first?.fileName, "S5II_0003.JPG")
        XCTAssertEqual(session.mediaEdits.first?.meta.lookId, "gold200")

        let take = try XCTUnwrap(session.takes.first)
        XCTAssertEqual(take.rating, "circle")
        XCTAssertEqual(take.notes, "Hero opening")
        XCTAssertEqual(take.endedAt, "2026-12-31T08:00:08Z")
        XCTAssertEqual(take.slateMarkersMs, [420])
        XCTAssertEqual(take.takeMarkers.count, 3)
        XCTAssertEqual(take.takeMarkers[0].kind, "recStart")
        XCTAssertEqual(take.takeMarkers[1].slate, "S01A-T02")
        XCTAssertEqual(take.settingMarkers.count, 2)
        XCTAssertEqual(take.settingMarkers[0].offsetMs, 1500)
        XCTAssertEqual(take.settingMarkers[0].field, "iso")
        XCTAssertEqual(take.settingMarkers[0].prev, "400")
        XCTAssertEqual(take.settingMarkers[0].next, "640")
        XCTAssertTrue(take.settingMarkers[1].baseline)
        XCTAssertEqual(take.voiceoverCue, "VO_LATER: Mention the 35mm lens")
    }

    func testKiooMediaEditMapsIntoPhotoStudioAndPreservesRawJSON() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n2-ingest-\(UUID().uuidString)")
        let mediaDir = tmp.appendingPathComponent("Shoot")
        try fm.createDirectory(at: mediaDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let photoURL = mediaDir.appendingPathComponent("S5II_0001.JPG")
        let overlayURL = mediaDir.appendingPathComponent("S5II_0002.JPG")
        try Data("photo".utf8).write(to: photoURL)
        try Data("overlay".utf8).write(to: overlayURL)
        let sessionURL = mediaDir.appendingPathComponent("kioo_session_v1.json")
        try fm.copyItem(at: fixtureURL(), to: sessionURL)

        let cubeURL = tmp.appendingPathComponent("Kioo_WARM400.cube")
        try Data("TITLE \"warm\"\nLUT_3D_SIZE 2\n".utf8).write(to: cubeURL)
        let lutEntries = [LutEntry(id: "Kioo_WARM400.cube", name: "warm400", category: "Kioo", url: cubeURL)]

        let session = try NuruCore.parseKiooSession(path: sessionURL.path)
        let loaded = KiooSessionLoadResult(sessionURL: sessionURL, mediaDir: mediaDir, session: session)
        let store = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let report = KiooGalleryIngester.ingest(
            result: loaded,
            tagStore: nil,
            photoStore: store,
            lutEntries: lutEntries
        )
        XCTAssertEqual(report.photosIngested, 1)
        XCTAssertEqual(report.withMediaEditMeta, 1)
        XCTAssertEqual(report.withFilmEffects, 1)
        XCTAssertEqual(report.photoItems.first?.mediaEditMetaJSON?.contains("\"kioo_only\"") == true, true)

        let recipe = store.recipe(for: photoURL)
        XCTAssertEqual(recipe.grade.contrast, 12, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.temperature, 6, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.tint, 2, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.saturation, -4, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.hue, 8, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.exposure, -0.24, accuracy: 1e-4)
        XCTAssertEqual(recipe.grade.lutStrength, 0.75, accuracy: 1e-4)
        XCTAssertEqual(recipe.lutPath, cubeURL.path)
        XCTAssertEqual(recipe.trimInSec, 1.5)
        XCTAssertEqual(recipe.trimOutSec, 4.0)
        XCTAssertEqual(recipe.doubleExposurePath, overlayURL.path)
        XCTAssertEqual(recipe.doubleExposureOpacity, 0.35, accuracy: 1e-4)
        // Kioo-only fields survive verbatim for a lossless round-trip.
        let raw = try XCTUnwrap(recipe.kiooMediaEditJSON)
        XCTAssertTrue(raw.contains("\"kioo_only\":{\"future\":true}"))
        XCTAssertTrue(raw.contains("\"cover_frame_uri\":\"content://media/external/images/media/42\""))
        XCTAssertTrue(raw.contains("\"mask_scope\":\"subject\""))
        let metadata = try XCTUnwrap(store.metadata(for: photoURL))
        XCTAssertTrue(metadata.mediaEditMetaJSON?.contains("\"kioo_only\"") == true)
    }

    // MARK: - Slice N3: rendering parity + MediaEditMeta round-trip

    private func solidImage(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8) -> CGImage {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = r; pixels[i + 1] = g; pixels[i + 2] = b; pixels[i + 3] = 255
        }
        let ctx = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return ctx.makeImage()!
    }

    private func patternImage(width: Int, height: Int, shifted: Bool = false) -> CGImage {
        var pixels = [UInt8](repeating: 255, count: width * height * 4)
        for y in 0..<height {
            for x in 0..<width {
                let i = (y * width + x) * 4
                let rx = x * 180 / max(width - 1, 1)
                let gy = y * 160 / max(height - 1, 1)
                if shifted {
                    pixels[i] = UInt8(210 - rx / 3)
                    pixels[i + 1] = UInt8(70 + gy / 2)
                    pixels[i + 2] = UInt8(120 + rx / 3)
                } else {
                    pixels[i] = UInt8(40 + rx)
                    pixels[i + 1] = UInt8(55 + gy)
                    pixels[i + 2] = UInt8(90 + (x + y) % 80)
                }
                pixels[i + 3] = 255
            }
        }
        let ctx = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        return ctx.makeImage()!
    }

    private func pixel(_ image: CGImage, x: Int, y: Int) -> (r: Int, g: Int, b: Int) {
        var pixels = [UInt8](repeating: 0, count: image.width * image.height * 4)
        let ctx = CGContext(
            data: &pixels, width: image.width, height: image.height, bitsPerComponent: 8,
            bytesPerRow: image.width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.draw(image, in: CGRect(x: 0, y: 0, width: image.width, height: image.height))
        let i = (y * image.width + x) * 4
        return (Int(pixels[i]), Int(pixels[i + 1]), Int(pixels[i + 2]))
    }

    func testKiooLabBrightnessToneCurveAndGradeParity() {
        // Brightness +50 is +0.15 offset, not a 1.5-stop exposure jump.
        XCTAssertEqual(KiooLabCurve.tone(0.5, brightness: 50), 0.65, accuracy: 1e-9)
        XCTAssertEqual(KiooLabCurve.tone(0.0, brightness: 0, contrast: 0, fade: 0), 0.0, accuracy: 1e-9)
        XCTAssertEqual(KiooLabCurve.tone(1.0, brightness: 0, contrast: 0, fade: 0), 1.0, accuracy: 1e-9)
        XCTAssertEqual(KiooLabCurve.tone(0.0, fade: 100), 0.11, accuracy: 1e-9)
        XCTAssertEqual(KiooLabCurve.tone(0.5, fade: 100), 0.555, accuracy: 1e-9)
        XCTAssertEqual(KiooLabCurve.tone(0.25, contrast: 100), 0.1, accuracy: 1e-9)

        let identity = KiooLabCurve.grade(r: 0.3, g: 0.4, b: 0.5, params: KiooLabEditParams())
        XCTAssertEqual(identity.r, 0.3, accuracy: 1e-9)
        XCTAssertEqual(identity.g, 0.4, accuracy: 1e-9)
        XCTAssertEqual(identity.b, 0.5, accuracy: 1e-9)

        let params = KiooLabEditParams(
            contrast: 12, brightness: -8, saturation: -4, hue: 8,
            temperature: 6, tint: 2, fade: 5, grain: 18
        )
        let graded = KiooLabCurve.grade(r: 0.25, g: 0.5, b: 0.75, params: params, clamp: false)
        // White balance + tone + saturation + hue exact reference.
        var r = 0.25 * (1 + 0.20 * 0.06 + 0.06 * 0.02)
        var g = 0.50 * (1 + 0.02 * 0.06 - 0.10 * 0.02)
        var b = 0.75 * (1 - 0.20 * 0.06 + 0.06 * 0.02)
        let lift = 0.05 * 0.22
        let gain = 1 + 0.12 * 0.60
        func tone(_ x: Double) -> Double { lift + (((x - 0.08 * 0.30 - 0.5) * gain) + 0.5) * (1 - lift) }
        r = tone(r); g = tone(g); b = tone(b)
        let luma = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let sat = 1 - 0.04
        r = luma + (r - luma) * sat; g = luma + (g - luma) * sat; b = luma + (b - luma) * sat
        let angle = 8.0 * Double.pi / 180.0
        let y = 0.2126 * r + 0.7152 * g + 0.0722 * b
        let cr = r - y, cb = b - y
        let cr2 = cr * cos(angle) - cb * sin(angle)
        let cb2 = cr * sin(angle) + cb * cos(angle)
        r = y + cr2; b = y + cb2; g = y - (0.2126 / 0.7152) * cr2 - (0.0722 / 0.7152) * cb2
        XCTAssertEqual(graded.r, r, accuracy: 1e-9)
        XCTAssertEqual(graded.g, g, accuracy: 1e-9)
        XCTAssertEqual(graded.b, b, accuracy: 1e-9)
    }

    func testKiooDoubleExposureAllBlendModesAreExactLinearLight() {
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 1, mode: .balance), 0.8, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 1, mode: .additive), 1.0, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 1, mode: .screen), 0.84, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 1, mode: .lighten), 0.8, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 0.5, mode: .balance), 0.5, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 0.5, mode: .additive), 0.6, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 0.5, mode: .screen), 0.52, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.blend(base: 0.2, overlay: 0.8, opacity: 0.5, mode: .lighten), 0.5, accuracy: 1e-6)
        for mode in KiooDoubleExposureBlend.allCases {
            XCTAssertEqual(
                LinearDoubleExposure.sRGBEncodedBlend(base: 0.2, overlay: 0.8, opacity: 0, mode: mode),
                0.2, accuracy: 1e-4
            )
            XCTAssertEqual(
                LinearDoubleExposure.sRGBEncodedBlend(base: 0.2, overlay: 0.8, opacity: 1, mode: .balance),
                0.8, accuracy: 1e-4
            )
        }
        let base = solidImage(width: 8, height: 8, r: 51, g: 102, b: 153)
        let overlay = solidImage(width: 8, height: 8, r: 204, g: 102, b: 51)
        for mode in KiooDoubleExposureBlend.allCases {
            let out = try? XCTUnwrap(LinearDoubleExposure.combine(base: base, overlay: overlay, opacity: 1, blend: mode))
            XCTAssertNotNil(out)
            let c = pixel(out!, x: 4, y: 4)
            let expectedR = Int((LinearDoubleExposure.sRGBEncodedBlend(base: 51.0 / 255, overlay: 204.0 / 255, opacity: 1, mode: mode) * 255).rounded())
            XCTAssertEqual(c.r, expectedR, accuracy: 2, "mode \(mode)")
        }
    }

    func testKiooFilmEffectsRendererBrightnessMaskAndGrain() throws {
        let params = KiooLabEditParams(brightness: 50)
        let raw = solidImage(width: 64, height: 64, r: 128, g: 128, b: 128)
        let fx = KiooFilmEditEffects(maskScope: .subject, maskCenterX: 0.5, maskCenterY: 0.5)
        let out = try XCTUnwrap(KiooFilmEffectsRenderer.render(
            base: raw, original: raw, adjust: params, applyFullAdjust: true, effects: fx
        ))
        let expected = KiooLabCurve.grade(r: 128.0 / 255, g: 128.0 / 255, b: 128.0 / 255, params: params)
        let center = pixel(out, x: 32, y: 32)
        let corner = pixel(out, x: 2, y: 2)
        XCTAssertEqual(Double(center.r) / 255, expected.r, accuracy: 0.02)
        XCTAssertEqual(Double(corner.r), 128, accuracy: 2)

        let bg = KiooFilmEditEffects(maskScope: .background, maskCenterX: 0.5, maskCenterY: 0.5)
        let bgOut = try XCTUnwrap(KiooFilmEffectsRenderer.render(
            base: raw, original: raw, adjust: params, applyFullAdjust: true, effects: bg
        ))
        XCTAssertEqual(Double(pixel(bgOut, x: 32, y: 32).r), 128, accuracy: 2)
        XCTAssertEqual(Double(pixel(bgOut, x: 2, y: 2).r) / 255, expected.r, accuracy: 0.02)

        // Grain is deterministic for the same seed and changes pixels.
        var a = [UInt8](repeating: 128, count: 64 * 64 * 4)
        var b = a
        KiooFilmGrain.apply(to: &a, width: 64, height: 64, grainAmount: 60, seed: 1337)
        KiooFilmGrain.apply(to: &b, width: 64, height: 64, grainAmount: 60, seed: 1337)
        XCTAssertEqual(a, b)
        XCTAssertNotEqual(a, [UInt8](repeating: 128, count: 64 * 64 * 4))
        XCTAssertEqual(KiooFilmGrain.count(width: 64, height: 64, grainAmount: 50), 123)
    }

    func testKiooFilmEffectsRendererStackRunsBloomRelightBlurAndDX() throws {
        let raw = solidImage(width: 32, height: 32, r: 90, g: 100, b: 110)
        let overlay = solidImage(width: 32, height: 32, r: 200, g: 150, b: 100)
        var fx = KiooFilmEditEffects(blurKind: .zoom, blurAmount: 40)
        fx.relight = 35
        fx.glow = 25
        fx.halation = 20
        let out = try XCTUnwrap(KiooFilmEffectsRenderer.render(
            base: raw, original: raw, adjust: nil, effects: fx,
            doubleExposureOverlay: overlay, doubleExposureOpacity: 0.5,
            doubleExposureBlend: .screen, maxDots: 1600
        ))
        XCTAssertEqual(out.width, 32)
        XCTAssertEqual(out.height, 32)
        let center = pixel(out, x: 16, y: 16)
        XCTAssertTrue(center.r != 90 || center.g != 100 || center.b != 110)

        var motion = KiooFilmEditEffects(blurKind: .motion, blurAmount: 40)
        motion.relight = -30
        let motionOut = try XCTUnwrap(KiooFilmEffectsRenderer.render(
            base: raw, original: raw, adjust: nil, effects: motion
        ))
        XCTAssertEqual(motionOut.width, 32)
        XCTAssertLessThan(pixel(motionOut, x: 2, y: 2).r, 90)
    }

    func testPhotoStudioRendererAppliesFullKiooFixtureAndRoundTripsJSON() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n3-e2e-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let baseURL = tmp.appendingPathComponent("S5II_0001.JPG")
        let overlayURL = tmp.appendingPathComponent("S5II_0002.JPG")
        let baseImage = patternImage(width: 96, height: 64)
        let overlayImage = patternImage(width: 96, height: 64, shifted: true)
        XCTAssertTrue(PhotoStudioExport.write(baseImage, to: baseURL, format: .jpeg, quality: 0.95))
        XCTAssertTrue(PhotoStudioExport.write(overlayImage, to: overlayURL, format: .jpeg, quality: 0.95))

        let session = try NuruCore.parseKiooSession(path: fixtureURL().path)
        let loaded = KiooSessionLoadResult(sessionURL: fixtureURL(), mediaDir: tmp, session: session)
        let store = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let report = KiooGalleryIngester.ingest(result: loaded, tagStore: nil, photoStore: store)
        XCTAssertEqual(report.photosIngested, 1)
        XCTAssertEqual(report.withFilmEffects, 1)

        let recipe = store.recipe(for: baseURL)
        XCTAssertEqual(recipe.useKiooBrightnessCurve, true)
        XCTAssertEqual(recipe.kiooAdjust?.brightness ?? 0, -8, accuracy: 1e-6)
        XCTAssertEqual(recipe.kiooAdjust?.fade ?? 0, 5, accuracy: 1e-6)
        XCTAssertEqual(recipe.kiooAdjust?.grain ?? 0, 18, accuracy: 1e-6)
        let fx = try XCTUnwrap(recipe.kiooFilmEffects)
        XCTAssertEqual(fx.grain, 22, accuracy: 1e-6)
        XCTAssertEqual(fx.halation, 15, accuracy: 1e-6)
        XCTAssertEqual(fx.glow, 9, accuracy: 1e-6)
        XCTAssertEqual(fx.relight, 20, accuracy: 1e-6)
        XCTAssertEqual(fx.blurKind, .zoom)
        XCTAssertEqual(fx.blurAmount, 20, accuracy: 1e-6)
        XCTAssertEqual(fx.maskScope, .subject)
        XCTAssertEqual(fx.maskCenterX, 0.4, accuracy: 1e-6)
        XCTAssertEqual(fx.maskCenterY, 0.6, accuracy: 1e-6)
        XCTAssertEqual(fx.doubleExposureBlend, .screen)
        XCTAssertEqual(fx.doubleExposureOpacity, 35, accuracy: 1e-6)
        XCTAssertEqual(fx.doubleExposureFileName, "S5II_0002.JPG")
        XCTAssertEqual(recipe.doubleExposurePath, overlayURL.path)
        XCTAssertEqual(recipe.doubleExposureOpacity, 0.35, accuracy: 1e-6)
        XCTAssertEqual(recipe.effectiveDoubleExposureBlend, .screen)

        guard let metal = try? MetalFrameRenderer() else {
            throw XCTSkip("Metal device unavailable in this test host")
        }
        let renderer = PhotoStudioRenderer(renderer: metal)
        let rendered = try XCTUnwrap(renderer.render(url: baseURL, recipe: recipe, maxDimension: 96))
        let raw = try XCTUnwrap(renderer.renderRaw(url: baseURL, recipe: recipe, maxDimension: 96))
        XCTAssertEqual(rendered.width, 96)
        XCTAssertEqual(rendered.height, 64)

        // Subject mask keeps the corner raw and edits inside the oval.
        let maskedCorner = pixel(rendered, x: 1, y: 1)
        let rawCorner = pixel(raw, x: 1, y: 1)
        XCTAssertEqual(maskedCorner.r, rawCorner.r, accuracy: 2)
        XCTAssertEqual(maskedCorner.g, rawCorner.g, accuracy: 2)
        XCTAssertEqual(maskedCorner.b, rawCorner.b, accuracy: 2)
        let editedCenter = pixel(rendered, x: 38, y: 38)
        let rawCenter = pixel(raw, x: 38, y: 38)
        XCTAssertTrue(
            abs(editedCenter.r - rawCenter.r) + abs(editedCenter.g - rawCenter.g)
                + abs(editedCenter.b - rawCenter.b) > 10,
            "fixture effects must change the masked subject pixels"
        )

        let merged = try XCTUnwrap(KiooMediaEditRoundTrip.mergedJSON(
            preservedJSON: recipe.kiooMediaEditJSON, recipe: recipe
        ))
        let json = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(merged.utf8)) as? [String: Any])
        XCTAssertEqual((json["kioo_only"] as? [String: Any])?["future"] as? Bool, true)
        XCTAssertEqual(json["cover_frame_uri"] as? String, "content://media/external/images/media/42")
        let outFx = try XCTUnwrap(json["film_effects"] as? [String: Any])
        XCTAssertEqual((outFx["grain"] as? NSNumber)?.doubleValue ?? 0, 22, accuracy: 1e-6)
        XCTAssertEqual((outFx["halation"] as? NSNumber)?.doubleValue ?? 0, 15, accuracy: 1e-6)
        XCTAssertEqual((outFx["glow"] as? NSNumber)?.doubleValue ?? 0, 9, accuracy: 1e-6)
        XCTAssertEqual((outFx["relight"] as? NSNumber)?.doubleValue ?? 0, 20, accuracy: 1e-6)
        XCTAssertEqual(outFx["blur_kind"] as? String, "zoom")
        XCTAssertEqual((outFx["blur_amount"] as? NSNumber)?.doubleValue ?? 0, 20, accuracy: 1e-6)
        XCTAssertEqual(outFx["mask_scope"] as? String, "subject")
        XCTAssertEqual((outFx["mask_cx"] as? NSNumber)?.doubleValue ?? 0, 0.4, accuracy: 1e-6)
        XCTAssertEqual((outFx["mask_cy"] as? NSNumber)?.doubleValue ?? 0, 0.6, accuracy: 1e-6)
        XCTAssertEqual(outFx["dx_blend"] as? String, "screen")
        XCTAssertEqual((outFx["dx_opacity"] as? NSNumber)?.doubleValue ?? 0, 35, accuracy: 1e-6)
        XCTAssertEqual(outFx["dx_file"] as? String, "S5II_0002.JPG")
        let outAdjust = try XCTUnwrap(json["adjust_params"] as? [String: Any])
        XCTAssertEqual((outAdjust["brightness"] as? NSNumber)?.doubleValue ?? 0, -8, accuracy: 1e-4)
        XCTAssertEqual((outAdjust["fade"] as? NSNumber)?.doubleValue ?? 0, 5, accuracy: 1e-6)
        XCTAssertEqual((outAdjust["grain"] as? NSNumber)?.doubleValue ?? 0, 18, accuracy: 1e-6)
    }

    func testKiooMediaEditRoundTripPreservesKiooOnlyFieldsAndUpdatesFX() throws {
        let session = try NuruCore.parseKiooSession(path: fixtureURL().path)
        let meta = try XCTUnwrap(session.galleryItems.first?.mediaEditMeta)
        var recipe = PhotoRecipe()
        KiooMediaEditMapper.apply(meta, to: &recipe, mediaDir: fixtureURL().deletingLastPathComponent())

        // Preserve unknown nested keys as well as top-level kioo_only.
        var raw = try XCTUnwrap(try JSONSerialization.jsonObject(with: Data(try XCTUnwrap(meta.rawJson).utf8)) as? [String: Any])
        var rawFx = raw["film_effects"] as? [String: Any] ?? [:]
        rawFx["future_fx"] = "keep"
        raw["film_effects"] = rawFx
        var rawAdjust = raw["adjust_params"] as? [String: Any] ?? [:]
        rawAdjust["future_adj"] = true
        raw["adjust_params"] = rawAdjust
        recipe.kiooMediaEditJSON = String(data: try JSONSerialization.data(withJSONObject: raw), encoding: .utf8)

        recipe.grade.exposure = 0.3
        recipe.kiooAdjust?.fade = 12
        recipe.kiooAdjust?.grain = 30
        recipe.kiooFilmEffects?.halation = 44
        recipe.kiooFilmEffects?.maskScope = .background
        recipe.kiooFilmEffects?.maskCenterX = 0.2
        recipe.doubleExposureBlend = .lighten
        recipe.doubleExposureOpacity = 0.7
        recipe.doubleExposurePath = "/tmp/overlay.png"

        let merged = try XCTUnwrap(KiooMediaEditRoundTrip.mergedJSON(
            preservedJSON: recipe.kiooMediaEditJSON, recipe: recipe, updatedAtMs: 1700000009999
        ))
        let obj = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(merged.utf8)) as? [String: Any])
        XCTAssertEqual((obj["kioo_only"] as? [String: Any])?["future"] as? Bool, true)
        XCTAssertEqual(obj["cover_frame_uri"] as? String, "content://media/external/images/media/42")
        XCTAssertEqual((obj["updated_at_ms"] as? NSNumber)?.int64Value, 1700000009999)
        XCTAssertEqual(obj["look_id"] as? String, "warm400")
        XCTAssertEqual((obj["look_strength"] as? NSNumber)?.doubleValue ?? 0, 0.75, accuracy: 1e-6)
        XCTAssertEqual((obj["trim_in_sec"] as? NSNumber)?.doubleValue ?? 0, 1.5, accuracy: 1e-6)

        let adjust = try XCTUnwrap(obj["adjust_params"] as? [String: Any])
        XCTAssertEqual((adjust["brightness"] as? NSNumber)?.doubleValue ?? 0, 10, accuracy: 1e-4)
        XCTAssertEqual((adjust["fade"] as? NSNumber)?.doubleValue ?? 0, 12, accuracy: 1e-6)
        XCTAssertEqual((adjust["grain"] as? NSNumber)?.doubleValue ?? 0, 30, accuracy: 1e-6)
        XCTAssertEqual(adjust["future_adj"] as? Bool, true)

        let fx = try XCTUnwrap(obj["film_effects"] as? [String: Any])
        XCTAssertEqual((fx["halation"] as? NSNumber)?.doubleValue ?? 0, 44, accuracy: 1e-6)
        XCTAssertEqual(fx["mask_scope"] as? String, "background")
        XCTAssertEqual((fx["mask_cx"] as? NSNumber)?.doubleValue ?? 0, 0.2, accuracy: 1e-6)
        XCTAssertEqual(fx["dx_blend"] as? String, "lighten")
        XCTAssertEqual((fx["dx_opacity"] as? NSNumber)?.doubleValue ?? 0, 70, accuracy: 1e-6)
        XCTAssertEqual(fx["dx_file"] as? String, "overlay.png")
        XCTAssertEqual(fx["future_fx"] as? String, "keep")
    }

    func testPhotoStudioKiooSyncExportWritesMediaEditMetaBackPreservingRaw() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n3-sync-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let photoURL = tmp.appendingPathComponent("S5II_0001.JPG")
        let sessionURL = tmp.appendingPathComponent("kioo_session_v1.json")
        let fixtureObject = try JSONSerialization.jsonObject(with: Data(contentsOf: fixtureURL())) as! [String: Any]
        let gallery = fixtureObject["gallery_items"] as! [[String: Any]]
        let recipeJSON = gallery[0]["look_recipe"] as! String
        let existingSession: [String: Any] = [
            "schema": "kioo_session_v1",
            "takes": [["id": "keep-take"]],
            "gallery_items": [["file_name": "S5II_0001.JPG", "look_recipe": recipeJSON]],
            "shoot_catalog": ["schema": "kioo_shoot_catalog_v1", "media_edits": [:]],
        ]
        try JSONSerialization.data(withJSONObject: existingSession).write(to: sessionURL)

        let store = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let item = PhotoItem(
            url: photoURL, name: "S5II_0001.JPG", width: 10, height: 10, fileSize: 1, rating: .circle
        )
        var recipe = PhotoRecipe()
        recipe.kiooMediaEditJSON = recipeJSON
        recipe.kiooAdjust = KiooLabEditParams(brightness: -8, fade: 9)
        recipe.kiooFilmEffects = KiooFilmEditEffects(halation: 33, maskScope: .subject)
        recipe.doubleExposureBlend = .additive
        recipe.doubleExposureOpacity = 0.5
        recipe.doubleExposurePath = "/tmp/S5II_0002.JPG"
        store.setRecipe(recipe, for: photoURL)

        _ = try PhotoStudioKiooSync.export(items: [item], store: store, to: sessionURL)
        let root = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(contentsOf: sessionURL)) as? [String: Any])
        XCTAssertEqual((root["takes"] as? [[String: Any]])?.first?["id"] as? String, "keep-take")
        let catalog = try XCTUnwrap(root["shoot_catalog"] as? [String: Any])
        let mediaEdits = try XCTUnwrap(catalog["media_edits"] as? [String: Any])
        let entry = try XCTUnwrap(mediaEdits["S5II_0001.JPG"] as? [String: Any])
        XCTAssertEqual((entry["kioo_only"] as? [String: Any])?["future"] as? Bool, true)
        XCTAssertEqual(entry["look_id"] as? String, "warm400")
        let fx = try XCTUnwrap(entry["film_effects"] as? [String: Any])
        XCTAssertEqual((fx["halation"] as? NSNumber)?.doubleValue ?? 0, 33, accuracy: 1e-6)
        XCTAssertEqual(fx["dx_blend"] as? String, "additive")
        XCTAssertEqual((fx["dx_opacity"] as? NSNumber)?.doubleValue ?? 0, 50, accuracy: 1e-6)

        let updatedGallery = try XCTUnwrap(root["gallery_items"] as? [[String: Any]])
        let lookRecipe = try XCTUnwrap(updatedGallery.first?["look_recipe"] as? String)
        let lookObj = try XCTUnwrap(JSONSerialization.jsonObject(with: Data(lookRecipe.utf8)) as? [String: Any])
        XCTAssertEqual((lookObj["kioo_only"] as? [String: Any])?["future"] as? Bool, true)
        XCTAssertEqual((lookObj["cover_frame_uri"] as? String), "content://media/external/images/media/42")
        let lookFx = try XCTUnwrap(lookObj["film_effects"] as? [String: Any])
        XCTAssertEqual((lookFx["halation"] as? NSNumber)?.doubleValue ?? 0, 33, accuracy: 1e-6)
    }

    func testDirectorExportProjectsNuruTakeRecordCuesAndRatings() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-n2-director-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let clipURL = tmp.appendingPathComponent("S5II_0001.JPG")
        try Data("clip".utf8).write(to: clipURL)
        let session = try NuruCore.parseKiooSession(path: fixtureURL().path)
        let project = NuruCore.createProject(name: session.sessionName)
        _ = try project.addClip(spec: ClipSpec(
            path: clipURL.path,
            track: .video,
            at: 0,
            duration: 8.0,
            hasVideo: true,
            hasAudio: true,
            srcWidth: 1920,
            srcHeight: 1080,
            srcDuration: 8.0
        ))
        let timeline = project.timeline()
        let bookmarks = project.bookmarks()

        let xml = DirectorExport.buildFcpxml(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session,
            projectName: session.sessionName
        )
        for needle in [
            "<fcpxml version=\"1.10\">",
            "Scene 1 - T2 · CIRCLE",
            "Note: Hero opening",
            "REC Start",
            "Slate: S01A-T02",
            "REC Stop",
            "iso 400 → 640",
            "aperture: f/2.8",
            "[VO_LATER]",
        ] {
            XCTAssertTrue(xml.contains(needle), "FCPXML missing \(needle)")
        }

        let (srt, cueCount) = DirectorExport.buildCueSrt(
            timeline: timeline,
            bookmarks: bookmarks,
            session: session
        )
        XCTAssertEqual(cueCount, 1)
        for needle in [
            "Scene 1 - T2 · CIRCLE",
            "Note: Hero opening",
            "REC Start",
            "Slate: S01A-T02",
            "iso 400 → 640",
            "[VO_LATER]",
        ] {
            XCTAssertTrue(srt.contains(needle), "SRT missing \(needle)")
        }
    }
}
