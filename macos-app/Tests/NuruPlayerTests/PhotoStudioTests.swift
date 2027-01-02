// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 10: Photo Studio core rules, scopes, Metal still render and delivery.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
import NuruPlayer

final class PhotoStudioTests: XCTestCase {
    // MARK: Fixtures

    private func makeImage(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8) -> CGImage {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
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

    private func writeJPEG(_ image: CGImage, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        guard let destination = CGImageDestinationCreateWithURL(
            url as CFURL, UTType.jpeg.identifier as CFString, 1, nil
        ) else {
            throw NSError(domain: "PhotoStudioTests", code: 1)
        }
        CGImageDestinationAddImage(destination, image, nil)
        XCTAssertTrue(CGImageDestinationFinalize(destination))
    }

    private func imageSize(_ url: URL) -> (width: Int, height: Int) {
        guard let source = CGImageSourceCreateWithURL(url as CFURL, nil),
              let props = CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any] else {
            return (0, 0)
        }
        return (
            (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0,
            (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        )
    }

    private func meanLuma(_ image: CGImage) -> Double {
        let hist = FrameAnalysis.analyze(image: image).histogram
        let total = hist.reduce(0, +)
        guard total > 0 else { return 0 }
        let weighted = hist.enumerated().reduce(0.0) { $0 + Double($1.offset) * Double($1.element) }
        return weighted / Double(total) / 255.0
    }

    private struct Shoot {
        let root: URL
        let photos: URL
        let img1: URL
        let img2: URL
    }

    private func makeShoot() throws -> Shoot {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-photo-test-\(UUID().uuidString)", isDirectory: true)
        let photos = root.appendingPathComponent("Photos", isDirectory: true)
        let img1Bytes = root.appendingPathComponent("img1.jpg")
        let image = makeImage(width: 96, height: 64, r: 120, g: 110, b: 100)
        try writeJPEG(image, to: img1Bytes)
        let byTime = photos.appendingPathComponent("By_Time/IMG_0001.JPG")
        let byPerson = photos.appendingPathComponent("By_Person_and_Group/IMG_0001.JPG")
        let outtake = photos.appendingPathComponent("_Outtakes/IMG_0002.JPG")
        try FileManager.default.createDirectory(at: byTime.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: byPerson.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.createDirectory(at: outtake.deletingLastPathComponent(), withIntermediateDirectories: true)
        try FileManager.default.copyItem(at: img1Bytes, to: byTime)
        try FileManager.default.copyItem(at: img1Bytes, to: byPerson)
        try writeJPEG(makeImage(width: 96, height: 64, r: 40, g: 40, b: 40), to: outtake)
        addTeardownBlock { try? FileManager.default.removeItem(at: root) }
        return Shoot(root: root, photos: photos, img1: byTime, img2: outtake)
    }

    // MARK: Scan, store, cull

    func testScanDedupesAPFSClonedViewsAndKeepsOuttakeFlag() throws {
        let shoot = try makeShoot()
        let report = PhotoStudio.scanReport(folder: shoot.photos)
        XCTAssertEqual(report.filesSeen, 3)
        XCTAssertEqual(report.duplicates, 1)
        XCTAssertEqual(report.items.count, 2)
        let first = try XCTUnwrap(report.items.first { $0.name == "IMG_0001.JPG" })
        XCTAssertTrue(first.url.path.contains("/By_Time/"), "By_Time copy wins: \(first.url.path)")
        let second = try XCTUnwrap(report.items.first { $0.name == "IMG_0002.JPG" })
        XCTAssertEqual(second.rating, .outtake)
        XCTAssertEqual(first.width, 96)
        XCTAssertEqual(first.height, 64)
    }

    func testStorePersistsRatingsAndRecipesAcrossReload() throws {
        let shoot = try makeShoot()
        let storeURL = shoot.root.appendingPathComponent("photo-studio.json")
        let store = PhotoStore(url: storeURL)
        store.setRating(.keep, for: shoot.img1)
        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.7
        recipe.grade.temperature = -20
        recipe.cropAspect = 4.0 / 5.0
        recipe.rotationQuarterTurns = 1
        recipe.straightenDegrees = 2.5
        recipe.borderFrame = true
        recipe.doubleExposureOpacity = 0.35
        store.setRecipe(recipe, for: shoot.img1)

        let reloaded = PhotoStore(url: storeURL)
        XCTAssertEqual(reloaded.rating(for: shoot.img1), .keep)
        let loaded = reloaded.recipe(for: shoot.img1)
        XCTAssertEqual(loaded.grade.exposure, 0.7, accuracy: 0.0001)
        XCTAssertEqual(loaded.grade.temperature, -20, accuracy: 0.0001)
        XCTAssertEqual(loaded.cropAspect, 0.8)
        XCTAssertEqual(loaded.rotationQuarterTurns, 1)
        XCTAssertEqual(loaded.straightenDegrees, 2.5, accuracy: 0.0001)
        XCTAssertTrue(loaded.borderFrame)
        XCTAssertTrue(reloaded.recipe(for: shoot.img2).isNeutral)

        let scanned = PhotoStudio.scan(folder: shoot.photos, store: reloaded)
        XCTAssertEqual(scanned.first { $0.name == "IMG_0001.JPG" }?.rating, .keep)
    }

    // MARK: Rules

    func testExifAuditFlagsTheFourPhotoProblems() {
        var clean = ExifMetadata()
        clean.camera = "DC-S5M2"; clean.lens = "S 24-60"; clean.focalLength = 35
        clean.aperture = 2.8; clean.exposureTime = 1.0 / 250.0; clean.iso = 100
        clean.whiteBalanceManual = false; clean.width = 6000; clean.height = 4000
        XCTAssertTrue(ExifAudit.audit(file: "OK.JPG", meta: clean).isEmpty)

        var bad = clean
        bad.whiteBalanceManual = true
        bad.exposureTime = 1.0 / 20.0
        bad.iso = 6400
        bad.aperture = 11
        bad.width = 3840
        bad.height = 2160
        let codes = Set(ExifAudit.audit(file: "BAD.JPG", meta: bad).map(\.code))
        XCTAssertEqual(codes, ["stuck_wb", "slow_shutter", "high_iso_stopped_down", "non_3_2"])
        let summary = ExifAudit.summarize([
            "BAD.JPG": ExifAudit.audit(file: "BAD.JPG", meta: bad),
            "OK.JPG": [],
        ])
        XCTAssertEqual(summary["slow_shutter"], 1)
        XCTAssertEqual(summary["non_3_2"], 1)

        var highButOpen = clean
        highButOpen.iso = 6400
        highButOpen.aperture = 2.8
        let openCodes = Set(ExifAudit.audit(file: "OPEN.JPG", meta: highButOpen).map(\.code))
        XCTAssertTrue(openCodes.isEmpty, "high ISO at f/2.8 is not stopped down")

        var fastManual = clean
        fastManual.exposureTime = 1.0 / 500.0
        XCTAssertTrue(ExifAudit.audit(file: "FAST.JPG", meta: fastManual).isEmpty)
    }

    func testGrayWorldNeutralisesChannelMeansWithGradeGains() {
        let wb = GrayWorld.adjust(red: 0.6, green: 0.5, blue: 0.4)
        let rGain = 1 + 0.25 * wb.temperature / 100
        let gGain = 1 - 0.25 * wb.tint / 100
        let bGain = 1 - 0.25 * wb.temperature / 100
        let r = 0.6 * rGain, g = 0.5 * gGain, b = 0.4 * bGain
        XCTAssertEqual(r, g, accuracy: 0.001)
        XCTAssertEqual(g, b, accuracy: 0.001)
        XCTAssertLessThan(wb.temperature, 0, "red cast should lower temperature")

        let neutral = GrayWorld.adjust(red: 0.5, green: 0.5, blue: 0.5)
        XCTAssertEqual(neutral.temperature, 0, accuracy: 0.001)
        XCTAssertEqual(neutral.tint, 0, accuracy: 0.001)

        let warm = makeImage(width: 32, height: 32, r: 220, g: 120, b: 80)
        let means = GrayWorld.meanChannels(of: warm)
        XCTAssertNotNil(means)
        XCTAssertGreaterThan(means!.red, means!.blue)
        XCTAssertLessThanOrEqual(abs(GrayWorld.adjust(red: 1, green: 1, blue: 1).temperature), 100)
    }

    func testLinearDoubleExposureScreenAndCombine() {
        XCTAssertEqual(LinearDoubleExposure.screen(base: 0.25, overlay: 0.5, opacity: 0.5), 0.4375, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.screen(base: 0, overlay: 1, opacity: 1), 1, accuracy: 1e-6)
        XCTAssertEqual(LinearDoubleExposure.screen(base: 0.5, overlay: 1, opacity: 0), 0.5, accuracy: 1e-6)

        let base = makeImage(width: 32, height: 32, r: 64, g: 64, b: 64)
        let overlay = makeImage(width: 32, height: 32, r: 255, g: 255, b: 255)
        let combined = LinearDoubleExposure.combine(base: base, overlay: overlay, opacity: 0.5)
        XCTAssertNotNil(combined)
        XCTAssertEqual(combined?.width, 32)
        XCTAssertEqual(combined?.height, 32)
        XCTAssertGreaterThan(meanLuma(combined!), meanLuma(base) + 0.05)
        let zero = LinearDoubleExposure.combine(base: base, overlay: overlay, opacity: 0)
        XCTAssertEqual(meanLuma(zero!), meanLuma(base), accuracy: 0.01)
    }

    func testPhotoBorderFrameAddsPaperAndCaption() {
        let image = makeImage(width: 120, height: 80, r: 30, g: 60, b: 90)
        var meta = ExifMetadata()
        meta.camera = "DC-S5M2"; meta.lens = "LUMIX S 24-60mm F2.8"
        meta.focalLength = 35; meta.aperture = 2.8; meta.exposureTime = 1.0 / 250.0
        meta.iso = 100; meta.width = 120; meta.height = 80
        let framed = PhotoBorderFrame.addBorder(to: image, metadata: meta, file: "P1010001.JPG")
        XCTAssertNotNil(framed)
        XCTAssertGreaterThan(framed!.width, image.width)
        XCTAssertGreaterThan(framed!.height, image.height)
        let corner = framed!.cropping(to: CGRect(x: 0, y: 0, width: 1, height: 1))!
        let space = CGColorSpaceCreateDeviceRGB()
        var pixel = [UInt8](repeating: 0, count: 4)
        let ctx = CGContext(
            data: &pixel, width: 1, height: 1, bitsPerComponent: 8, bytesPerRow: 4,
            space: space, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        ctx.draw(corner, in: CGRect(x: 0, y: 0, width: 1, height: 1))
        XCTAssertGreaterThan(Int(pixel[0]), 230)
        XCTAssertGreaterThan(Int(pixel[1]), 220)
        XCTAssertGreaterThan(Int(pixel[2]), 200)
        // Caption band has dark ink pixels among the paper fill.
        let bandHeight = max(20, framed!.height / 5)
        let bottom = framed!.cropping(to: CGRect(x: 0, y: framed!.height - bandHeight, width: framed!.width, height: bandHeight))!
        var bandPixels = [UInt8](repeating: 0, count: bottom.width * bottom.height * 4)
        let bandCtx = CGContext(
            data: &bandPixels, width: bottom.width, height: bottom.height, bitsPerComponent: 8,
            bytesPerRow: bottom.width * 4, space: space,
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        bandCtx.draw(bottom, in: CGRect(x: 0, y: 0, width: bottom.width, height: bottom.height))
        var inkPixels = 0
        for i in stride(from: 0, to: bandPixels.count, by: 4) where Int(bandPixels[i]) + Int(bandPixels[i + 1]) + Int(bandPixels[i + 2]) < 330 {
            inkPixels += 1
        }
        XCTAssertGreaterThan(inkPixels, 10, "caption text should draw dark ink")
    }

    func testNewScopeDataFieldsCoverHistogramElZonesAndClipping() {
        let white = FrameAnalysis.analyze(image: makeImage(width: 32, height: 32, r: 255, g: 255, b: 255))
        XCTAssertEqual(white.histogram.count, 256)
        XCTAssertEqual(white.elZones.count, 13)
        XCTAssertEqual(white.histogram.reduce(0, +), 1.0, accuracy: 0.001)
        XCTAssertEqual(white.elZones.reduce(0, +), 1.0, accuracy: 0.001)
        XCTAssertGreaterThan(white.highlightCoverage, 0.95)
        XCTAssertEqual(white.shadowCoverage, 0, accuracy: 0.0001)
        XCTAssertEqual(white.elZones[8], 1.0, accuracy: 0.01)
        XCTAssertGreaterThan(white.clipHighlight.max() ?? 0, 0.9)
        XCTAssertEqual(white.clipShadow.max() ?? 0, 0, accuracy: 0.001)

        let black = FrameAnalysis.analyze(image: makeImage(width: 32, height: 32, r: 0, g: 0, b: 0))
        XCTAssertGreaterThan(black.shadowCoverage, 0.95)
        XCTAssertEqual(black.elZones[0], 1.0, accuracy: 0.01)
        XCTAssertEqual(black.clipHighlight.max() ?? 0, 0, accuracy: 0.001)
    }

    // MARK: Metal renderer and delivery

    func testGeometryRotationAndStraightenBoundingBox() {
        let image = makeImage(width: 60, height: 40, r: 90, g: 100, b: 110)
        let rotated = PhotoImageLoader.rotateAndStraighten(image, turns: 1, straightenDegrees: 0)
        XCTAssertEqual(rotated?.width, 40)
        XCTAssertEqual(rotated?.height, 60)
        let straight = PhotoImageLoader.rotateAndStraighten(image, turns: 0, straightenDegrees: 45)
        XCTAssertGreaterThan(straight?.width ?? 0, 65)
        XCTAssertGreaterThan(straight?.height ?? 0, 65)
    }

    func testMetalRenderGradeCropAndWipe() throws {
        let shoot = try makeShoot()
        guard let metal = try? MetalFrameRenderer() else {
            throw XCTSkip("Metal device unavailable in this test host")
        }
        let renderer = PhotoStudioRenderer(renderer: metal)
        XCTAssertTrue(renderer.isAvailable)

        let neutral = PhotoRecipe()
        let raw = try XCTUnwrap(renderer.render(url: shoot.img1, recipe: neutral, maxDimension: 96))
        XCTAssertEqual(raw.width, 96)
        XCTAssertEqual(raw.height, 64)
        let rawLuma = meanLuma(raw)

        var bright = PhotoRecipe()
        bright.grade.exposure = 1.0
        let brightImage = try XCTUnwrap(renderer.render(url: shoot.img1, recipe: bright, maxDimension: 96))
        XCTAssertGreaterThan(meanLuma(brightImage), rawLuma + 0.05)

        var cropped = PhotoRecipe()
        cropped.cropAspect = 9.0 / 16.0
        let cropImage = try XCTUnwrap(renderer.render(url: shoot.img1, recipe: cropped, maxDimension: 96))
        let ratio = Double(cropImage.width) / Double(cropImage.height)
        XCTAssertEqual(ratio, 9.0 / 16.0, accuracy: 0.02)
        let rawCrop = try XCTUnwrap(renderer.renderRaw(url: shoot.img1, recipe: cropped, maxDimension: 96))
        XCTAssertEqual(Double(rawCrop.width) / Double(rawCrop.height), 9.0 / 16.0, accuracy: 0.02)

        let wipe = try XCTUnwrap(renderer.render(
            url: shoot.img1, recipe: bright, maxDimension: 96, wipeFraction: 0.5
        ))
        XCTAssertEqual(wipe.width, brightImage.width)
        XCTAssertEqual(wipe.height, brightImage.height)

        let wb = renderer.autoWhiteBalance(url: shoot.img1)
        XCTAssertNotNil(wb)
        XCTAssertLessThanOrEqual(abs(wb!.temperature), 100)
        XCTAssertLessThanOrEqual(abs(wb!.tint), 100)
    }

    func testCubeKiooSyncBatchCarouselAndCloneAlbum() throws {
        let shoot = try makeShoot()
        guard let metal = try? MetalFrameRenderer() else {
            throw XCTSkip("Metal device unavailable in this test host")
        }
        let renderer = PhotoStudioRenderer(renderer: metal)
        let storeURL = shoot.root.appendingPathComponent("store.json")
        let store = PhotoStore(url: storeURL)
        var items = PhotoStudio.scan(folder: shoot.photos, store: store)
        store.setRating(.circle, for: shoot.img1)
        items = PhotoStudio.scan(folder: shoot.photos, store: store)
        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.7
        recipe.grade.temperature = 15
        recipe.grade.contrast = 8
        store.setRecipe(recipe, for: shoot.img1)

        // Baked portable cube.
        let cubeURL = shoot.root.appendingPathComponent("look.cube")
        XCTAssertTrue(renderer.exportCube(recipe: recipe, title: "Test Look", to: cubeURL))
        let cubeText = try String(contentsOf: cubeURL, encoding: .utf8)
        XCTAssertTrue(cubeText.hasPrefix("#LUMIXPHOTOSTYLE NAT\n"))
        XCTAssertTrue(cubeText.contains("LUT_3D_SIZE 33"))
        XCTAssertTrue(cubeText.contains("TITLE \"Test Look\""))
        XCTAssertEqual(cubeText.split(separator: "\n").count, 5 + 33 * 33 * 33)

        // Kioo photo sync merges into an existing session without losing takes.
        let kiooURL = shoot.root.appendingPathComponent("kioo_session_v1.json")
        try "{\"schema\":\"kioo_session_v1\",\"takes\":[{\"id\":\"keep-me\"}]}"
            .write(to: kiooURL, atomically: true, encoding: .utf8)
        let exported = try PhotoStudioKiooSync.export(items: items, store: store, to: kiooURL)
        XCTAssertEqual(exported.culls, 2, "circle pick + outtake")
        XCTAssertGreaterThanOrEqual(exported.recipes, 1)
        let kiooData = try Data(contentsOf: kiooURL)
        let kiooJSON = try XCTUnwrap(JSONSerialization.jsonObject(with: kiooData) as? [String: Any])
        XCTAssertEqual((kiooJSON["takes"] as? [[String: Any]])?.first?["id"] as? String, "keep-me")
        let culls = try XCTUnwrap(kiooJSON["photo_culls"] as? [[String: Any]])
        XCTAssertTrue(culls.contains { $0["file"] as? String == "IMG_0001.JPG" && $0["rating"] as? String == "circle" })

        let store2 = PhotoStore(url: shoot.root.appendingPathComponent("store2.json"))
        var items2 = PhotoStudio.scan(folder: shoot.photos, store: store2)
        let imported = try PhotoStudioKiooSync.importSync(from: kiooURL, items: &items2, store: store2)
        XCTAssertEqual(imported.culls, 2)
        XCTAssertEqual(items2.first { $0.name == "IMG_0001.JPG" }?.rating, .circle)
        let importedRecipe = store2.recipe(for: shoot.img1)
        XCTAssertEqual(importedRecipe.grade.exposure, 0.7, accuracy: 0.001)
        XCTAssertEqual(importedRecipe.grade.temperature, 15, accuracy: 0.001)

        // Batch JPEG and carousel folders.
        let batchFolder = shoot.root.appendingPathComponent("batch", isDirectory: true)
        let batch = PhotoStudioExport.exportBatch(
            urls: [shoot.img1], store: store, renderer: renderer, to: batchFolder,
            format: .jpeg, maxDimension: 240
        )
        XCTAssertEqual(batch.count, 1)
        XCTAssertTrue(batch.errors.isEmpty)
        XCTAssertEqual(imageSize(batchFolder.appendingPathComponent("IMG_0001.jpg")).width, 96)
        let heifFolder = shoot.root.appendingPathComponent("heif", isDirectory: true)
        let heif = PhotoStudioExport.exportBatch(
            urls: [shoot.img1], store: store, renderer: renderer, to: heifFolder,
            format: .heif, maxDimension: 240
        )
        XCTAssertEqual(heif.count, 1, "HEIF errors: \(heif.errors)")
        XCTAssertTrue(FileManager.default.fileExists(atPath: heifFolder.appendingPathComponent("IMG_0001.heif").path))

        let carouselFolder = shoot.root.appendingPathComponent("carousels", isDirectory: true)
        let carousels = PhotoStudioExport.exportCarousels(
            urls: [shoot.img1], store: store, renderer: renderer, to: carouselFolder, maxDimension: 240
        )
        XCTAssertEqual(carousels.count, 4, "errors: \(carousels.errors)")
        for aspect in PhotoStudioExport.carouselAspects {
            let file = carouselFolder
                .appendingPathComponent("Carousel_\(aspect.name)/IMG_0001.jpg")
            XCTAssertTrue(FileManager.default.fileExists(atPath: file.path), "missing \(file.path)")
            let size = imageSize(file)
            XCTAssertEqual(Double(size.width) / Double(max(size.height, 1)), aspect.aspect, accuracy: 0.03)
        }

        // Paper border export grows the image.
        var framedRecipe = recipe
        framedRecipe.borderFrame = true
        store.setRecipe(framedRecipe, for: shoot.img1)
        let framedFolder = shoot.root.appendingPathComponent("framed", isDirectory: true)
        let framedBatch = PhotoStudioExport.exportBatch(
            urls: [shoot.img1], store: store, renderer: renderer, to: framedFolder,
            format: .jpeg, maxDimension: 240
        )
        XCTAssertEqual(framedBatch.count, 1)
        let framedSize = imageSize(framedFolder.appendingPathComponent("IMG_0001.jpg"))
        XCTAssertGreaterThan(framedSize.width, 96)
        XCTAssertGreaterThan(framedSize.height, 64)

        // APFS clone album keeps the rating bucket and identical bytes.
        let albumFolder = shoot.root.appendingPathComponent("album", isDirectory: true)
        let pick = try XCTUnwrap(items.first { $0.name == "IMG_0001.JPG" })
        let cloned = PhotoStudioExport.cloneAlbum(items: [pick], to: albumFolder)
        XCTAssertEqual(cloned, 1)
        let clonedURL = albumFolder.appendingPathComponent("Album_Circle/IMG_0001.JPG")
        XCTAssertTrue(FileManager.default.fileExists(atPath: clonedURL.path))
        XCTAssertEqual(try Data(contentsOf: clonedURL), try Data(contentsOf: shoot.img1))
    }

    private func repoRoot() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
    }

    func testLocalScanReadsEXIFAndPreviewBypassesTinyEmbeddedThumbnail() throws {
        let url = repoRoot()
            .appendingPathComponent("test-media/kioo-live/DCIM/Kioo/Camera/P1011095.JPG")
        guard FileManager.default.fileExists(atPath: url.path) else {
            throw XCTSkip("S5II sample photo missing")
        }
        let items = PhotoStudio.scan(folder: url.deletingLastPathComponent())
        let item = try XCTUnwrap(items.first { $0.name == "P1011095.JPG" })
        XCTAssertNotNil(item.capturedAt)
        XCTAssertGreaterThan(item.iso ?? 0, 0)
        XCTAssertFalse((item.lens ?? "").isEmpty)
        XCTAssertGreaterThan(item.width, 1000)

        let preview = try XCTUnwrap(PhotoImageLoader.loadCGImage(url: url, maxDimension: 1200))
        XCTAssertGreaterThan(max(preview.width, preview.height), 600,
                             "must not return the 160×120 EXIF thumbnail as main preview")
    }

    func testScanFormatAndRatingHelpers() {
        XCTAssertTrue(PhotoStudio.isPhoto(URL(fileURLWithPath: "a.JPG")))
        XCTAssertTrue(PhotoStudio.isPhoto(URL(fileURLWithPath: "a.RW2")))
        XCTAssertFalse(PhotoStudio.isPhoto(URL(fileURLWithPath: "a.json")))
        XCTAssertEqual(PhotoExportFormat.jpeg.fileExtension, "jpg")
        XCTAssertEqual(PhotoExportFormat.heif.fileExtension, "heif")
        XCTAssertEqual(PhotoExportFormat.heif.utType, .heic)
        XCTAssertEqual(PhotoExportFormat.png.utType, .png)
    }
}
