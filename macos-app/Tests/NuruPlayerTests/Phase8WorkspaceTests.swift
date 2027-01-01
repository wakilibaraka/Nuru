// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Phase 8 unit tests: Contact-Sheet design token parity, workspace presets,
// experience modes, quick export planning, and 5-preset KeymapManager.

import Foundation
import XCTest
@testable import NuruPlayer

final class Phase8WorkspaceTests: XCTestCase {
    private func designTokensURL() -> URL {
        // .../Nuru/macos-app/Tests/NuruPlayerTests/Phase8WorkspaceTests.swift -> .../Nuru/docs/design/design-tokens.json
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .deletingLastPathComponent()
            .appendingPathComponent("docs/design/design-tokens.json")
    }

    func testThemeTokensMatchCanonicalDesignTokensJSON() throws {
        let url = designTokensURL()
        XCTAssertTrue(FileManager.default.fileExists(atPath: url.path), "Missing \(url.path)")
        let loaded = try NuruDesignTokens.load(from: url)
        XCTAssertEqual(loaded[.darkroomFilm], NuruDesignTokens.darkroomFilm)
        XCTAssertEqual(loaded[.warmPaperLight], NuruDesignTokens.warmPaperLight)
        XCTAssertEqual(loaded[.warmPaperLight]?.stageBgHex, "#11100F")
        XCTAssertFalse(NuruDesignTokens.backdropBlurOverVideo)

        let tags = try NuruDesignTokens.loadClipColorTags(from: url)
        XCTAssertEqual(tags.count, 8)
        for tag in NuruClipColorTag.allCases {
            XCTAssertEqual(tags[tag]?.hex, tag.hex.uppercased())
            XCTAssertEqual(tags[tag]?.label, tag.label)
        }
    }

    func testTimelineThemeTextContrast() {
        func luminance(_ hex: String) -> Double {
            let rgb = UInt32(hex.dropFirst(), radix: 16)!
            let channels = [16, 8, 0].map { shift in
                let channel = Double((rgb >> shift) & 255) / 255
                return channel <= 0.04045 ? channel / 12.92 : pow((channel + 0.055) / 1.055, 2.4)
            }
            return 0.2126 * channels[0] + 0.7152 * channels[1] + 0.0722 * channels[2]
        }

        for theme in NuruThemeID.allCases {
            let palette = NuruDesignTokens.palette(for: theme)
            for (foreground, background) in [
                (palette.textMutedHex, palette.surfacePanelHex),
                (palette.textMutedHex, palette.surfaceRailHex),
                (palette.accentAmberHex, palette.canvasBgHex),
                (palette.accentOnAmberHex, palette.accentAmberHex)
            ] {
                let text = luminance(foreground)
                let surface = luminance(background)
                XCTAssertGreaterThanOrEqual(
                    (max(text, surface) + 0.05) / (min(text, surface) + 0.05), 4.5,
                    "\(theme) \(foreground) on \(background)"
                )
            }
        }
    }

    func testWorkspacePresetsExperienceModesAndLayoutPersistence() {
        XCTAssertEqual(NuruWorkspacePreset.allCases.count, 4)
        XCTAssertEqual(NuruWorkspacePreset.youtube16x9.cropAspect ?? 0, 16.0 / 9.0, accuracy: 0.001)
        XCTAssertEqual(NuruWorkspacePreset.socialVertical.cropAspect ?? 0, 9.0 / 16.0, accuracy: 0.001)
        XCTAssertNil(NuruWorkspacePreset.openGate3x2.cropAspect)
        XCTAssertEqual(NuruWorkspacePreset.photoStudio.cropAspect ?? 0, 3.0 / 2.0, accuracy: 0.001)

        XCTAssertFalse(NuruExperienceMode.essential.visibleRightTabs.contains(.desqueeze))
        XCTAssertFalse(NuruExperienceMode.essential.showsFrameStepButtons)
        XCTAssertTrue(NuruExperienceMode.creator.visibleRightTabs.contains(.color))
        XCTAssertTrue(NuruExperienceMode.cinemaPro.visibleRightTabs.contains(.desqueeze))
        XCTAssertTrue(NuruExperienceMode.cinemaPro.showsProTools)

        let suite = "baraka.nuru.tests.layout.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        var layout = ShellLayoutPreferences()
        layout.sidebar1Width = 999
        layout.sidebar2Width = 50
        layout.sidebar1Collapsed = true
        layout.workspace = .photoStudio
        layout.experienceMode = .cinemaPro
        layout.themeID = .warmPaperLight
        layout.save(to: defaults)

        let restored = ShellLayoutPreferences.load(from: defaults)
        XCTAssertEqual(restored.sidebar1Width, ShellLayoutPreferences.sidebar1Range.upperBound)
        XCTAssertEqual(restored.sidebar2Width, ShellLayoutPreferences.sidebar2Range.lowerBound)
        XCTAssertTrue(restored.sidebar1Collapsed)
        XCTAssertEqual(restored.workspace, .photoStudio)
        XCTAssertEqual(restored.experienceMode, .cinemaPro)
        XCTAssertEqual(restored.themeID, .warmPaperLight)
    }

