// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice: Bridge-style S5II card browser, RAW+JPG pairing, culling/sorting,
// read-only cache persistence and byte-verified offload.

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
import NuruPlayer

final class CardBrowserTests: XCTestCase {
    private func makeTempDir(_ name: String) throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-card-\(name)-\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        addTeardownBlock { try? FileManager.default.removeItem(at: dir) }
        return dir
    }

    private func writeBytes(_ data: Data, to url: URL) throws {
        try FileManager.default.createDirectory(
            at: url.deletingLastPathComponent(), withIntermediateDirectories: true
        )
        try data.write(to: url)
    }

    private func makeJPEG(width: Int, height: Int, r: UInt8, g: UInt8, b: UInt8) -> Data {
        var pixels = [UInt8](repeating: 0, count: width * height * 4)
        for i in stride(from: 0, to: pixels.count, by: 4) {
            pixels[i] = r; pixels[i + 1] = g; pixels[i + 2] = b; pixels[i + 3] = 255
        }
        let ctx = CGContext(
            data: &pixels, width: width, height: height, bitsPerComponent: 8,
            bytesPerRow: width * 4, space: CGColorSpaceCreateDeviceRGB(),
            bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        )!
        let image = ctx.makeImage()!
        let data = NSMutableData()
        let dest = CGImageDestinationCreateWithData(
            data as CFMutableData, UTType.jpeg.identifier as CFString, 1, nil
        )!
        CGImageDestinationAddImage(dest, image, nil)
        CGImageDestinationFinalize(dest)
        return data as Data
    }

    private func item(
        _ name: String, captured: Date?, rating: MediaRating = .unrated,
        stars: Int = 0, colorTag: NuruClipColorTag? = nil, size: Int64 = 100,
        raw: Bool = false, jpg: Bool = false, lens: String? = nil, iso: Double? = nil
    ) -> PhotoItem {
        let url = URL(fileURLWithPath: "/tmp/\(name)")
        var item = PhotoItem(
            url: url, name: name, width: 6000, height: 4000, fileSize: size,
            rating: rating, colorTag: colorTag, capturedAt: captured,
            rawURL: raw ? URL(fileURLWithPath: "/tmp/\(name).rw2") : nil,
            jpegURL: jpg ? URL(fileURLWithPath: "/tmp/\(name)") : nil,
            starRating: stars, lens: lens, iso: iso
        )
        item.captureDateRaw = captured.map { "\($0.timeIntervalSince1970)" } ?? ""
        return item
    }

    // MARK: RAW+JPG pairing

    func testRAWPlusJPGPairingAndCardScan() throws {
        let root = try makeTempDir("pairing")
        let card = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        try writeBytes(Data("raw-1".utf8), to: card.appendingPathComponent("P1010001.RW2"))
        try writeBytes(Data("jpg-1-bytes".utf8), to: card.appendingPathComponent("P1010001.JPG"))
        try writeBytes(Data("jpg-2".utf8), to: card.appendingPathComponent("P1010002.JPG"))
        try writeBytes(Data("raw-3".utf8), to: card.appendingPathComponent("P1010003.RW2"))
        try writeBytes(Data("video".utf8), to: card.appendingPathComponent("P1010004.MP4"))

        let store = PhotoStore(url: root.appendingPathComponent("store.json"))
        let jpg1 = card.appendingPathComponent("P1010001.JPG")
        let raw1 = card.appendingPathComponent("P1010001.RW2")
        let identity = PhotoCacheIdentity(
            filename: jpg1.lastPathComponent,
            byteSize: Int64(Data("jpg-1-bytes".utf8).count), captureDate: ""
        )
        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.75
        store.setCardRecord(
            CardPhotoRecord(rating: .circle, colorTag: .rose, starRating: 4, recipe: recipe),
            for: identity
        )

        let report = CardVolumeScanner.scan(folder: card, store: store, readOnly: true)
        XCTAssertEqual(report.filesSeen, 4)
        XCTAssertEqual(report.rawCount, 2)
        XCTAssertEqual(report.jpgCount, 2)
        XCTAssertEqual(report.pairCount, 1)
        XCTAssertEqual(report.items.count, 3, "paired RAW+JPG should be one item")

        let pair = try XCTUnwrap(report.items.first { $0.name == "P1010001.JPG" })
        XCTAssertTrue(pair.hasRAWPlusJPG)
        XCTAssertEqual(pair.fileTypeLabel, "RAW+JPG")
        XCTAssertEqual(pair.rawURL?.lastPathComponent, "P1010001.RW2")
        XCTAssertEqual(pair.jpegURL?.lastPathComponent, "P1010001.JPG")
        XCTAssertEqual(pair.rating, .circle)
        XCTAssertEqual(pair.starRating, 4)
        XCTAssertEqual(pair.colorTag, .rose)
        XCTAssertEqual(store.recipe(for: pair.url).grade.exposure, 0.75, accuracy: 0.0001)
        XCTAssertEqual(store.recipe(for: raw1).grade.exposure, 0.75, accuracy: 0.0001)

        let jpgOnly = try XCTUnwrap(report.items.first { $0.name == "P1010002.JPG" })
        XCTAssertEqual(jpgOnly.fileTypeLabel, "JPG")
        XCTAssertFalse(jpgOnly.hasRAWPlusJPG)
        let rawOnly = try XCTUnwrap(report.items.first { $0.name == "P1010003.RW2" })
        XCTAssertEqual(rawOnly.fileTypeLabel, "RW2")
        XCTAssertTrue(rawOnly.rawURL != nil && rawOnly.jpegURL == nil)
    }

    // MARK: Filter / sort / cull

    func testFilterSortBurstAndCullState() throws {
        let base = Date(timeIntervalSince1970: 1_797_400_000)
        let a = item("A.JPG", captured: base, rating: .circle, stars: 4, colorTag: .rose,
                     size: 300, jpg: true, lens: "Lens A", iso: 250)
        let b = item("B.RW2", captured: base.addingTimeInterval(1), rating: .ng, stars: 2,
                     size: 900, raw: true, lens: "Lens B", iso: 800)
        let c = item("C.JPG", captured: base.addingTimeInterval(2), rating: .unrated, stars: 5,
                     colorTag: .sky, size: 100, raw: true, jpg: true, lens: "Lens A", iso: 250)
        let d = item("D.JPG", captured: base.addingTimeInterval(20), rating: .keep, stars: 0,
                     size: 500, jpg: true, lens: "Lens B", iso: 100)
        let items = [d, b, a, c]

        var criteria = PhotoFilterCriteria()
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).count, 4)

        criteria.flag = .pick
        XCTAssertEqual(Set(CardBrowser.filter(items, criteria: criteria).map(\.name)), ["A.JPG", "D.JPG"])
        criteria.flag = .reject
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).map(\.name), ["B.RW2"])
        criteria.flag = .unflagged
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).map(\.name), ["C.JPG"])

        criteria = PhotoFilterCriteria()
        criteria.minStars = 4
        XCTAssertEqual(Set(CardBrowser.filter(items, criteria: criteria).map(\.name)), ["A.JPG", "C.JPG"])
        criteria.minStars = 0
        criteria.colorTag = .sky
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).map(\.name), ["C.JPG"])
        criteria.colorTag = nil
        criteria.fileType = .rw2
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).map(\.name), ["B.RW2"])
        criteria.fileType = .rawPlusJPG
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).map(\.name), ["C.JPG"])
        criteria.fileType = .jpg
        XCTAssertEqual(Set(CardBrowser.filter(items, criteria: criteria).map(\.name)), ["A.JPG", "D.JPG"])
        criteria.fileType = .all
        criteria.dateKey = CardBrowser.dateKey(for: base)
        XCTAssertEqual(CardBrowser.filter(items, criteria: criteria).count, 4)
        criteria.dateKey = "1999-01-01"
        XCTAssertTrue(CardBrowser.filter(items, criteria: criteria).isEmpty)
        criteria.dateKey = nil
        criteria.lens = "Lens A"
        XCTAssertEqual(Set(CardBrowser.filter(items, criteria: criteria).map(\.name)), ["A.JPG", "C.JPG"])
        criteria.lens = nil
        criteria.iso = 250
        XCTAssertEqual(Set(CardBrowser.filter(items, criteria: criteria).map(\.name)), ["A.JPG", "C.JPG"])

        XCTAssertEqual(CardBrowser.sort(items, by: .filename).map(\.name), ["A.JPG", "B.RW2", "C.JPG", "D.JPG"])
        XCTAssertEqual(CardBrowser.sort(items, by: .captureTime).map(\.name), ["A.JPG", "B.RW2", "C.JPG", "D.JPG"])
        XCTAssertEqual(CardBrowser.sort(items, by: .fileSize).map(\.name), ["B.RW2", "D.JPG", "A.JPG", "C.JPG"])
        XCTAssertEqual(CardBrowser.sort(items, by: .rating).first?.name, "C.JPG", "5 stars sorts first")

        let clusters = CardBrowser.burstClusters(items, threshold: 2.0)
        XCTAssertEqual(clusters.map { $0.items.count }, [3, 1])
        XCTAssertEqual(clusters[0].items.map(\.name), ["A.JPG", "B.RW2", "C.JPG"])

        XCTAssertEqual(CardCull.rating(forKey: "p"), .circle)
        XCTAssertEqual(CardCull.rating(forKey: "x"), .ng)
        XCTAssertEqual(CardCull.rating(forKey: "u"), .unrated)
        XCTAssertEqual(CardCull.stars(forKey: "1"), 1)
        XCTAssertEqual(CardCull.stars(forKey: "5"), 5)
        XCTAssertNil(CardCull.stars(forKey: "6"))
        XCTAssertEqual(CardCull.colorTag(forKey: "6"), .rose)
        XCTAssertEqual(CardCull.colorTag(forKey: "7"), .amber)
        XCTAssertEqual(CardCull.colorTag(forKey: "8"), .emerald)
        XCTAssertEqual(CardCull.colorTag(forKey: "9"), .sky)
        XCTAssertEqual(CardCull.advancedIndex(current: 1, count: 4, autoAdvance: true), 2)
        XCTAssertEqual(CardCull.advancedIndex(current: 3, count: 4, autoAdvance: true), 3)
        XCTAssertEqual(CardCull.advancedIndex(current: 1, count: 4, autoAdvance: false), 1)
    }

    // MARK: Read-only cache persistence

    func testReadOnlyCardCachePersistsWithoutTouchingSource() throws {
        let root = try makeTempDir("cache")
        let card = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        let jpg = card.appendingPathComponent("P1010001.JPG")
        let bytes = makeJPEG(width: 64, height: 48, r: 100, g: 120, b: 140)
        try writeBytes(bytes, to: jpg)
        let before = try Data(contentsOf: jpg)
        let beforeAttrs = try FileManager.default.attributesOfItem(atPath: jpg.path)
        let beforeMtime = beforeAttrs[.modificationDate] as? Date

        let storeURL = root.appendingPathComponent("photo-studio.json")
        let store = PhotoStore(url: storeURL)
        let report = CardVolumeScanner.scan(folder: card, store: store, readOnly: true)
        let scanned = try XCTUnwrap(report.items.first)
        XCTAssertTrue(scanned.isOnReadOnlyCard)
        XCTAssertEqual(scanned.width, 64)
        XCTAssertEqual(scanned.height, 48)

        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.9
        recipe.grade.temperature = 12
        recipe.cropAspect = 0.8
        store.setRating(.circle, for: scanned.url)
        store.setStarRating(5, for: scanned.url)
        store.setColorTag(.emerald, for: scanned.url)
        store.setRecipe(recipe, for: scanned.url)

        // Card file must remain byte-identical.
        XCTAssertEqual(try Data(contentsOf: jpg), before)
        let afterMtime = try FileManager.default.attributesOfItem(atPath: jpg.path)[.modificationDate] as? Date
        XCTAssertEqual(beforeMtime, afterMtime)

        // Reload from disk: cache keyed by (filename, byteSize, captureDate).
        let reloaded = PhotoStore(url: storeURL)
        let identity = scanned.cacheIdentity
        let record = try XCTUnwrap(reloaded.cardRecord(for: identity))
        XCTAssertEqual(record.rating, .circle)
        XCTAssertEqual(record.starRating, 5)
        XCTAssertEqual(record.colorTag, .emerald)
        XCTAssertEqual(record.recipe?.grade.exposure ?? 0, 0.9, accuracy: 0.0001)
        XCTAssertEqual(record.recipe?.grade.temperature ?? 0, 12, accuracy: 0.0001)
        XCTAssertEqual(record.recipe?.cropAspect ?? 0, 0.8, accuracy: 0.0001)

        // Same identity fields are stable; any changed field makes a different key.
        let same = PhotoCacheIdentity(
            filename: identity.filename, byteSize: identity.byteSize, captureDate: identity.captureDate
        )
        XCTAssertEqual(same.key, identity.key)
        XCTAssertNotEqual(
            PhotoCacheIdentity(filename: identity.filename, byteSize: identity.byteSize + 1, captureDate: identity.captureDate).key,
            identity.key
        )
        XCTAssertNotEqual(
            PhotoCacheIdentity(filename: identity.filename, byteSize: identity.byteSize, captureDate: "2026:01:01 00:00:00").key,
            identity.key
        )

        // A rescan restores the item state from local cache, not from the card.
        let rescan = CardVolumeScanner.scan(folder: card, store: reloaded, readOnly: true)
        let rescanned = try XCTUnwrap(rescan.items.first)
        XCTAssertEqual(rescanned.rating, .circle)
        XCTAssertEqual(rescanned.starRating, 5)
        XCTAssertEqual(rescanned.colorTag, .emerald)
        XCTAssertEqual(reloaded.recipe(for: rescanned.url).grade.exposure, 0.9, accuracy: 0.0001)
    }

    // MARK: Byte-verified offload

    func testByteVerifiedOffloadRenamesPairsPreservesStateAndBytes() throws {
        let root = try makeTempDir("offload")
        let card = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        let jpg = card.appendingPathComponent("P1010602.JPG")
        let raw = card.appendingPathComponent("P1010602.RW2")
        let jpgBytes = makeJPEG(width: 80, height: 60, r: 200, g: 100, b: 50)
        let rawBytes = Data((0..<4096).map { UInt8($0 % 251) })
        try writeBytes(jpgBytes, to: jpg)
        try writeBytes(rawBytes, to: raw)

        let storeURL = root.appendingPathComponent("store.json")
        let store = PhotoStore(url: storeURL)
        let scan = CardVolumeScanner.scan(folder: card, store: store, readOnly: true)
        let scanned = try XCTUnwrap(scan.items.first)
        XCTAssertTrue(scanned.hasRAWPlusJPG)

        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.6
        recipe.grade.temperature = -18
        recipe.cropAspect = 1.0
        store.setRating(.circle, for: scanned.url)
        store.setStarRating(4, for: scanned.url)
        store.setColorTag(.amber, for: scanned.url)
        store.setRecipe(recipe, for: scanned.url)

        let captured = Date(timeIntervalSince1970: 1_797_400_000)
        var withDate = scanned
        withDate.capturedAt = captured
        let expectedName = CardOffload.renderName(
            template: CardOffload.defaultRenameTemplate, item: withDate, index: 1
        )
        XCTAssertTrue(expectedName.hasPrefix("2026"), "unexpected rename \(expectedName)")
        XCTAssertTrue(expectedName.hasSuffix("_P1010602_0001"), "unexpected rename \(expectedName)")

        let dest = root.appendingPathComponent("MacOffload", isDirectory: true)
        let report = CardOffload.offload(
            items: [withDate], to: dest, store: store, rename: true,
            template: "{date}_{name}_{n:04}"
        )
        XCTAssertTrue(report.errors.isEmpty, "errors: \(report.errors)")
        XCTAssertEqual(report.copiedItems, 1)
        XCTAssertEqual(report.copiedFiles, 2)
        XCTAssertEqual(report.copiedBytes, Int64(jpgBytes.count + rawBytes.count))

        let outJPG = try XCTUnwrap(report.destinations.first { $0.pathExtension == "JPG" })
        let outRAW = try XCTUnwrap(report.destinations.first { $0.pathExtension == "RW2" })
        XCTAssertEqual(outJPG.deletingPathExtension().lastPathComponent,
                       outRAW.deletingPathExtension().lastPathComponent,
                       "pair shares one renamed stem")
        XCTAssertEqual(try Data(contentsOf: outJPG), jpgBytes)
        XCTAssertEqual(try Data(contentsOf: outRAW), rawBytes)

        // Source card files stay untouched.
        XCTAssertEqual(try Data(contentsOf: jpg), jpgBytes)
        XCTAssertEqual(try Data(contentsOf: raw), rawBytes)

        // Nuru state survives for the offloaded files after reload.
        let reloaded = PhotoStore(url: storeURL)
        XCTAssertEqual(reloaded.rating(for: outJPG), .circle)
        XCTAssertEqual(reloaded.starRating(for: outJPG), 4)
        XCTAssertEqual(reloaded.colorTag(for: outJPG), .amber)
        XCTAssertEqual(reloaded.recipe(for: outJPG).grade.exposure, 0.6, accuracy: 0.0001)
        XCTAssertEqual(reloaded.recipe(for: outJPG).grade.temperature, -18, accuracy: 0.0001)
        XCTAssertEqual(reloaded.recipe(for: outJPG).cropAspect ?? 0, 1.0, accuracy: 0.0001)

        // A second offload with the same template does not overwrite; it suffixes.
        let second = CardOffload.offload(
            items: [withDate], to: dest, store: store, rename: true,
            template: "{date}_{name}_{n:04}"
        )
        XCTAssertTrue(second.errors.isEmpty)
        XCTAssertEqual(second.copiedFiles, 2)
        let secondNames = Set(second.destinations.map(\.lastPathComponent))
        XCTAssertFalse(secondNames.contains(outJPG.lastPathComponent))
        XCTAssertFalse(secondNames.contains(outRAW.lastPathComponent))

        // Missing source reports an error instead of a false success.
        try FileManager.default.removeItem(at: jpg)
        let missingDest = root.appendingPathComponent("MissingOffload", isDirectory: true)
        let missing = CardOffload.offload(items: [scanned], to: missingDest, store: store)
        XCTAssertEqual(missing.copiedFiles, 1, "RAW copy still succeeds")
        XCTAssertFalse(missing.errors.isEmpty, "missing JPG must be reported")
    }

    func testCopyVerifiedRejectsEmptySource() throws {
        let root = try makeTempDir("verify")
        let empty = root.appendingPathComponent("empty.JPG")
        try Data().write(to: empty)
        let dest = root.appendingPathComponent("out.JPG")
        let result = CardOffload.copyVerified(from: empty, to: dest)
        XCTAssertEqual(result.bytes, 0)
        XCTAssertNotNil(result.error)
        XCTAssertFalse(FileManager.default.fileExists(atPath: dest.path))
    }


    // MARK: Duplicate filenames across DCIM folders

    func testDuplicateDCIMOffloadPreservesDistinctStateAndUnrelatedLocalCache() throws {
        let root = try makeTempDir("dcim-dupes")
        let card101 = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        let card102 = root.appendingPathComponent("DCIM/102_PANA", isDirectory: true)
        let jpg1 = card101.appendingPathComponent("P1010001.JPG")
        let jpg2 = card102.appendingPathComponent("P1010001.JPG")
        try writeBytes(makeJPEG(width: 64, height: 48, r: 100, g: 120, b: 140), to: jpg1)
        try writeBytes(makeJPEG(width: 80, height: 60, r: 30, g: 40, b: 50), to: jpg2)
        XCTAssertNotEqual(
            try Data(contentsOf: jpg1).count,
            try Data(contentsOf: jpg2).count,
            "fixture needs distinct card identities"
        )

        let storeURL = root.appendingPathComponent("photo-studio.json")
        let store = PhotoStore(url: storeURL)
        let report = CardVolumeScanner.scan(folder: root, store: store, readOnly: true)
        XCTAssertEqual(report.items.count, 2, "same-named photos in separate DCIM folders must stay separate")
        let items = report.items.sorted { $0.url.path < $1.url.path }
        let a = items[0], b = items[1]
        XCTAssertEqual(a.name, "P1010001.JPG")
        XCTAssertEqual(b.name, "P1010001.JPG")
        XCTAssertNotEqual(a.cacheIdentity.key, b.cacheIdentity.key)

        var recipeA = PhotoRecipe()
        recipeA.grade.exposure = 0.7
        recipeA.grade.temperature = 15
        var recipeB = PhotoRecipe()
        recipeB.grade.exposure = -0.4
        recipeB.grade.temperature = -20

        store.setRating(.circle, for: a.url)
        store.setStarRating(4, for: a.url)
        store.setColorTag(.rose, for: a.url)
        store.setRecipe(recipeA, for: a.url)
        store.setRating(.ng, for: b.url)
        store.setStarRating(1, for: b.url)
        store.setColorTag(.sky, for: b.url)
        store.setRecipe(recipeB, for: b.url)

        // Unrelated local photo with the same basename in another Mac folder.
        let unrelated = root.appendingPathComponent("OtherShoot/P1010001.JPG")
        var unrelatedRecipe = PhotoRecipe()
        unrelatedRecipe.grade.exposure = 0.2
        store.setRating(.keep, for: unrelated)
        store.setStarRating(5, for: unrelated)
        store.setColorTag(.emerald, for: unrelated)
        store.setRecipe(unrelatedRecipe, for: unrelated)

        let shootFolder = root.appendingPathComponent("Offloaded Shoot", isDirectory: true)
        let offload = CardOffload.offload(items: items, to: shootFolder, store: store)
        XCTAssertEqual(offload.copiedItems, 2)
        XCTAssertEqual(offload.copiedFiles, 2)
        XCTAssertTrue(offload.errors.isEmpty)
        XCTAssertEqual(offload.destinations.count, 2)
        XCTAssertEqual(Set(offload.destinations.map(\.lastPathComponent)), ["P1010001.JPG", "P1010001_2.JPG"])

        let destA = offload.destinations[0]
        let destB = offload.destinations[1]
        let reloaded = PhotoStore(url: storeURL)
        XCTAssertEqual(reloaded.rating(for: destA), .circle)
        XCTAssertEqual(reloaded.starRating(for: destA), 4)
        XCTAssertEqual(reloaded.colorTag(for: destA), .rose)
        XCTAssertEqual(Double(reloaded.recipe(for: destA).grade.exposure), 0.7, accuracy: 0.0001)
        XCTAssertEqual(reloaded.rating(for: destB), .ng)
        XCTAssertEqual(reloaded.starRating(for: destB), 1)
        XCTAssertEqual(reloaded.colorTag(for: destB), .sky)
        XCTAssertEqual(Double(reloaded.recipe(for: destB).grade.exposure), -0.4, accuracy: 0.0001)

        XCTAssertEqual(reloaded.rating(for: unrelated), .keep)
        XCTAssertEqual(reloaded.starRating(for: unrelated), 5)
        XCTAssertEqual(reloaded.colorTag(for: unrelated), .emerald)
        XCTAssertEqual(Double(reloaded.recipe(for: unrelated).grade.exposure), 0.2, accuracy: 0.0001)

        XCTAssertEqual(reloaded.cardRecord(for: a.cacheIdentity)?.rating, .circle)
        XCTAssertEqual(reloaded.cardRecord(for: b.cacheIdentity)?.rating, .ng)

        let scannedShoot = PhotoStudio.scan(folder: shootFolder, store: reloaded)
        XCTAssertEqual(scannedShoot.count, 2)
        XCTAssertEqual(Set(scannedShoot.map(\.rating)), [.circle, .ng])
        for item in scannedShoot {
            let expectedExposure = item.url.lastPathComponent == "P1010001.JPG" ? 0.7 : -0.4
            XCTAssertEqual(Double(reloaded.recipe(for: item.url).grade.exposure), expectedExposure, accuracy: 0.0001)
        }
    }

    func testLocalPhotoScanAndCacheIsolateDuplicateFilenamesByPath() throws {
        let root = try makeTempDir("local-dupes")
        let folder101 = root.appendingPathComponent("DCIM/101_PANA", isDirectory: true)
        let folder102 = root.appendingPathComponent("DCIM/102_PANA", isDirectory: true)
        let jpg1 = folder101.appendingPathComponent("P1010001.JPG")
        let jpg2 = folder102.appendingPathComponent("P1010001.JPG")
        let bytes = makeJPEG(width: 64, height: 48, r: 90, g: 90, b: 90)
        try writeBytes(bytes, to: jpg1)
        try writeBytes(bytes, to: jpg2)

        let storeURL = root.appendingPathComponent("photo-studio.json")
        let store = PhotoStore(url: storeURL)
        let report = PhotoStudio.scanReport(folder: root, store: store)
        XCTAssertEqual(report.filesSeen, 2)
        XCTAssertEqual(report.items.count, 2, "same name+size in separate DCIM folders must not be deduped")
        XCTAssertEqual(report.duplicates, 0)

        var recipe1 = PhotoRecipe()
        recipe1.grade.exposure = 0.6
        var recipe2 = PhotoRecipe()
        recipe2.grade.exposure = -0.5
        store.setRating(.circle, for: jpg1)
        store.setStarRating(4, for: jpg1)
        store.setColorTag(.rose, for: jpg1)
        store.setRecipe(recipe1, for: jpg1)
        store.setRating(.ng, for: jpg2)
        store.setStarRating(2, for: jpg2)
        store.setColorTag(.sky, for: jpg2)
        store.setRecipe(recipe2, for: jpg2)

        let reloaded = PhotoStore(url: storeURL)
        XCTAssertEqual(reloaded.rating(for: jpg1), .circle)
        XCTAssertEqual(reloaded.starRating(for: jpg1), 4)
        XCTAssertEqual(reloaded.colorTag(for: jpg1), .rose)
        XCTAssertEqual(Double(reloaded.recipe(for: jpg1).grade.exposure), 0.6, accuracy: 0.0001)
        XCTAssertEqual(reloaded.rating(for: jpg2), .ng)
        XCTAssertEqual(reloaded.starRating(for: jpg2), 2)
        XCTAssertEqual(reloaded.colorTag(for: jpg2), .sky)
        XCTAssertEqual(Double(reloaded.recipe(for: jpg2).grade.exposure), -0.5, accuracy: 0.0001)

        let rescanned = PhotoStudio.scan(folder: root, store: reloaded)
        XCTAssertEqual(rescanned.count, 2)
        XCTAssertEqual(rescanned.first { $0.url == jpg1 }?.rating, .circle)
        XCTAssertEqual(rescanned.first { $0.url == jpg2 }?.rating, .ng)
    }
}
