// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.2 tests: Kioo gallery/proxy/TZ/GPS bulk ingest, proxy -> S5II relink,
// zero-watermark export guard, and pinned film looks persistence.

import AVFoundation
import CoreGraphics
import CoreVideo
import Foundation
import ImageIO
import NuruCore
import NuruPlayer
import XCTest

final class KiooGalleryIngestTests: XCTestCase {
    private func makeSolidPNG(url: URL, r: UInt8, g: UInt8, b: UInt8, width: Int = 64, height: Int = 64) throws {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = r
            pixels[i + 1] = g
            pixels[i + 2] = b
            pixels[i + 3] = 255
        }
        let img = pixels.withUnsafeMutableBytes { buf -> CGImage? in
            guard let ctx = CGContext(
                data: buf.baseAddress, width: width, height: height, bitsPerComponent: 8,
                bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
                bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
            ) else { return nil }
            return ctx.makeImage()
        }
        let cg = try XCTUnwrap(img)
        XCTAssertTrue(PhotoStudioExport.write(cg, to: url, format: .png))
    }

    private func makeSolidMOV(url: URL, r: UInt8, g: UInt8, b: UInt8, width: Int = 128, height: Int = 72) throws {
        let writer = try AVAssetWriter(outputURL: url, fileType: .mov)
        let settings: [String: Any] = [
            AVVideoCodecKey: AVVideoCodecType.h264,
            AVVideoWidthKey: width,
            AVVideoHeightKey: height,
        ]
        let input = AVAssetWriterInput(mediaType: .video, outputSettings: settings)
        let attrs: [String: Any] = [
            kCVPixelBufferPixelFormatTypeKey as String: Int(kCVPixelFormatType_32BGRA),
            kCVPixelBufferWidthKey as String: width,
            kCVPixelBufferHeightKey as String: height,
            kCVPixelBufferIOSurfacePropertiesKey as String: [:] as [String: Any],
        ]
        let adaptor = AVAssetWriterInputPixelBufferAdaptor(assetWriterInput: input, sourcePixelBufferAttributes: attrs)
        writer.add(input)
        XCTAssertTrue(writer.startWriting())
        writer.startSession(atSourceTime: .zero)

        for frameIdx in 0..<6 {
            var pb: CVPixelBuffer?
            CVPixelBufferCreate(kCFAllocatorDefault, width, height, kCVPixelFormatType_32BGRA, attrs as CFDictionary, &pb)
            let buffer = try XCTUnwrap(pb)
            CVPixelBufferLockBaseAddress(buffer, [])
            let stride = CVPixelBufferGetBytesPerRow(buffer)
            let base = CVPixelBufferGetBaseAddress(buffer)!.assumingMemoryBound(to: UInt8.self)
            for y in 0..<height {
                for x in 0..<width {
                    let off = y * stride + x * 4
                    base[off] = b
                    base[off + 1] = g
                    base[off + 2] = r
                    base[off + 3] = 255
                }
            }
            CVPixelBufferUnlockBaseAddress(buffer, [])
            while !input.isReadyForMoreMediaData { Thread.sleep(forTimeInterval: 0.002) }
            XCTAssertTrue(adaptor.append(buffer, withPresentationTime: CMTime(value: CMTimeValue(frameIdx), timescale: 25)))
        }
        input.markAsFinished()
        let sem = DispatchSemaphore(value: 0)
        writer.finishWriting { sem.signal() }
        sem.wait()
        XCTAssertEqual(writer.status, .completed)
    }

    private func sampleRGBA(_ cg: CGImage, x: Int, y: Int) throws -> (r: UInt8, g: UInt8, b: UInt8) {
        var px = [UInt8](repeating: 0, count: 4)
        let ctx = try XCTUnwrap(CGContext(
            data: &px, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ))
        ctx.draw(cg, in: CGRect(x: -x, y: -(cg.height - 1 - y), width: cg.width, height: cg.height))
        return (px[0], px[1], px[2])
    }

    // MARK: - 1. Bulk Gallery + Proxy + TZ + GPS Ingest & Relink

    func testBulkGalleryIngestAndProxyRelinkPreservesMetadata() throws {
        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-gallery-ingest-\(UUID().uuidString)")
        let proxiesDir = tmp.appendingPathComponent("Proxies")
        let originalsDir = tmp.appendingPathComponent("Originals")
        let lutDir = tmp.appendingPathComponent("LUTs/Film")
        try fm.createDirectory(at: proxiesDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: originalsDir, withIntermediateDirectories: true)
        try fm.createDirectory(at: lutDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        let proxyPhoto = proxiesDir.appendingPathComponent("KIOO_P1010501_PXY.png")
        let origPhoto = originalsDir.appendingPathComponent("P1010501.JPG")
        let proxyVideo = proxiesDir.appendingPathComponent("KIOO_P1010502_PXY.mov")
        let origVideo = originalsDir.appendingPathComponent("P1010502.MP4")
        let lutURL = lutDir.appendingPathComponent("Kodak Gold 200.cube")
        try makeSolidPNG(url: proxyPhoto, r: 40, g: 80, b: 120)
        try makeSolidPNG(url: origPhoto, r: 50, g: 90, b: 130, width: 120, height: 80)
        try makeSolidMOV(url: proxyVideo, r: 30, g: 120, b: 50)
        try makeSolidMOV(url: origVideo, r: 30, g: 120, b: 50)
        try Data("LUT_3D_SIZE 2\n0 0 0\n1 0 0\n0 1 0\n1 1 0\n0 0 1\n1 0 1\n0 1 1\n1 1 1\n".utf8).write(to: lutURL)

        let sessionURL = tmp.appendingPathComponent("kioo_session_v1.json")
        let sessionJSON = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Kilifi Golden Hour",
          "exported_at": "2026-12-29T17:30:00+03:00",
          "captured_tz_offset": "+03:00",
          "location": { "lat": -3.6305, "lon": 39.8499, "place_label": "Kilifi Creek", "accuracy_m": 12.0 },
          "delivery_aspect": "3:2",
          "takes": [],
          "look_recipes": [
            { "name": "GOLD200", "cube_file": "Kodak Gold 200.cube", "lut_name": "Kodak Gold 200" }
          ],
          "gallery_items": [
            {
              "file_name": "P1010501.JPG",
              "relative_path": "Photos/P1010501.JPG",
              "proxy_path": "Proxies/KIOO_P1010501_PXY.png",
              "media_type": "photo",
              "captured_at": "2026-12-29T17:15:00",
              "captured_tz_offset": "+03:00",
              "location": { "lat": -3.6310, "lon": 39.8501, "place_label": "Bofa Beach", "accuracy_m": 8.0 },
              "rating": "circle",
              "color_tag": 1,
              "custom_label": "Hero Portrait",
              "look_recipe": "GOLD200",
              "voice_note_file": "VO_P1010501.wav",
              "voice_studio_preset": "warm_documentary"
            },
            {
              "file_name": "KIOO_P1010502_PXY.mov",
              "relative_path": "Videos/P1010502.MP4",
              "proxy_path": "Proxies/KIOO_P1010502_PXY.mov",
              "media_type": "video",
              "captured_at": "2026-12-29T17:20:00+03:00",
              "rating": "keep",
              "color_tag": "amber",
              "custom_label": "Dhow Sail"
            }
          ]
        }
        """
        try Data(sessionJSON.utf8).write(to: sessionURL)

        let loaded = try KiooSessionLoader.load(from: sessionURL)
        XCTAssertEqual(loaded.session.galleryItems.count, 2)
        XCTAssertEqual(loaded.session.capturedTzOffset, "+03:00")
        XCTAssertEqual(loaded.session.location?.placeLabel, "Kilifi Creek")

        let tagStore = MediaTagStore(url: tmp.appendingPathComponent("tags.json"))
        let photoStore = PhotoStore(url: tmp.appendingPathComponent("photo-studio.json"))
        let luts = [LutEntry(id: "Film/Kodak Gold 200.cube", name: "Kodak Gold 200", category: "Film", url: lutURL)]

        let ingestReport = KiooGalleryIngester.ingest(
            result: loaded,
            tagStore: tagStore,
            photoStore: photoStore,
            lutEntries: luts
        )
        XCTAssertEqual(ingestReport.totalItems, 2)
        XCTAssertEqual(ingestReport.photosIngested, 1)
        XCTAssertEqual(ingestReport.proxiesIngested, 1)
        XCTAssertEqual(ingestReport.withTimezone, 2)
        XCTAssertEqual(ingestReport.withLocation, 2)
        XCTAssertEqual(ingestReport.withVoiceNote, 1)
        XCTAssertEqual(ingestReport.withLookRecipe, 1)

        let photoMedia = try XCTUnwrap(ingestReport.mediaItems.first { $0.kind == .photo })
        XCTAssertEqual(photoMedia.url.path, proxyPhoto.standardizedFileURL.path)
        XCTAssertEqual(photoMedia.rating, .circle)
        XCTAssertEqual(photoMedia.colorTag, .teal)
        XCTAssertEqual(photoMedia.customLabel, "Hero Portrait")
        XCTAssertEqual(photoMedia.lookRecipe, "GOLD200")
        XCTAssertEqual(photoMedia.voiceNoteFile, "VO_P1010501.wav")
        XCTAssertEqual(photoMedia.voiceStudioPreset, "warm_documentary")
        XCTAssertEqual(photoMedia.capturedTzOffset, "+03:00")
        XCTAssertEqual(photoMedia.location?.placeLabel, "Bofa Beach")
        XCTAssertNotNil(photoMedia.captureDate)
        // 17:15:00+03:00 == 14:15:00Z
        let expectedEpoch = ISO8601DateFormatter().date(from: "2026-12-29T14:15:00Z")!
        XCTAssertEqual(photoMedia.captureDate!.timeIntervalSince1970, expectedEpoch.timeIntervalSince1970, accuracy: 0.5)

        // PhotoStore received rating + resolved look_recipe LUT + metadata.
        XCTAssertEqual(photoStore.rating(for: proxyPhoto), .circle)
        XCTAssertEqual(photoStore.recipe(for: proxyPhoto).lutPath, lutURL.path)
        XCTAssertEqual(photoStore.metadata(for: proxyPhoto)?.location?.placeLabel, "Bofa Beach")

        // 1-click proxy -> S5II original relink across both photo and video proxies.
        let relinkResult = KiooProxyRelinker.relinkGallery(
            items: ingestReport.mediaItems,
            originalsFolder: originalsDir,
            session: loaded.session,
            tagStore: tagStore,
            photoStore: photoStore
        )
        XCTAssertEqual(relinkResult.report.relinked, 2)
        XCTAssertEqual(relinkResult.report.unmatched, 0)

        let relinkedPhoto = try XCTUnwrap(relinkResult.items.first { $0.kind == .photo })
        XCTAssertEqual(relinkedPhoto.url.path, origPhoto.standardizedFileURL.path)
        XCTAssertEqual(relinkedPhoto.proxyURL?.path, proxyPhoto.standardizedFileURL.path)
        XCTAssertEqual(relinkedPhoto.customLabel, "Hero Portrait")
        XCTAssertEqual(relinkedPhoto.location?.placeLabel, "Bofa Beach")
        XCTAssertEqual(relinkedPhoto.capturedTzOffset, "+03:00")
        XCTAssertEqual(photoStore.rating(for: origPhoto), .circle)
        XCTAssertEqual(tagStore.kiooMetadata(for: origPhoto)?.voiceNoteFile, "VO_P1010501.wav")

        let relinkedVideo = try XCTUnwrap(relinkResult.items.first { $0.kind != .photo })
        XCTAssertEqual(relinkedVideo.url.path, origVideo.standardizedFileURL.path)
        XCTAssertEqual(relinkedVideo.rating, .keep)
        XCTAssertEqual(relinkedVideo.colorTag, .amber)
        XCTAssertEqual(relinkedVideo.location?.placeLabel, "Kilifi Creek")
    }

    // MARK: - 2. Zero-Watermark Guard across PhotoStudio & VideoExporter

    func testZeroWatermarkGuardAcrossPhotoAndVideoExports() throws {
        XCTAssertFalse(PhotoStudioExport.hasDefaultWatermark)
        XCTAssertFalse(ExportRenderSettings().hasDefaultWatermark)
        XCTAssertFalse(PhotoRecipe().borderFrame)
        XCTAssertFalse(PhotoStudioExport.shouldApplyCustomWatermark(nil))
        XCTAssertFalse(PhotoStudioExport.shouldApplyCustomWatermark("   "))
        XCTAssertTrue(PhotoStudioExport.shouldApplyCustomWatermark("© Studio"))

        let fm = FileManager.default
        let tmp = fm.temporaryDirectory.appendingPathComponent("nuru-zero-wm-\(UUID().uuidString)")
        try fm.createDirectory(at: tmp, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: tmp) }

        // Solid blue photo (R=15, G=55, B=210) -> batch PNG + carousel JPEG exports must remain uniform blue.
        let srcPhoto = tmp.appendingPathComponent("solid_blue.png")
        try makeSolidPNG(url: srcPhoto, r: 15, g: 55, b: 210, width: 160, height: 120)

        let store = PhotoStore(url: tmp.appendingPathComponent("store.json"))
        let renderer = PhotoStudioRenderer()
        let batchDir = tmp.appendingPathComponent("Batch")
        let batchOutcome = PhotoStudioExport.exportBatch(
            urls: [srcPhoto], store: store, renderer: renderer, to: batchDir, format: .png
        )
        XCTAssertEqual(batchOutcome.count, 1)
        let exportedPNG = batchDir.appendingPathComponent("solid_blue.png")
        let srcImg = try XCTUnwrap(CGImageSourceCreateWithURL(exportedPNG as CFURL, nil).flatMap {
            CGImageSourceCreateImageAtIndex($0, 0, nil)
        })
        XCTAssertEqual(srcImg.width, 160)
        XCTAssertEqual(srcImg.height, 120)
        for (x, y) in [(4, 4), (155, 4), (4, 115), (155, 115), (80, 60)] {
            let px = try sampleRGBA(srcImg, x: x, y: y)
            XCTAssertLessThan(abs(Int(px.r) - 15), 4)
            XCTAssertLessThan(abs(Int(px.g) - 55), 4)
            XCTAssertLessThan(abs(Int(px.b) - 210), 4)
        }

        let carouselDir = tmp.appendingPathComponent("Carousels")
        let carouselOutcome = PhotoStudioExport.exportCarousels(
            urls: [srcPhoto], store: store, renderer: renderer, to: carouselDir, aspectNames: ["1x1"]
        )
        XCTAssertEqual(carouselOutcome.count, 1)
        let exportedCar = carouselDir.appendingPathComponent("Carousel_1x1/solid_blue.jpg")
        let carImg = try XCTUnwrap(CGImageSourceCreateWithURL(exportedCar as CFURL, nil).flatMap {
            CGImageSourceCreateImageAtIndex($0, 0, nil)
        })
        for (x, y) in [(4, 4), (carImg.width - 5, carImg.height - 5), (carImg.width / 2, carImg.height / 2)] {
            let px = try sampleRGBA(carImg, x: x, y: y)
            XCTAssertLessThan(abs(Int(px.r) - 15), 12)
            XCTAssertLessThan(abs(Int(px.g) - 55), 12)
            XCTAssertLessThan(abs(Int(px.b) - 210), 12)
        }

        // Solid green video (R=20, G=185, B=30) -> VideoExporter H.264 MP4 must remain uniform green (no forced stamp).
        let srcVideo = tmp.appendingPathComponent("solid_green.mov")
        try makeSolidMOV(url: srcVideo, r: 20, g: 185, b: 30, width: 128, height: 72)
        let outVideo = tmp.appendingPathComponent("exported_clean.mp4")
        let clip = TimelineClip(id: 1, url: srcVideo, start: 0, inpoint: 0, duration: 0.24)
        let result = try runExport(ExportRequest(
            clips: [clip],
            codec: .h264MP4,
            settings: ExportRenderSettings(),
            outputURL: outVideo,
            targetWidth: 128,
            targetHeight: 72
        ))
        XCTAssertGreaterThan(result.framesWritten, 0)
        let gen = AVAssetImageGenerator(asset: AVURLAsset(url: outVideo))
        gen.appliesPreferredTrackTransform = true
        let frameCG = try gen.copyCGImage(at: CMTime(seconds: 0.08, preferredTimescale: 600), actualTime: nil)
        for (x, y) in [(6, 6), (120, 6), (6, 65), (120, 65), (64, 36)] {
            let px = try sampleRGBA(frameCG, x: x, y: y)
            XCTAssertLessThan(abs(Int(px.r) - 20), 18)
            XCTAssertLessThan(abs(Int(px.g) - 185), 18)
            XCTAssertLessThan(abs(Int(px.b) - 30), 18)
        }
    }

    // MARK: - 3. Pinned Film Looks (Seed-Once & Unpin Persistence)

    func testPinnedFilmLooksSeedsOnceAndRespectsExplicitUnpinAll() throws {
        let suiteName = "baraka.nuru.test.pinnedLuts.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defaults.removePersistentDomain(forName: suiteName)
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let entries = [
            LutEntry(id: "Film/Warm 200.cube", name: "Warm 200", category: "Film", url: URL(fileURLWithPath: "/tmp/Warm 200.cube")),
            LutEntry(id: "Film/warm400.cube", name: "warm400", category: "Film", url: URL(fileURLWithPath: "/tmp/warm400.cube")),
            LutEntry(id: "Film/Kodak Gold 200.cube", name: "Kodak Gold 200", category: "Film", url: URL(fileURLWithPath: "/tmp/Kodak Gold 200.cube")),
            LutEntry(id: "Film/gold200.cube", name: "gold200", category: "Film", url: URL(fileURLWithPath: "/tmp/gold200.cube")),
            LutEntry(id: "Film/Classic Chrome.cube", name: "Classic Chrome", category: "Film", url: URL(fileURLWithPath: "/tmp/Classic Chrome.cube")),
            LutEntry(id: "Film/Kilifi Faded.cube", name: "Kilifi Faded", category: "Film", url: URL(fileURLWithPath: "/tmp/Kilifi Faded.cube")),
            LutEntry(id: "Film/Fold.cube", name: "Fold", category: "Film", url: URL(fileURLWithPath: "/tmp/Fold.cube")),
            LutEntry(id: "Tech/VLog_to_V709.cube", name: "VLog_to_V709", category: "Tech", url: URL(fileURLWithPath: "/tmp/VLog_to_V709.cube")),
            LutEntry(id: "Cine/Teal Orange.cube", name: "Teal Orange", category: "Cine", url: URL(fileURLWithPath: "/tmp/Teal Orange.cube")),
        ]

        let initialGroups = LutLibrary.groupedWithPinned(entries, defaults: defaults)
        XCTAssertEqual(initialGroups.first?.category, "Pinned")
        XCTAssertTrue(defaults.bool(forKey: LutLibrary.pinnedLutsSeededKey))
        let pinnedNames = Set(initialGroups.first?.entries.map(\.name) ?? [])
        XCTAssertTrue(pinnedNames.contains("Warm 200"))
        XCTAssertTrue(pinnedNames.contains("warm400"))
        XCTAssertTrue(pinnedNames.contains("Kodak Gold 200"))
        XCTAssertTrue(pinnedNames.contains("gold200"))
        XCTAssertTrue(pinnedNames.contains("Classic Chrome"))
        XCTAssertTrue(pinnedNames.contains("Kilifi Faded"))
        XCTAssertTrue(pinnedNames.contains("Fold"))
        XCTAssertFalse(pinnedNames.contains("VLog_to_V709"))
        XCTAssertFalse(pinnedNames.contains("Teal Orange"))

        // Explicit unpin-all must NOT be overridden on next scan/load.
        for entry in initialGroups.first?.entries ?? [] {
            LutLibrary.togglePin(for: entry, defaults: defaults)
        }
        let afterUnpinAll = LutLibrary.groupedWithPinned(entries, defaults: defaults)
        XCTAssertNotEqual(afterUnpinAll.first?.category, "Pinned")
        XCTAssertTrue(defaults.bool(forKey: LutLibrary.pinnedLutsSeededKey))

        // Pinning a specific look persists without re-seeding defaults.
        LutLibrary.togglePin(for: entries.last!, defaults: defaults)
        let customPinned = LutLibrary.groupedWithPinned(entries, defaults: defaults)
        XCTAssertEqual(customPinned.first?.category, "Pinned")
        XCTAssertEqual(customPinned.first?.entries.map(\.name), ["Teal Orange"])
    }
}
