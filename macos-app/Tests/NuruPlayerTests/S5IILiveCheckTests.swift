// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Read-only live check against a connected Lumix S5II card in USB Storage mode.
// Skips when /Volumes/LUMIX is not mounted. Never writes to the card.

import CoreGraphics
import Foundation
import ImageIO
import XCTest
import NuruPlayer

final class S5IILiveCheckTests: XCTestCase {
    private struct FileState: Equatable {
        let size: Int64
        let modified: Date?
    }

    private func snapshot(_ root: URL) -> [String: FileState] {
        var out: [String: FileState] = [:]
        let keys: [URLResourceKey] = [.isRegularFileKey, .fileSizeKey, .contentModificationDateKey]
        guard let enumerator = FileManager.default.enumerator(
            at: root, includingPropertiesForKeys: keys,
            options: [.skipsHiddenFiles, .skipsPackageDescendants]
        ) else { return out }
        for case let url as URL in enumerator {
            guard let values = try? url.resourceValues(forKeys: Set(keys)),
                  values.isRegularFile == true else { continue }
            out[url.path] = FileState(
                size: Int64(values.fileSize ?? 0),
                modified: values.contentModificationDate
            )
        }
        return out
    }

    private func currentRSSBytes() -> UInt64 {
        var usage = rusage()
        getrusage(RUSAGE_SELF, &usage)
        return UInt64(max(usage.ru_maxrss, 0))
    }