    func testLegacyExperienceModesDecodeIntoUnifiedShell() throws {
        for legacy in ["essential", "creator", "cinema_pro", "unknown_legacy_value"] {
            let json = "{\"experienceMode\":\"\(legacy)\"}".data(using: .utf8)!
            let decoded = try JSONDecoder().decode(ShellLayoutPreferences.self, from: json)
            XCTAssertEqual(decoded.experienceMode, ShellLayoutPreferences.unifiedExperienceMode, "legacy mode \(legacy)")
            XCTAssertEqual(decoded.experienceMode, .cinemaPro, "legacy mode \(legacy) maps to unified shell")
            XCTAssertEqual(decoded.activeCornerStyle, .rounded)
        }
        let suite = "baraka.nuru.tests.unified.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }
        defaults.set("{\"experienceMode\":\"essential\"}".data(using: .utf8)!, forKey: ShellLayoutPreferences.defaultsKey)
        let loaded = ShellLayoutPreferences.load(from: defaults)
        XCTAssertEqual(loaded.experienceMode, .cinemaPro)
        XCTAssertEqual(loaded.activeCornerStyle, .rounded)
    }

    func testDrawerAutoSizingMaximizesVerticalAndWideStages() {
        let wide = DrawerLayoutMetrics.effectiveWidths(
            workspace: .youtube16x9, availableWidth: 1500, sidebar1Width: 320, sidebar2Width: 360
        )
        let vertical = DrawerLayoutMetrics.effectiveWidths(
            workspace: .socialVertical, availableWidth: 1500, sidebar1Width: 320, sidebar2Width: 360
        )
        XCTAssertLessThan(vertical.leftWidth, wide.leftWidth)
        XCTAssertLessThan(vertical.rightWidth, wide.rightWidth)
        XCTAssertLessThanOrEqual(vertical.leftWidth, 196)
        XCTAssertLessThanOrEqual(vertical.rightWidth, 216)
        XCTAssertLessThanOrEqual(wide.leftWidth + wide.rightWidth, 492)

        let narrow = DrawerLayoutMetrics.effectiveWidths(
            workspace: .socialVertical, availableWidth: 900, sidebar1Width: 300, sidebar2Width: 340
        )
        let budget = (900.0 - 104.0) * 0.30
        XCTAssertLessThanOrEqual(narrow.leftWidth + narrow.rightWidth, budget + 2)
        XCTAssertGreaterThan(narrow.leftWidth, 0)
        XCTAssertGreaterThan(narrow.rightWidth, 0)
    }

    func testQuickExportPresetsPlanValidTargets() throws {
        XCTAssertEqual(QuickExportPreset.allCases.count, 6)
        for preset in QuickExportPreset.allCases {
            let plan = try ExportPlanner.plan(
                codec: preset.codec,
                duration: 10.0,
                canvasWidth: 3840,
                canvasHeight: 2160,
                sizeId: preset.sizeId
            )
            XCTAssertGreaterThan(plan.width, 0)
            XCTAssertGreaterThan(plan.height, 0)
        }
        XCTAssertEqual(QuickExportPreset.master10Bit.codec, .hevc10MOV)
        XCTAssertEqual(QuickExportPreset.gif.codec, .gif)
        XCTAssertEqual(QuickExportPreset.uhd4k.sizeId, "4k")
    }

