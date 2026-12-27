// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

import CoreGraphics
import Foundation
import ImageIO
import UniformTypeIdentifiers
import XCTest
@testable import NuruPlayer

final class ShootCatalogAndCloudSyncTests: XCTestCase {
    private func makeTempDir() throws -> URL {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru_shoot_test_\(UUID().uuidString)", isDirectory: true)
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        return dir
    }

    private func writePng(to url: URL, width: Int, height: Int) throws {
        let cs = CGColorSpaceCreateDeviceRGB()
        guard let ctx = CGContext(
            data: nil, width: width, height: height, bitsPerComponent: 8, bytesPerRow: 0,
            space: cs, bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue
        ), let img = ctx.makeImage(),
           let dest = CGImageDestinationCreateWithURL(url as CFURL, UTType.png.identifier as CFString, 1, nil)
        else {
            XCTFail("Failed to create test PNG")
            return
        }
        ctx.setFillColor(CGColor(red: 0.2, green: 0.4, blue: 0.7, alpha: 1))
        ctx.fill(CGRect(x: 0, y: 0, width: width, height: height))
        CGImageDestinationAddImage(dest, img, nil)
        XCTAssertTrue(CGImageDestinationFinalize(dest))
    }

    func testTenPresetsMatchKioo() {
        XCTAssertEqual(kNuruBuiltInShootPresets.count, 10)
        let wedding = kNuruBuiltInShootPresets.first { $0.id == "wedding" }
        XCTAssertTrue(wedding?.subcategories.contains("Vows & Rings") == true)
        let church = kNuruBuiltInShootPresets.first { $0.id == "church_sabbath" }
        XCTAssertTrue(church?.subcategories.contains("Sabbath School") == true)
        XCTAssertTrue(church?.subcategories.contains("Sermon") == true)
    }