    func testS5IIConnectedCardReadOnlyLiveCheck() throws {
        let fm = FileManager.default
        let dcim = URL(fileURLWithPath: "/Volumes/LUMIX/DCIM", isDirectory: true)
        guard fm.fileExists(atPath: dcim.path) else {
            throw XCTSkip("S5II card not mounted at /Volumes/LUMIX")
        }

        // 1. Volume detection + DCIM folder tree.
        let volumes = CardVolumes.mountedRemovable()
        let volume = try XCTUnwrap(volumes.first { $0.name == "LUMIX" }, "LUMIX volume not detected")
        XCTAssertTrue(volume.folders.contains { $0.relativePath == "DCIM/101_PANA" })
        print("LIVE_VOLUME name=\(volume.name) readOnly=\(volume.isReadOnly) removable=\(volume.isRemovable) ejectable=\(volume.isEjectable) total=\(volume.totalBytes) free=\(volume.freeBytes) used=\(volume.usedBytes) folders=\(volume.folders.map(\.relativePath).joined(separator: ","))")

        let before = snapshot(dcim)
        XCTAssertFalse(before.isEmpty, "card DCIM should not be empty")

        // 2. Scan counts + RAW+JPG pairs.
        let checkRoot = URL(fileURLWithPath: "/tmp/nuru-s5ii-livecheck", isDirectory: true)
        let storeURL = URL(fileURLWithPath: "/tmp/nuru-s5ii-livecheck-store.json")
        try? fm.removeItem(at: storeURL)
        let store = PhotoStore(url: storeURL)
        let folder = try XCTUnwrap(volume.folders.first)
        let scan = CardVolumeScanner.scan(folder: folder.url, store: store, readOnly: true)
        XCTAssertGreaterThan(scan.items.count, 0)
        XCTAssertEqual(scan.pairCount, scan.items.filter(\.hasRAWPlusJPG).count)
        print("LIVE_SCAN folder=\(folder.relativePath) filesSeen=\(scan.filesSeen) items=\(scan.items.count) JPG=\(scan.jpgCount) RW2=\(scan.rawCount) pairs=\(scan.pairCount) skippedOther=\(scan.skippedOther)")

        // 3. Real EXIF sample.
        let sample = try XCTUnwrap(scan.items.first)
        let meta = try XCTUnwrap(PhotoStudio.exifMetadata(for: sample.url), "EXIF parse failed")
        XCTAssertFalse((meta.lens ?? "").isEmpty, "lens should parse")
        XCTAssertGreaterThan(meta.focalLength ?? 0, 0)
        XCTAssertGreaterThan(meta.aperture ?? 0, 0)
        XCTAssertGreaterThan(meta.exposureTime ?? 0, 0)
        XCTAssertGreaterThan(meta.iso ?? 0, 0)
        XCTAssertNotNil(meta.captureDate)
        XCTAssertGreaterThan(meta.width, 0)
        XCTAssertGreaterThan(meta.height, 0)
        print("LIVE_EXIF file=\(sample.name) camera=\(meta.camera ?? "?") lens=\(meta.lens ?? "?") focal=\(meta.focalText) aperture=\(meta.apertureText) shutter=\(meta.shutterText) iso=\(meta.isoText) date=\(meta.captureDate ?? "?") size=\(meta.width)x\(meta.height) type=\(sample.fileTypeLabel)")
        XCTAssertEqual(sample.lens ?? "", meta.lens ?? "")
        XCTAssertEqual(sample.iso ?? 0, meta.iso ?? 0, accuracy: 0.5)
        XCTAssertNotNil(sample.capturedAt)

        // 4. Thumbnail extraction speed and bounded memory.
        let thumbs = PhotoThumbnailCache()
        let sampleCount = min(60, scan.items.count)
        let rssBefore = currentRSSBytes()
        let start = Date()
        var extracted = 0
        var maxEdge = 0
        for item in scan.items.prefix(sampleCount) {
            autoreleasepool {
                if let image = thumbs.loadSync(url: item.url, maxPixelSize: 240) {
                    extracted += 1
                    maxEdge = max(maxEdge, max(image.width, image.height))
                }
            }
        }
        let elapsed = Date().timeIntervalSince(start)
        let rssAfter = currentRSSBytes()
        let rssDelta = Int64(rssAfter) - Int64(rssBefore)
        XCTAssertEqual(extracted, sampleCount, "all embedded previews should load")
        XCTAssertLessThanOrEqual(maxEdge, 240)
        XCTAssertLessThan(elapsed, 15.0, "thumbnail extraction should use embedded previews")
        XCTAssertLessThan(rssDelta, 300 * 1024 * 1024, "thumbnail memory must stay bounded")
        print(String(format: "LIVE_THUMBS count=%d elapsed=%.3fs avg=%.1fms maxEdge=%d rssDeltaBytes=%lld cacheCountLimit=600 cacheCostLimitBytes=100663296", sampleCount, elapsed, elapsed / Double(max(sampleCount, 1)) * 1000, maxEdge, rssDelta))

        // 5. Non-destructive grade + JPEG export to /tmp (card stays read-only).
        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.7
        recipe.grade.temperature = 12
        recipe.grade.contrast = 8
        store.setRating(.circle, for: sample.url)
        store.setStarRating(4, for: sample.url)
        store.setColorTag(.rose, for: sample.url)
        store.setRecipe(recipe, for: sample.url)
        XCTAssertEqual(store.recipe(for: sample.url).grade.exposure, 0.7, accuracy: 0.0001)

        guard let metal = try? MetalFrameRenderer() else {
            throw XCTSkip("Metal device unavailable for live export check")
        }
        let renderer = PhotoStudioRenderer(renderer: metal)
        try? fm.removeItem(at: checkRoot)
        let exportFolder = checkRoot.appendingPathComponent("export", isDirectory: true)
        let outcome = PhotoStudioExport.exportBatch(
            urls: [sample.url], store: store, renderer: renderer, to: exportFolder,
            format: .jpeg, maxDimension: 2048, quality: 0.9
        )
        XCTAssertEqual(outcome.count, 1, "errors: \(outcome.errors)")
        XCTAssertTrue(outcome.errors.isEmpty)
        let outURL = exportFolder.appendingPathComponent(
            sample.url.deletingPathExtension().lastPathComponent + ".jpg"
        )
        let attrs = try fm.attributesOfItem(atPath: outURL.path)
        let outBytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        XCTAssertGreaterThan(outBytes, 0)
        let source = try XCTUnwrap(CGImageSourceCreateWithURL(outURL as CFURL, nil))
        let props = try XCTUnwrap(CGImageSourceCopyPropertiesAtIndex(source, 0, nil) as? [CFString: Any])
        let outW = (props[kCGImagePropertyPixelWidth] as? NSNumber)?.intValue ?? 0
        let outH = (props[kCGImagePropertyPixelHeight] as? NSNumber)?.intValue ?? 0
        XCTAssertGreaterThan(outW, 0)
        XCTAssertGreaterThan(outH, 0)
        print("LIVE_EXPORT path=\(outURL.path) bytes=\(outBytes) dimensions=\(outW)x\(outH) format=jpeg gradeExposure=0.7")

        // 6. Card must be 100% unmodified (same files, sizes, mtimes).
        let after = snapshot(dcim)
        XCTAssertEqual(before, after, "S5II card was modified during the live check!")
        print("LIVE_CARD_UNMODIFIED files=\(after.count) unchanged=\(before == after)")
    }


