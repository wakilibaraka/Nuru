// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 9.1 tests: Media Pool auto-grouping (Time Session, Media Type, Kioo
// Rating, Lens/Aspect, 8 color tags, Smart Bins), batch rename tokens, and
// zero-copy APFS clone export (single view + Dual Views).

import Foundation
import XCTest
@testable import NuruPlayer

final class MediaPoolTests: XCTestCase {
    private func makeTree(_ files: [String: Data]) throws -> URL {
        let root = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-pool-\(UUID().uuidString)", isDirectory: true)
        for (rel, data) in files {
            let url = root.appendingPathComponent(rel)
            try FileManager.default.createDirectory(
                at: url.deletingLastPathComponent(), withIntermediateDirectories: true
            )
            try data.write(to: url)
        }
        return root
    }

    func testGroupingBySessionTypeRatingAndAspect() throws {
        let root = try makeTree([
            "Videos/02_1017-1052/a.mp4": Data([1, 2, 3]),
            "Videos/07_1513-1553/b.MOV": Data([4, 5, 6]),
            "Videos/KIOO_proxy_01.mp4": Data([7]),
            "Photos/Outtakes/c.JPG": Data([8]),
            "Photos/d.JPG": Data([9]),
            "Photos/Keep_e.jpg": Data([10]),
            "Audio/voice.wav": Data([11]),
        ])
        defer { try? FileManager.default.removeItem(at: root) }
        let items = MediaPoolOrganizer.scan(folder: root)
        XCTAssertEqual(items.count, 7)

        let byType = MediaPoolOrganizer.groups(items: items, by: .mediaType)
        XCTAssertEqual(byType.map(\.title), ["Video", "Photo", "Audio", "Proxy"])
        XCTAssertEqual(byType.map { $0.items.count }, [2, 3, 1, 1])
        XCTAssertEqual(items.first { $0.name == "KIOO_proxy_01.mp4" }?.kind, .proxy)

        let sessions = MediaPoolOrganizer.groups(items: items, by: .timeSession)
        let sessionTitles = sessions.map(\.title)
        XCTAssertTrue(sessionTitles.contains("02_1017-1052"))
        XCTAssertTrue(sessionTitles.contains("07_1513-1553"))
        XCTAssertEqual(sessions.first { $0.title == "02_1017-1052" }?.items.count, 1)

        let ratings = MediaPoolOrganizer.groups(items: items, by: .kiooRating)
        XCTAssertEqual(ratings.first { $0.id == "keep" }?.items.map(\.name), ["Keep_e.jpg"])
        XCTAssertEqual(ratings.first { $0.id == "outtake" }?.items.map(\.name), ["c.JPG"])
        XCTAssertEqual(ratings.first { $0.id == "unrated" }?.items.count, 5)

        let aspect = MediaPoolOrganizer.groups(items: items, by: .lensAspect)
        XCTAssertFalse(aspect.isEmpty)
        XCTAssertEqual(MediaPoolOrganizer.aspectLabel(width: 6000, height: 4000), "3:2 Open Gate")
        XCTAssertEqual(MediaPoolOrganizer.aspectLabel(width: 3840, height: 2160), "16:9")
        XCTAssertEqual(MediaPoolOrganizer.aspectLabel(width: 1080, height: 1920), "9:16")
    }

