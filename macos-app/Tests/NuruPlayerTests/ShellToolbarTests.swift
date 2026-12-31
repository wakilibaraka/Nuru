// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.4: Top-right Photo/Video + Theme quick-toggle sync,
// gallery grid density/pinch math, and Photo Studio A/B quick-compare tests.

import Foundation
@testable import NuruPlayer
import XCTest

final class ShellToolbarTests: XCTestCase {
    func testPhotoVideoAndThemeQuickToggleSyncWithWorkspacePreset() throws {
        XCTAssertEqual(NuruWorkspacePreset.videoPresets, [.youtube16x9, .socialVertical, .openGate3x2])
        XCTAssertFalse(NuruWorkspacePreset.videoPresets.contains(.photoStudio))

        var prefs = ShellLayoutPreferences()
        XCTAssertFalse(prefs.isPhotoMode)
        XCTAssertEqual(prefs.workspace, .youtube16x9)
        XCTAssertEqual(prefs.activeVideoWorkspace, .youtube16x9)

        // Pick a non-default video workspace, toggle to Photo, then return to Video.
        prefs.selectWorkspace(.socialVertical)
        XCTAssertFalse(prefs.isPhotoMode)
        XCTAssertEqual(prefs.activeVideoWorkspace, .socialVertical)

        prefs.setPhotoMode(true)
        XCTAssertTrue(prefs.isPhotoMode)
        XCTAssertEqual(prefs.workspace, .photoStudio)
        XCTAssertEqual(prefs.activeVideoWorkspace, .socialVertical)

        prefs.setPhotoMode(false)
        XCTAssertFalse(prefs.isPhotoMode)
        XCTAssertEqual(prefs.workspace, .socialVertical)

        // Choosing a video workspace directly while in Photo mode exits Photo mode cleanly.
        prefs.setPhotoMode(true)
        XCTAssertTrue(prefs.isPhotoMode)
        prefs.selectWorkspace(.openGate3x2)
        XCTAssertFalse(prefs.isPhotoMode)
        XCTAssertEqual(prefs.workspace, .openGate3x2)
        XCTAssertEqual(prefs.activeVideoWorkspace, .openGate3x2)

        // Theme quick toggle flips Darkroom Film <-> Warm Paper Light.
        XCTAssertEqual(prefs.themeID, .darkroomFilm)
        prefs.toggleTheme()
        XCTAssertEqual(prefs.themeID, .warmPaperLight)
        prefs.toggleTheme()
        XCTAssertEqual(prefs.themeID, .darkroomFilm)

        // Round-trip persistence & backward-compatible legacy JSON without `lastVideoWorkspace`.
        let suite = "baraka.nuru.tests.toolbar.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        prefs.setPhotoMode(true)
        prefs.toggleTheme()
        prefs.save(to: defaults)

        let reloaded = ShellLayoutPreferences.load(from: defaults)
        XCTAssertTrue(reloaded.isPhotoMode)
        XCTAssertEqual(reloaded.activeVideoWorkspace, .openGate3x2)
        XCTAssertEqual(reloaded.themeID, .warmPaperLight)

        let legacyJSON = #"{"workspace":"photo_studio","themeID":"warm_paper_light"}"#
        let legacy = try JSONDecoder().decode(ShellLayoutPreferences.self, from: Data(legacyJSON.utf8))
        XCTAssertTrue(legacy.isPhotoMode)
        XCTAssertEqual(legacy.activeVideoWorkspace, .youtube16x9)
        XCTAssertEqual(legacy.themeID, .warmPaperLight)
    }