    @MainActor
    func testKeymapPresetsResolutionAndCustomOverrides() {
        let suite = "baraka.nuru.tests.keymap.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let manager = KeymapManager(defaults: defaults)
        XCTAssertEqual(manager.activePreset, .davinciResolve)
        XCTAssertEqual(manager.resolve(chord: KeyChord("b", .command)), .split)
        XCTAssertEqual(manager.resolve(chord: KeyChord("b")), .split)
        XCTAssertEqual(manager.resolve(chord: KeyChord("g", [.option, .command])), .groupClips)
        XCTAssertEqual(manager.resolve(chord: KeyChord("e", [.command, .shift])), .export)
        XCTAssertEqual(manager.resolve(chord: KeyChord("m")), .addMarker)
        XCTAssertEqual(manager.resolve(chord: KeyChord("m", .option)), .addBookmark)
        XCTAssertEqual(manager.resolve(chord: KeyChord("p", [.command, .option])), .captureFrame)
        XCTAssertEqual(manager.resolve(chord: KeyChord("r", .option)), .toggleReverse)

        manager.activePreset = .finalCutPro
        XCTAssertEqual(manager.resolve(chord: KeyChord("v")), .muteToggle)
        XCTAssertEqual(manager.resolve(chord: KeyChord("g", .option)), .groupClips)
        XCTAssertEqual(manager.resolve(chord: KeyChord("e", .command)), .export)

        manager.activePreset = .premierePro
        XCTAssertEqual(manager.resolve(chord: KeyChord("k", .command)), .split)
        XCTAssertEqual(manager.resolve(chord: KeyChord("c")), .split)
        XCTAssertEqual(manager.resolve(chord: KeyChord("m", .command)), .export)
        XCTAssertEqual(manager.resolve(chord: KeyChord("+")), .zoomIn)

        manager.activePreset = .capCut
        XCTAssertEqual(manager.resolve(chord: KeyChord("b", .command)), .split)
        XCTAssertEqual(manager.resolve(chord: KeyChord("g", .command)), .groupClips)
        XCTAssertEqual(manager.resolve(chord: KeyChord("e", .command)), .export)

        // Custom override persists without mutating built-in presets.
        manager.activePreset = .davinciResolve
        manager.setCustomOverride(KeyChord("r", [.command, .shift]), for: .split)
        XCTAssertEqual(manager.activePreset, .custom)
        XCTAssertTrue(manager.isOverridden(.split))
        XCTAssertEqual(manager.resolve(chord: KeyChord("r", [.command, .shift])), .split)
        XCTAssertEqual(KeymapManager.davinciResolveTable[.split]?.primary, KeyChord("b", .command))

        let reloaded = KeymapManager(defaults: defaults)
        XCTAssertEqual(reloaded.activePreset, .custom)
        XCTAssertEqual(reloaded.resolve(chord: KeyChord("r", [.command, .shift])), .split)

        XCTAssertFalse(reloaded.search("split").isEmpty)
        XCTAssertFalse(reloaded.search("⌘").isEmpty)
        XCTAssertTrue(reloaded.search("zzznonexistent").isEmpty)

        reloaded.resetAllOverrides()
        XCTAssertFalse(reloaded.isOverridden(.split))
        XCTAssertEqual(reloaded.resolve(chord: KeyChord("b", .command)), .split)
    }

    func testViewerSnapshotMarkersRoundTripAndBackwardCompatibility() throws {
        var snap = ViewerSnapshot()
        snap.markers = [TimelineMarker(time: 4.5, label: "M1")]
        let data = try JSONEncoder().encode(snap)
        let decoded = try JSONDecoder().decode(ViewerSnapshot.self, from: data)
        XCTAssertEqual(decoded.markers?.count, 1)
        XCTAssertEqual(decoded.markers?.first?.label, "M1")

        // Older viewer.json without `markers` must still decode cleanly.
        let legacyJSON = #"{"lutStrength":1,"temperature":0,"tint":0,"exposure":0,"shadows":0,"highlights":0,"contrast":0,"saturation":0,"bypass":false,"desqueezeFactor":1,"playhead":0,"isMuted":false}"#
        let legacy = try JSONDecoder().decode(ViewerSnapshot.self, from: Data(legacyJSON.utf8))
        XCTAssertNil(legacy.markers)
    }

    func testStudioV2DerivedForegroundsMeetContrastOnAllSurfaces() throws {
        let palettes = NuruSurfaceID.allCases.map(NuruDesignTokens.surfacePalette(for:))
        for palette in palettes {
            let backgrounds = [
                palette.surfacePanelHex, palette.surfaceRailHex, palette.surfaceElevatedHex,
                palette.canvasBgHex, palette.surfaceWellHex
            ]
            let foregrounds = [
                ("muted", palette.textMutedHex), ("accent", palette.accentAmberHex),
                ("ok", palette.accentOkHex), ("cyan", palette.accentCyanHex),
                ("red", palette.accentRedHex)
            ]
            for (name, hex) in foregrounds {
                let resolved = NuruDesignTokens.accessibleForegroundHex(hex, backgrounds: backgrounds)
                for bg in backgrounds {
                    let ratio = NuruDesignTokens.contrastRatio(resolved, bg)
                    XCTAssertGreaterThanOrEqual(
                        ratio, 4.5,
                        "\(name) \(resolved) on \(bg) should reach 4.5:1 (got \(ratio))"
                    )
                }
            }
        }
    }

