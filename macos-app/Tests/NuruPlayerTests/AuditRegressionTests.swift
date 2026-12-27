// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky

import Foundation
import Network
import XCTest
@testable import NuruPlayer

final class AuditRegressionTests: XCTestCase {
    func testSessionStoreSnapshotPruningKeepsNewestAndOverwritesSameSecond() throws {
        let fm = FileManager.default
        let dir = SessionStore.snapshotsDirectory
        let recovery = SessionStore.recoveryProjectURL
        let backupDir = fm.temporaryDirectory.appendingPathComponent("nuru-snap-backup-\(UUID().uuidString)")
        let hadRecovery = fm.fileExists(atPath: recovery.path)
        let hadSnaps = fm.fileExists(atPath: dir.path)
        try fm.createDirectory(at: backupDir, withIntermediateDirectories: true)
        if hadRecovery { try fm.copyItem(at: recovery, to: backupDir.appendingPathComponent("session.pfilm")) }
        if hadSnaps { try fm.copyItem(at: dir, to: backupDir.appendingPathComponent("snapshots")) }
        defer {
            try? fm.removeItem(at: dir)
            if hadSnaps { try? fm.copyItem(at: backupDir.appendingPathComponent("snapshots"), to: dir) }
            if hadRecovery {
                try? fm.removeItem(at: recovery)
                try? fm.copyItem(at: backupDir.appendingPathComponent("session.pfilm"), to: recovery)
            } else {
                try? fm.removeItem(at: recovery)
            }
            try? fm.removeItem(at: backupDir)
        }

        try? fm.removeItem(at: dir)
        SessionStore.ensureDirectory(dir)
        try Data("active".utf8).write(to: recovery, options: .atomic)
        // Seed 4 old snapshots.
        for stamp in [100, 101, 102, 103] {
            try Data("old-\(stamp)".utf8).write(to: dir.appendingPathComponent("snapshot-\(stamp).pfilm"))
        }
        // Save a brand-new snapshot retaining 3: newest must stay, oldest (100, 101) must go.
        let saved = SessionStore.saveSnapshot(retaining: 3)
        XCTAssertNotNil(saved)
        XCTAssertTrue(fm.fileExists(atPath: saved!.path), "newest snapshot must not be pruned")
        let remaining = SessionStore.snapshotFiles().map(\.stamp)
        XCTAssertEqual(remaining.count, 3)
        XCTAssertFalse(remaining.contains(100))
        XCTAssertFalse(remaining.contains(101))
        XCTAssertTrue(remaining.contains(102))
        XCTAssertTrue(remaining.contains(103))

        // Same-second overwrite succeeds instead of returning nil.
        XCTAssertNotNil(SessionStore.saveSnapshot(retaining: 3))
    }

    func testCloneFileSameFileAndSafeNameAndRenderNameCap() throws {
        let dir = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-clone-test-\(UUID().uuidString)")
        try FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        defer { try? FileManager.default.removeItem(at: dir) }

        let src = dir.appendingPathComponent("IMG_001.JPG")
        try Data("hello-photo".utf8).write(to: src)
        // Self-copy must keep the original intact.
        XCTAssertTrue(MediaPoolOrganizer.cloneFile(from: src, to: src))
        XCTAssertEqual(try Data(contentsOf: src), Data("hello-photo".utf8))

        // Case-variant self-copy on case-insensitive APFS must keep the original intact.
        let lower = dir.appendingPathComponent("img_001.jpg")
        XCTAssertTrue(MediaPoolOrganizer.cloneFile(from: src, to: lower))
        XCTAssertEqual(try Data(contentsOf: src), Data("hello-photo".utf8))

        // safeName blocks traversal segments.
        XCTAssertEqual(MediaPoolOrganizer.safeName(".."), "Untagged")
        XCTAssertEqual(MediaPoolOrganizer.safeName("."), "Untagged")
        XCTAssertEqual(MediaPoolOrganizer.safeName("a/b\\c:d"), "a-b-c-d")

        // renderName caps {n:width} so huge widths never OOM.
        let item = MediaItem(
            url: src, kind: .photo, captureDate: nil, session: "S01",
            aspect: "3:2", lens: nil, rating: .unrated
        )
        let rendered = MediaPoolOrganizer.renderName(pattern: "shot_{n:999999999}", item: item, index: 7)
        XCTAssertEqual(rendered, "shot_000000000007")
    }

    func testKiooLanServerRejectsUnauthorizedAndExternalIPs() async throws {
        XCTAssertFalse(KiooLanServer.isSafeLocalIP(""))
        XCTAssertFalse(KiooLanServer.isSafeLocalIP("8.8.8.8"))
        XCTAssertTrue(KiooLanServer.isSafeLocalIP("127.0.0.1"))

        let inbox = FileManager.default.temporaryDirectory.appendingPathComponent("nuru-lan-sec-\(UUID().uuidString)")
        defer { try? FileManager.default.removeItem(at: inbox) }
        let server = KiooLanServer(inboxDir: inbox, token: "123456", advertiseBonjour: false)
        try server.start(port: 0)
        defer { server.stop() }

        var req = URLRequest(url: URL(string: "http://127.0.0.1:\(server.port)/kioo/session")!)
        req.httpMethod = "POST"
        req.setValue("wrong", forHTTPHeaderField: "X-Nuru-Token")
        req.httpBody = Data("{}".utf8)
        let (_, resp) = try await URLSession.shared.data(for: req)
        XCTAssertEqual((resp as? HTTPURLResponse)?.statusCode, 401)
    }

    func testVideoExporterCancellationFlag() {
        let flag = ExportCancelFlag()
        XCTAssertFalse(flag.isCancelled)
        flag.cancel()
        XCTAssertTrue(flag.isCancelled)
    }
}