    func testPhotoWorkspaceLayoutAdaptsToWindowSize() {
        let regular = PhotoWorkspaceLayout.forSize(width: 1200, height: 760)
        XCTAssertFalse(regular.compact)
        XCTAssertEqual(regular.gridWidth, 246)
        XCTAssertEqual(regular.inspectorWidth, 306)
        XCTAssertGreaterThan(1200 - regular.gridWidth - regular.inspectorWidth, 600)

        let wide = PhotoWorkspaceLayout.forSize(width: 1800, height: 1000)
        XCTAssertEqual(wide.gridWidth, 310)
        XCTAssertEqual(wide.inspectorWidth, 372)
        XCTAssertFalse(wide.compact)

        let compact = PhotoWorkspaceLayout.forSize(width: 960, height: 600)
        XCTAssertTrue(compact.compact)
        XCTAssertLessThan(compact.gridWidth, regular.gridWidth)
        XCTAssertLessThan(compact.inspectorWidth, regular.inspectorWidth)
        XCTAssertGreaterThan(960 - compact.gridWidth - compact.inspectorWidth, 500)

        let narrow = PhotoWorkspaceLayout.forSize(width: 700, height: 500)
        XCTAssertTrue(narrow.compact)
        XCTAssertGreaterThanOrEqual(narrow.gridWidth, 170)
        XCTAssertGreaterThanOrEqual(narrow.inspectorWidth, 236)
    }

    func testGalleryGridDensityClampingPinchMathAndTileBounds() {
        XCTAssertEqual(GalleryGridDensity.clampColumns(0), 2)
        XCTAssertEqual(GalleryGridDensity.clampColumns(2), 2)
        XCTAssertEqual(GalleryGridDensity.clampColumns(4), 4)
        XCTAssertEqual(GalleryGridDensity.clampColumns(9), 6)

        // Spread fingers (> 1.0) -> fewer, larger columns.
        XCTAssertLessThan(GalleryGridDensity.columnsForPinch(baseColumns: 4, magnification: 1.45), 4)
        XCTAssertEqual(GalleryGridDensity.columnsForPinch(baseColumns: 2, magnification: 2.5), 2)

        // Pinch in (< 1.0) -> more, denser columns.
        XCTAssertGreaterThan(GalleryGridDensity.columnsForPinch(baseColumns: 3, magnification: 0.68), 3)
        XCTAssertEqual(GalleryGridDensity.columnsForPinch(baseColumns: 5, magnification: 0.4), 6)

        // Neutral or degenerate magnification stays safely clamped.
        XCTAssertEqual(GalleryGridDensity.columnsForPinch(baseColumns: 3, magnification: 1.0), 3)
        XCTAssertEqual(GalleryGridDensity.columnsForPinch(baseColumns: 3, magnification: 0.0), 3)
        XCTAssertEqual(GalleryGridDensity.columnsForPinch(baseColumns: 9, magnification: .nan), 6)

        // Tile size stays within [40, 160].
        XCTAssertEqual(GalleryGridDensity.tileSize(containerWidth: 200, columns: 6), 40)
        XCTAssertEqual(GalleryGridDensity.tileSize(containerWidth: 276, columns: 6), 41, accuracy: 0.01)
        let twoCol = GalleryGridDensity.tileSize(containerWidth: 276, columns: 2)
        XCTAssertEqual(twoCol, 135, accuracy: 0.01)
        XCTAssertEqual(GalleryGridDensity.tileSize(containerWidth: 800, columns: 2), 160)
    }

    func testPhotoStudioABQuickCompareNonDestructiveToggleAndHold() {
        var recipe = PhotoRecipe()
        recipe.grade.exposure = 0.85
        recipe.grade.contrast = 18
        recipe.grade.bypass = false

        var compare = PhotoABCompareState()
        XCTAssertFalse(compare.showingOriginal)
        XCTAssertFalse(compare.sideBySide)
        XCTAssertFalse(compare.effectiveRecipe(from: recipe).grade.bypass)

        // 1-tap toggle switches preview to Original without mutating stored recipe.
        compare.toggleOriginal()
        XCTAssertTrue(compare.showingOriginal)
        XCTAssertTrue(compare.effectiveRecipe(from: recipe).grade.bypass)
        XCTAssertFalse(recipe.grade.bypass)

        compare.toggleOriginal()
        XCTAssertFalse(compare.showingOriginal)
        XCTAssertFalse(compare.effectiveRecipe(from: recipe).grade.bypass)

        // Side-by-side compare clears temporary A/B original flag and vice versa.
        compare.toggleSideBySide()
        XCTAssertTrue(compare.sideBySide)
        XCTAssertFalse(compare.showingOriginal)

        compare.setHoldOriginal(true)
        XCTAssertTrue(compare.showingOriginal)
        XCTAssertFalse(compare.sideBySide)

        compare.setHoldOriginal(false)
        XCTAssertFalse(compare.showingOriginal)
    }
}