    func testStudioV2SurfacesMatchDesignTokensJSON() throws {
        let url = designTokensURL()
        let loaded = try NuruDesignTokens.loadSurfaces(from: url)
        XCTAssertEqual(loaded.count, 6)
        let dark = NuruSurfaceID.allCases.filter { !$0.isLight }
        let light = NuruSurfaceID.allCases.filter { $0.isLight }
        XCTAssertEqual(dark.count, 3)
        XCTAssertEqual(light.count, 3)
        for id in NuruSurfaceID.allCases {
            let palette = try XCTUnwrap(loaded[id])
            XCTAssertEqual(palette, NuruDesignTokens.surfacePalette(for: id), "\(id.rawValue) drifted from design-tokens.json")
            if id == .graphite || id.isLight {
                XCTAssertEqual(palette.stageBgHex, "#0A0B0D", "\(id.rawValue) media stage must stay matte #0A0B0D")
            }
        }
        XCTAssertEqual(NuruDesignTokens.surfacePalette(for: .graphite).surfaceWellHex, "#101215")
        XCTAssertEqual(NuruDesignTokens.surfacePalette(for: .paper).grainOpacity, 0.042, accuracy: 0.0001)
        XCTAssertNil(NuruSurfaceID(storageKey: "unknown_surface"))
        XCTAssertEqual(NuruSurfaceID(storageKey: "studio_dark"), .graphite)
        XCTAssertEqual(NuruSurfaceID(storageKey: "daylight_alabaster"), .alabaster)
        XCTAssertEqual(NuruSurfaceID(storageKey: "anodized_graphite")?.toggled, .paper)
        XCTAssertEqual(NuruSurfaceID.stone.toggled, .slate)
    }

    func testStudioV2CornerTokensMatchDesignTokensJSON() throws {
        let url = designTokensURL()
        let radii = try NuruDesignTokens.loadCornerStyles(from: url)
        XCTAssertEqual(radii[.rounded], NuruCornerRadii(stage: 24, card: 16, control: 12, pill: 999))
        XCTAssertEqual(radii[.boxy], NuruCornerRadii(stage: 4, card: 4, control: 3, pill: 4))
        XCTAssertEqual(radii[.rounded], NuruDesignTokens.roundedRadii)
        XCTAssertEqual(radii[.boxy], NuruDesignTokens.boxyRadii)

        let defaults = try NuruDesignTokens.loadCornerStyleDefaults(from: url)
        XCTAssertEqual(defaults, NuruDesignTokens.cornerStyleDefaults)
        XCTAssertEqual(NuruCornerStyle.defaultForMode(.essential), .rounded)
        XCTAssertEqual(NuruCornerStyle.defaultForMode(.creator), .rounded)
        XCTAssertEqual(NuruCornerStyle.defaultForMode(.cinemaPro), .boxy)

        let boxyPalette = NuruDesignTokens.palette(for: .darkroomFilm).withCornerStyle(.boxy)
        XCTAssertEqual(boxyPalette.radiusCard, 4)
        XCTAssertEqual(boxyPalette.radiusControl, 3)
        XCTAssertEqual(NuruDesignTokens.surfacePalette(for: .graphite).radiusStage, 24)
    }

    func testStudioSurfaceAndCornerPersistence() throws {
        let suite = "baraka.nuru.tests.studio.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        var prefs = ShellLayoutPreferences()
        XCTAssertNil(prefs.surfaceID)
        XCTAssertEqual(prefs.activeCornerStyle, .rounded)
        prefs.setSurface(.graphite)
        prefs.cornerStyle = .boxy
        prefs.save(to: defaults)

        let reloaded = ShellLayoutPreferences.load(from: defaults)
        XCTAssertEqual(reloaded.surfaceID, .graphite)
        XCTAssertEqual(reloaded.activeCornerStyle, .boxy)
        XCTAssertEqual(reloaded.activePalette.stageBgHex, "#0A0B0D")
        XCTAssertFalse(reloaded.isLightTheme)

        var toggled = reloaded
        toggled.toggleTheme()
        XCTAssertEqual(toggled.surfaceID, .paper)
        XCTAssertTrue(toggled.isLightTheme)

        toggled.setTheme(.darkroomFilm)
        XCTAssertNil(toggled.surfaceID)
        XCTAssertEqual(toggled.themeID, .darkroomFilm)
        XCTAssertEqual(toggled.activePalette, NuruDesignTokens.palette(for: .darkroomFilm).withCornerStyle(.boxy))
    }
}