    func testTimeOfDayBucketsCoverFullDay() {
        let cal = Calendar(identifier: .gregorian)
        func date(_ h: Int) -> Date {
            cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: h, minute: 30))!
        }
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(5), calendar: cal), .dawn)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(9), calendar: cal), .morning)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(12), calendar: cal), .midday)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(15), calendar: cal), .afternoon)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(17), calendar: cal), .goldenHour)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(19), calendar: cal), .evening)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(23), calendar: cal), .night)
        XCTAssertEqual(NuruTimeOfDayBucket.from(date: date(2), calendar: cal), .night)
    }

    func testGroupingByDatePartOfDayHourShootAndGenre() throws {
        let cal = Calendar.current
        let dMorning = cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 9, minute: 15))!
        let dGolden = cal.date(from: DateComponents(year: 2026, month: 12, day: 27, hour: 17, minute: 45))!

        let items = [
            MediaItem(
                url: URL(fileURLWithPath: "/tmp/P1.JPG"), kind: .photo,
                captureDate: dMorning, session: "2026-12-27", aspect: "4:5",
                lens: "35mm", rating: .circle, colorTag: nil
            ),
            MediaItem(
                url: URL(fileURLWithPath: "/tmp/P2.JPG"), kind: .photo,
                captureDate: dGolden, session: "2026-12-27", aspect: "16:9",
                lens: "35mm", rating: .unrated, colorTag: nil
            ),
        ]

        var catalog = KiooShootCatalog()
        catalog.startShoot(
            presetId: "wedding", name: "Sarah & John", parentEvent: "December Weekend",
            dayLabel: "Day 2", nowMs: Int64(dMorning.timeIntervalSince1970 * 1000) - 10_000
        )
        catalog.tag(fileNames: ["P2.JPG"], shootId: catalog.activeShootId, subcategory: "Golden Hour Portraits", genre: .landscapes)

        XCTAssertEqual(MediaPoolOrganizer.groups(items: items, by: .calendarDate).count, 1)
        XCTAssertEqual(MediaPoolOrganizer.groups(items: items, by: .partOfDay).count, 2)
        XCTAssertEqual(MediaPoolOrganizer.groups(items: items, by: .hourOfDay).count, 2)
        let shootGroups = MediaPoolOrganizer.groups(items: items, by: .shootChapter, shootCatalog: catalog)
        XCTAssertEqual(shootGroups.count, 2)
        let genreGroups = MediaPoolOrganizer.groups(items: items, by: .genre, shootCatalog: catalog)
        XCTAssertTrue(Set(genreGroups.map(\.title)).isSuperset(of: ["Portraits", "Landscapes"]))

        let byName = MediaPoolOrganizer.sorted(items, by: .name)
        XCTAssertEqual(byName.map(\.name), ["P1.JPG", "P2.JPG"])
        let byNewest = MediaPoolOrganizer.sorted(items, by: .newest)
        XCTAssertEqual(byNewest.map(\.name), ["P2.JPG", "P1.JPG"])
    }

    func testCloudSyncWritesOriginalAndWebJpegAndSkipsDuplicates() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = dir.appendingPathComponent("KIOO_edit_001.png")
        try writePng(to: src, width: 2600, height: 1800)
        let syncRoot = dir.appendingPathComponent("CloudSync", isDirectory: true)

        let item = MediaItem(
            url: src, kind: .photo, captureDate: Date(timeIntervalSince1970: 1_798_300_000),
            session: "2026-12-27", aspect: "3:2 Open Gate", lens: "35mm", rating: .circle, colorTag: nil
        )
        let first = try NuruCloudSyncExporter.sync(
            items: [item], to: syncRoot, rule: .picksAndEdits,
            layout: .shootSubcategory, rendition: .both
        )
        XCTAssertEqual(first.synced, 1)
        XCTAssertEqual(first.failed, 0)

        let second = try NuruCloudSyncExporter.sync(
            items: [item], to: syncRoot, rule: .picksAndEdits,
            layout: .shootSubcategory, rendition: .both
        )
        XCTAssertEqual(second.synced, 0)
        XCTAssertGreaterThanOrEqual(second.skipped, 1)

        // Verify scan() ignores CloudSync copies.
        let scanned = MediaPoolOrganizer.scan(folder: dir)
        XCTAssertEqual(scanned.map(\.name), ["KIOO_edit_001.png"])

        // Verify generated web JPEG <= 2048px.
        let enumerator = FileManager.default.enumerator(at: syncRoot, includingPropertiesForKeys: nil)
        let webJpeg = enumerator?.compactMap { $0 as? URL }.first { $0.lastPathComponent.hasSuffix("_web.jpg") }
        XCTAssertNotNil(webJpeg)
        if let webJpeg, let imgSrc = CGImageSourceCreateWithURL(webJpeg as CFURL, nil),
           let props = CGImageSourceCopyPropertiesAtIndex(imgSrc, 0, nil) as? [CFString: Any] {
            let w = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
            XCTAssertLessThanOrEqual(w, 2048)
            XCTAssertGreaterThan(w, 0)
        }
    }

    func testLoadsShootCatalogFromKiooSessionJson() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        let json = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Sunday",
          "shoot_catalog": {
            "schema": "kioo_shoot_catalog_v1",
            "active_shoot_id": "shoot_1",
            "shoots": [{"id":"shoot_1","name":"Sabbath","preset_id":"church_sabbath","category_label":"Church / Sabbath","parent_event_name":"","day_label":"","created_at_ms":1000,"subcategories":["Sermon"],"active_subcategory":"Sermon","active":true}],
            "chapter_windows": [{"shoot_id":"shoot_1","shoot_name":"Sabbath","parent_event_name":"","category_label":"Church / Sabbath","subcategory":"Sermon","start_ms":1000,"end_ms":5000}],
            "file_tags": {}
          }
        }
        """
        try json.write(to: dir.appendingPathComponent("kioo_session_v1.json"), atomically: true, encoding: .utf8)
        let loaded = KiooShootCatalog.loadFromShootFolder(dir)
        XCTAssertEqual(loaded?.activeShoot?.name, "Sabbath")
        XCTAssertEqual(loaded?.chapterWindows.first?.subcategory, "Sermon")
    }

    func testKiooColorAndCustomLabelsReachNuruBins() throws {
        let dir = try makeTempDir()
        defer { try? FileManager.default.removeItem(at: dir) }
        try writePng(to: dir.appendingPathComponent("P1.png"), width: 40, height: 30)
        try writePng(to: dir.appendingPathComponent("P2.png"), width: 40, height: 30)
        let json = """
        {
          "schema": "kioo_session_v1",
          "session_name": "Label Day",
          "shoot_catalog": {
            "schema": "kioo_shoot_catalog_v1",
            "active_shoot_id": "shoot_1",
            "shoots": [{"id":"shoot_1","name":"Sabbath","preset_id":"church_sabbath","category_label":"Church / Sabbath","parent_event_name":"","day_label":"","created_at_ms":1000,"subcategories":["Sermon"],"active_subcategory":"Sermon","active":true}],
            "chapter_windows": [{"shoot_id":"shoot_1","shoot_name":"Sabbath","parent_event_name":"","category_label":"Church / Sabbath","subcategory":"Sermon","start_ms":1000,"end_ms":5000}],
            "file_tags": {
              "P1.png": {"file_name":"P1.png","shoot_id":"shoot_1","shoot_name":"Sabbath","parent_event_name":"","category_label":"Church / Sabbath","subcategory":"Sermon","genre":"portraits","manual_override":true,"color_label":"red","custom_label":"Hero"}
            }
          }
        }
        """
        try json.write(to: dir.appendingPathComponent("kioo_session_v1.json"), atomically: true, encoding: .utf8)
        let catalog = try XCTUnwrap(KiooShootCatalog.loadFromShootFolder(dir))
        XCTAssertEqual(catalog.fileTags["P1.png"]?.colorTag, .rose)
        XCTAssertEqual(catalog.fileTags["P1.png"]?.customLabel, "Hero")
        let scanned = MediaPoolOrganizer.scan(folder: dir, shootCatalog: catalog)
        XCTAssertEqual(scanned.first { $0.name == "P1.png" }?.colorTag, .rose)
        XCTAssertNil(scanned.first { $0.name == "P2.png" }?.colorTag)
        let colorBins = MediaPoolOrganizer.groups(items: scanned, by: .colorTag, shootCatalog: catalog)
        XCTAssertEqual(colorBins.first { $0.id == "rose" }?.items.map(\.name), ["P1.png"])
        let shootBins = MediaPoolOrganizer.groups(items: scanned, by: .shootChapter, shootCatalog: catalog)
        XCTAssertTrue(shootBins.contains { $0.title.contains("Sermon") && $0.title.contains("Hero") })
        let genreBins = MediaPoolOrganizer.groups(items: scanned, by: .genre, shootCatalog: catalog)
        XCTAssertEqual(genreBins.first { $0.title == "Portraits" }?.items.map(\.name), ["P1.png"])
    }
}