    // MARK: - Read-only S5II video browser live check

    func testS5IIVideoBrowserReadOnlyLiveCheck() throws {
        let fm = FileManager.default
        let dcim = URL(fileURLWithPath: "/Volumes/LUMIX/DCIM", isDirectory: true)
        guard fm.fileExists(atPath: dcim.path) else {
            throw XCTSkip("S5II card not mounted at /Volumes/LUMIX")
        }
        let volume = try XCTUnwrap(
            CardVolumes.mountedRemovable().first { $0.name == "LUMIX" },
            "LUMIX volume not detected"
        )
        XCTAssertTrue(volume.isReadOnly, "S5II card must report read-only")
        let folder = try XCTUnwrap(
            volume.folders.first { $0.relativePath.contains("_PANA") } ?? volume.folders.first
        )
        let before = snapshot(dcim)

        let storeURL = URL(fileURLWithPath: "/tmp/nuru-s5ii-video-livecheck-store.json")
        try? fm.removeItem(at: storeURL)
        let store = PhotoStore(url: storeURL)
        let scan = CardVideoScanner.scan(folder: folder.url, store: store, readOnly: true)
        XCTAssertGreaterThan(scan.filesSeen, 0, "no .MOV/.MP4 clips found on S5II card")
        XCTAssertGreaterThan(scan.clips.count, 0, "video metadata probe returned no clips")
        XCTAssertEqual(scan.clips.count, scan.filesSeen - scan.skipped)
        let movClips = scan.clips.filter { $0.url.pathExtension.lowercased() == "mov" }
        XCTAssertFalse(movClips.isEmpty, "no .MOV clips found on S5II card")
        let fourK = scan.clips.filter { $0.width >= 3840 && $0.height >= 2160 }
        let sixK = scan.clips.filter { $0.resolutionLabel == "6K Open Gate" }
        print("LIVE_VIDEO_SCAN folder=\(folder.relativePath) filesSeen=\(scan.filesSeen) clips=\(scan.clips.count) MOV=\(movClips.count) MP4=\(scan.clips.count - movClips.count) fourK=\(fourK.count) sixKOpenGate=\(sixK.count) skipped=\(scan.skipped)")

        let sample = scan.clips.first { $0.fps >= 50 } ?? scan.clips[0]
        XCTAssertGreaterThan(sample.width, 0)
        XCTAssertGreaterThan(sample.height, 0)
        XCTAssertGreaterThan(sample.fps, 0)
        XCTAssertGreaterThan(sample.duration, 0)
        XCTAssertNotEqual(sample.codec, "Unknown")
        XCTAssertFalse(sample.captureDateRaw.isEmpty)
        print("LIVE_VIDEO_META file=\(sample.name) resolution=\(sample.resolutionLabel) dimensions=\(sample.width)x\(sample.height) fps=\(sample.fpsLabel) duration=\(sample.durationLabel) codec=\(sample.codecLabel) bitDepth=\(sample.bitDepth) captureDate=\(sample.captureDateRaw) sizeBytes=\(sample.fileSize)")

        // Poster extraction speed and bounded memory on real card clips.
        CardVideoThumbnails.poster.clear()
        let rssBefore = currentRSSBytes()
        let posterStart = Date()
        let sampleCount = min(60, scan.clips.count)
        var extracted = 0
        var maxEdge = 0
        for clip in scan.clips.prefix(sampleCount) {
            autoreleasepool {
                if let image = try? CardVideoThumbnails.poster.thumbnailSync(
                    url: clip.url,
                    at: CardVideoThumbnails.posterTime(duration: clip.duration)
                ) {
                    extracted += 1
                    maxEdge = max(maxEdge, max(image.width, image.height))
                }
            }
        }
        let posterElapsed = Date().timeIntervalSince(posterStart)
        let rssDelta = Int64(currentRSSBytes()) - Int64(rssBefore)
        XCTAssertGreaterThan(extracted, 0, "poster frame extraction failed for all clips")
        XCTAssertLessThanOrEqual(maxEdge, 240)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.count, CardVideoThumbnails.poster.capacity)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.poster.totalBytes, CardVideoThumbnails.poster.byteBudget)
        XCTAssertLessThan(posterElapsed, 20.0, "video poster extraction should finish quickly")
        XCTAssertLessThan(rssDelta, 300 * 1024 * 1024, "video poster memory must stay bounded")
        print(String(format: "LIVE_VIDEO_POSTERS count=%d extracted=%d elapsed=%.3fs avg=%.1fms maxEdge=%d cacheCount=%d cacheBytes=%d byteBudget=%d rssDeltaBytes=%lld", sampleCount, extracted, posterElapsed, posterElapsed / Double(max(extracted, 1)) * 1000, maxEdge, CardVideoThumbnails.poster.count, CardVideoThumbnails.poster.totalBytes, CardVideoThumbnails.poster.byteBudget, rssDelta))

        // Smallest .MOV: hover-scrub frames + verified offload to /tmp.
        let smallestMOV = try XCTUnwrap(movClips.min { $0.fileSize < $1.fileSize })
        CardVideoThumbnails.scrub.clear()
        let scrubStart = Date()
        var scrubExtracted = 0
        for fraction in [0.15, 0.35, 0.55, 0.75, 0.9] {
            autoreleasepool {
                if let image = try? CardVideoThumbnails.scrub.thumbnailSync(
                    url: smallestMOV.url, at: fraction * smallestMOV.duration
                ), image.width > 0 {
                    scrubExtracted += 1
                }
            }
        }
        let scrubElapsed = Date().timeIntervalSince(scrubStart)
        XCTAssertEqual(scrubExtracted, 5, "hover-scrub frame extraction failed")
        XCTAssertLessThanOrEqual(CardVideoThumbnails.scrub.count, CardVideoThumbnails.scrub.capacity)
        XCTAssertLessThanOrEqual(CardVideoThumbnails.scrub.totalBytes, CardVideoThumbnails.scrub.byteBudget)
        print(String(format: "LIVE_VIDEO_SCRUB file=%@ frames=%d elapsed=%.3fs cacheCount=%d cacheBytes=%d byteBudget=%d", smallestMOV.name, scrubExtracted, scrubElapsed, CardVideoThumbnails.scrub.count, CardVideoThumbnails.scrub.totalBytes, CardVideoThumbnails.scrub.byteBudget))

        let outRoot = URL(fileURLWithPath: "/tmp/nuru-s5ii-video-livecheck", isDirectory: true)
        try? fm.removeItem(at: outRoot)
        let report = CardVideoOffload.offload(
            clips: [smallestMOV], to: outRoot, store: store, rename: false
        )
        XCTAssertEqual(report.copiedFiles, 1, "offload errors: \(report.errors)")
        XCTAssertTrue(report.errors.isEmpty)
        let dest = try XCTUnwrap(report.destinations.first)
        let sourceBytes = Int64((try fm.attributesOfItem(atPath: smallestMOV.url.path)[.size] as? NSNumber)?.int64Value ?? -1)
        let destBytes = Int64((try fm.attributesOfItem(atPath: dest.path)[.size] as? NSNumber)?.int64Value ?? -1)
        XCTAssertEqual(sourceBytes, smallestMOV.fileSize)
        XCTAssertEqual(destBytes, sourceBytes, "written bytes must equal expected bytes")
        XCTAssertEqual(report.copiedBytes, sourceBytes)
        XCTAssertTrue(fm.contentsEqual(atPath: dest.path, andPath: smallestMOV.url.path))
        print("LIVE_VIDEO_OFFLOAD source=\(smallestMOV.name) expectedBytes=\(sourceBytes) writtenBytes=\(destBytes) destination=\(dest.path) verified=\(destBytes == sourceBytes) contentsEqual=true errors=\(report.errors.count)")
        let verifiedBytes = destBytes
        try? fm.removeItem(at: outRoot)
        try? fm.removeItem(at: storeURL)
        print("LIVE_VIDEO_TMP_CLEANUP removed=\(!fm.fileExists(atPath: outRoot.path)) verifiedBytes=\(verifiedBytes)")

        let after = snapshot(dcim)
        XCTAssertEqual(before, after, "S5II card was modified during video live check!")
        print("LIVE_VIDEO_CARD_UNMODIFIED files=\(after.count) unchanged=\(before == after)")
    }
}