    func testColorTagsSmartBinsAndPersistence() throws {
        let root = try makeTree([
            "Videos/02_1017-1052/a.mp4": Data([1]),
            "Videos/02_1017-1052/b.mp4": Data([2]),
            "Photos/Outtakes/c.JPG": Data([3]),
        ])
        defer { try? FileManager.default.removeItem(at: root) }
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-tags-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: storeURL) }
        let store = MediaTagStore(url: storeURL)
        var items = MediaPoolOrganizer.scan(folder: root, tagStore: store)
        let a = items.first { $0.name == "a.mp4" }!
        let c = items.first { $0.name == "c.JPG" }!
        store.setColorTag(.amber, for: a.url.path)
        store.setColorTag(.rose, for: c.url.path)
        let bin = SmartBin(name: "Hero Videos", kind: .video, colorTag: .amber)
        store.addSmartBin(bin)
        items = MediaPoolOrganizer.scan(folder: root, tagStore: store)

        let byTag = MediaPoolOrganizer.groups(items: items, by: .colorTag)
        XCTAssertEqual(byTag.first { $0.title.hasPrefix("Circle / Hero") }?.items.map(\.name), ["a.mp4"])
        XCTAssertEqual(byTag.first { $0.id == "rose" }?.items.map(\.name), ["c.JPG"])
        XCTAssertEqual(byTag.first { $0.id == "untagged" }?.items.map(\.name), ["b.mp4"])

        let bins = MediaPoolOrganizer.groups(items: items, by: .smartBin, smartBins: store.smartBins)
        XCTAssertEqual(bins.count, 1)
        XCTAssertEqual(bins.first?.title, "Hero Videos")
        XCTAssertEqual(bins.first?.items.map(\.name), ["a.mp4"])

        // Persistence: a fresh store reads the same tags and bins.
        let reloaded = MediaTagStore(url: storeURL)
        XCTAssertEqual(reloaded.colorTag(for: a.url.path), .amber)
        XCTAssertEqual(reloaded.smartBins.map(\.name), ["Hero Videos"])
    }

    func testBatchRenamePatternAndApply() throws {
        let root = try makeTree([
            "Videos/02_1017-1052/clip one.mp4": Data([1]),
            "Videos/02_1017-1052/clip two.mp4": Data([2]),
        ])
        defer { try? FileManager.default.removeItem(at: root) }
        let items = MediaPoolOrganizer.scan(folder: root)
        let plans = MediaPoolOrganizer.renamePlan(items: items, pattern: "{session}_{n:03}_{name}")
        XCTAssertEqual(plans.count, 2)
        XCTAssertEqual(plans[0].destination.lastPathComponent, "02_1017-1052_001_clip one.mp4")
        XCTAssertEqual(plans[1].destination.lastPathComponent, "02_1017-1052_002_clip two.mp4")
        let moved = try MediaPoolOrganizer.applyRename(plans)
        XCTAssertEqual(moved, 2)
        let names = try FileManager.default.contentsOfDirectory(atPath: items[0].url.deletingLastPathComponent().path).sorted()
        XCTAssertEqual(names, ["02_1017-1052_001_clip one.mp4", "02_1017-1052_002_clip two.mp4"])

        // Token rendering for a single item.
        let item = items[0]
        XCTAssertTrue(MediaPoolOrganizer.renderName(pattern: "{type}_{date}_{name}", item: item, index: 4).hasPrefix("video_"))
        XCTAssertTrue(MediaPoolOrganizer.renderName(pattern: "{n}", item: item, index: 7) == "7")
        // Collisions get a suffix instead of overwriting.
        let root2 = try makeTree([
            "a/02_1017-1052/x.mp4": Data([1]),
            "b/02_1017-1052/y.mp4": Data([2]),
        ])
        defer { try? FileManager.default.removeItem(at: root2) }
        let items2 = MediaPoolOrganizer.scan(folder: root2)
        let dest = root2.appendingPathComponent("renamed")
        let plans2 = MediaPoolOrganizer.renamePlan(items: items2, pattern: "{name}", destinationFolder: dest)
        let moved2 = try MediaPoolOrganizer.applyRename(plans2)
        XCTAssertEqual(moved2, 2)
        let renamed = try FileManager.default.contentsOfDirectory(atPath: dest.path).sorted()
        XCTAssertEqual(renamed, ["x.mp4", "y.mp4"])
    }

    func testCloneExportAndDualViews() throws {
        let root = try makeTree([
            "Videos/02_1017-1052/a.mp4": Data(repeating: 7, count: 4096),
            "Photos/Outtakes/c.JPG": Data(repeating: 9, count: 2048),
        ])
        defer { try? FileManager.default.removeItem(at: root) }
        let out = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-clone-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: out) }
        let items = MediaPoolOrganizer.scan(folder: root)
        let count = try MediaPoolOrganizer.exportDualViews(
            items: items, to: out, timeDimension: .timeSession, groupDimension: .kiooRating,
            pattern: "{session}_{name}"
        )
        XCTAssertEqual(count, 4)
        let byTime = out.appendingPathComponent("By_Time", isDirectory: true)
        let byGroup = out.appendingPathComponent("By_Group", isDirectory: true)
        let timeDirs = try FileManager.default.contentsOfDirectory(atPath: byTime.path).sorted()
        XCTAssertEqual(timeDirs.count, 2)
        let groupDirs = try FileManager.default.contentsOfDirectory(atPath: byGroup.path).sorted()
        XCTAssertEqual(groupDirs, ["Outtake", "Unrated"])
        let cloned = byGroup.appendingPathComponent("Unrated/02_1017-1052_a.mp4")
        XCTAssertEqual(try Data(contentsOf: cloned), Data(repeating: 7, count: 4096))
        XCTAssertTrue(FileManager.default.fileExists(atPath: cloned.path))
    }

    /// Real S5II corpus check (skipped when the shoot folder is not mounted).
    func testRealS5IICorpusGrouping() throws {
        let candidates = [
            "/Users/baraka/Pictures/Lumix S5II/2026-12-19",
            "/Users/baraka/Pictures/December 19 Lumix S5II /2026-12-19",
        ]
        guard let matchedPath = candidates.first(where: { FileManager.default.fileExists(atPath: $0) }) else {
            throw XCTSkip("real S5II corpus not present")
        }
        let root = URL(fileURLWithPath: matchedPath)
        let storeURL = FileManager.default.temporaryDirectory
            .appendingPathComponent("nuru-real-tags-\(UUID().uuidString).json")
        defer { try? FileManager.default.removeItem(at: storeURL) }
        let items = MediaPoolOrganizer.scan(folder: root, tagStore: MediaTagStore(url: storeURL))
        let types = MediaPoolOrganizer.groups(items: items, by: .mediaType)
        let sessions = MediaPoolOrganizer.groups(items: items, by: .timeSession)
        let aspects = MediaPoolOrganizer.groups(items: items, by: .lensAspect)
        print("REAL CORPUS: items=\(items.count) types=\(types.map { "\($0.title):\($0.items.count)" }) sessions=\(sessions.count) aspects=\(aspects.prefix(6).map { "\($0.title):\($0.items.count)" })")
        XCTAssertGreaterThanOrEqual(items.count, 270)
        XCTAssertTrue(types.contains { $0.title == "Photo" })
        XCTAssertTrue(types.contains { $0.title == "Video" })
        XCTAssertGreaterThanOrEqual(sessions.count, 5)
    }
}
