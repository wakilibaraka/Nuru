// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.3: Tests for 26 Lumix S5II languages (.xcstrings via Bundle.module) & RTL support.

import Foundation
@testable import NuruPlayer
import SwiftUI
import XCTest

final class LocalizationTests: XCTestCase {
    private static let expectedCodes = [
        "en", "sw", "de", "fr", "es", "it", "pt", "nl", "sv", "da", "fi", "no",
        "pl", "cs", "hu", "ro", "tr", "el", "ru", "uk", "ja", "zh-Hans", "zh-Hant",
        "ko", "th", "ar",
    ]

    private static let coreKeys = [
        "Media Pool", "Viewer", "Inspector", "Timeline", "Color", "Audio",
        "Export", "Details", "Photo Studio", "Director Mode", "Voice Studio",
        "LUTs", "Presets", "Theme", "Darkroom Film", "Warm Paper Light",
        "Essential", "Creator", "Cinema Pro", "Scene", "Take", "Voiceover",
        "Record", "Play", "Pause", "Save", "Cancel", "Language",
        "Kioo Handoff", "Relink", "Clean Feed", "Scopes",
    ]

    private func xcstringsURL() -> URL {
        URL(fileURLWithPath: #filePath)
            .deletingLastPathComponent() // NuruPlayerTests
            .deletingLastPathComponent() // Tests
            .deletingLastPathComponent() // macos-app
            .appendingPathComponent("Sources/NuruPlayer/Resources/Localizable.xcstrings")
    }

    func testAll26LumixS5IILocalesExistInXcstringsWithCoreTranslations() throws {
        let url = xcstringsURL()
        let data = try Data(contentsOf: url)
        let json = try XCTUnwrap(try JSONSerialization.jsonObject(with: data) as? [String: Any])
        XCTAssertEqual(json["sourceLanguage"] as? String, "en")
        let strings = try XCTUnwrap(json["strings"] as? [String: Any])

        XCTAssertEqual(NuruL10n.lumixS5IILanguageCodes, Self.expectedCodes)
        XCTAssertEqual(NuruL10n.supportedLanguages.count, 26)

        for key in Self.coreKeys {
            let entry = try XCTUnwrap(strings[key] as? [String: Any], "Missing core key: \(key)")
            let locs = try XCTUnwrap(entry["localizations"] as? [String: Any], "Missing localizations for: \(key)")
            for code in Self.expectedCodes {
                let locEntry = try XCTUnwrap(locs[code] as? [String: Any], "Missing locale \(code) for key: \(key)")
                let unit = try XCTUnwrap(locEntry["stringUnit"] as? [String: Any])
                let val = (unit["value"] as? String)?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
                XCTAssertFalse(val.isEmpty, "Empty translation for key=\(key), locale=\(code)")
            }
        }
    }

    func testBundleModuleResolvesKeyLanguagesAndAll26Locales() {
        for code in Self.expectedCodes {
            for key in ["Media Pool", "Export", "Photo Studio", "Language", "Save"] {
                let resolved = NuruL10n.string(key, languageCode: code)
                XCTAssertFalse(resolved.isEmpty, "Empty resolved string for \(key) in \(code)")
            }
        }

        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "en"), "Media Pool")
        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "sw"), "Hifadhi ya Midia")
        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "ja"), "メディアプール")
        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "zh-Hans"), "媒体池")
        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "zh-Hant"), "媒體池")
        XCTAssertEqual(NuruL10n.string("Media Pool", languageCode: "ar"), "مكتبة الوسائط")

        XCTAssertEqual(NuruL10n.string("Export", languageCode: "sw"), "Hamisha")
        XCTAssertEqual(NuruL10n.string("Export", languageCode: "ja"), "書き出し")
        XCTAssertEqual(NuruL10n.string("Export", languageCode: "zh-Hans"), "导出")
        XCTAssertEqual(NuruL10n.string("Export", languageCode: "zh-Hant"), "匯出")
        XCTAssertEqual(NuruL10n.string("Export", languageCode: "ar"), "تصدير")
    }

    func testRTLLayoutDirectionForArabicAndLTRForOthers() {
        XCTAssertTrue(NuruL10n.isRTL(languageCode: "ar"))
        XCTAssertEqual(NuruL10n.layoutDirection(for: "ar"), .rightToLeft)

        for ltr in ["en", "sw", "ja", "zh-Hans", "zh-Hant", "de", "fr"] {
            XCTAssertFalse(NuruL10n.isRTL(languageCode: ltr), "\(ltr) should be LTR")
            XCTAssertEqual(NuruL10n.layoutDirection(for: ltr), .leftToRight)
        }
    }

    @MainActor
    func testLanguageSettingsPersistenceAndSystemResolution() {
        let suiteName = "nuru.test.l10n.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let settings = NuruLanguageSettings(defaults: defaults)
        XCTAssertEqual(settings.selectedCode, "system")

        settings.select("ar")
        XCTAssertEqual(settings.selectedCode, "ar")
        XCTAssertTrue(settings.isRTL)
        XCTAssertEqual(settings.layoutDirection, .rightToLeft)

        let reloaded = NuruLanguageSettings(defaults: defaults)
        XCTAssertEqual(reloaded.selectedCode, "ar")
        XCTAssertTrue(reloaded.isRTL)

        reloaded.select("invalid-locale-xyz")
        XCTAssertEqual(reloaded.selectedCode, "system")

        XCTAssertEqual(NuruL10n.resolvedCode(from: "system", preferredLanguages: ["sw-KE", "en-US"]), "sw")
        XCTAssertEqual(NuruL10n.resolvedCode(from: "system", preferredLanguages: ["zh-TW"]), "zh-Hant")
        XCTAssertEqual(NuruL10n.resolvedCode(from: "system", preferredLanguages: ["nb-NO"]), "no")
    }
}
