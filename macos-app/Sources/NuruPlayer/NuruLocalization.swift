// SPDX-License-Identifier: GPL-3.0-or-later
// Copyright (C) 2026 Dennis Walter Godowsky
// Slice 13.3: All 26 Lumix S5II UI languages via Localizable.xcstrings (Bundle.module) & RTL support.

import Foundation
import SwiftUI

public struct NuruLanguageOption: Identifiable, Hashable, Sendable {
    public let code: String
    public let autonym: String
    public let englishName: String
    public let isRTL: Bool

    public var id: String { code }

    public var displayName: String {
        if code == "system" { return autonym }
        if autonym == englishName { return autonym }
        return "\(autonym) (\(englishName))"
    }
}

public enum NuruL10n {
    /// All 26 Lumix S5II UI languages in canonical order (incl. `ar` RTL).
    public static let lumixS5IILanguageCodes: [String] = [
        "en", "sw", "de", "fr", "es", "it", "pt", "nl", "sv", "da", "fi", "no",
        "pl", "cs", "hu", "ro", "tr", "el", "ru", "uk", "ja", "zh-Hans", "zh-Hant",
        "ko", "th", "ar",
    ]

    public static let supportedLanguages: [NuruLanguageOption] = [
        NuruLanguageOption(code: "en", autonym: "English", englishName: "English", isRTL: false),
        NuruLanguageOption(code: "sw", autonym: "Kiswahili", englishName: "Swahili", isRTL: false),
        NuruLanguageOption(code: "de", autonym: "Deutsch", englishName: "German", isRTL: false),
        NuruLanguageOption(code: "fr", autonym: "Français", englishName: "French", isRTL: false),
        NuruLanguageOption(code: "es", autonym: "Español", englishName: "Spanish", isRTL: false),
        NuruLanguageOption(code: "it", autonym: "Italiano", englishName: "Italian", isRTL: false),
        NuruLanguageOption(code: "pt", autonym: "Português", englishName: "Portuguese", isRTL: false),
        NuruLanguageOption(code: "nl", autonym: "Nederlands", englishName: "Dutch", isRTL: false),
        NuruLanguageOption(code: "sv", autonym: "Svenska", englishName: "Swedish", isRTL: false),
        NuruLanguageOption(code: "da", autonym: "Dansk", englishName: "Danish", isRTL: false),
        NuruLanguageOption(code: "fi", autonym: "Suomi", englishName: "Finnish", isRTL: false),
        NuruLanguageOption(code: "no", autonym: "Norsk", englishName: "Norwegian", isRTL: false),
        NuruLanguageOption(code: "pl", autonym: "Polski", englishName: "Polish", isRTL: false),
        NuruLanguageOption(code: "cs", autonym: "Čeština", englishName: "Czech", isRTL: false),
        NuruLanguageOption(code: "hu", autonym: "Magyar", englishName: "Hungarian", isRTL: false),
        NuruLanguageOption(code: "ro", autonym: "Română", englishName: "Romanian", isRTL: false),
        NuruLanguageOption(code: "tr", autonym: "Türkçe", englishName: "Turkish", isRTL: false),
        NuruLanguageOption(code: "el", autonym: "Ελληνικά", englishName: "Greek", isRTL: false),
        NuruLanguageOption(code: "ru", autonym: "Русский", englishName: "Russian", isRTL: false),
        NuruLanguageOption(code: "uk", autonym: "Українська", englishName: "Ukrainian", isRTL: false),
        NuruLanguageOption(code: "ja", autonym: "日本語", englishName: "Japanese", isRTL: false),
        NuruLanguageOption(code: "zh-Hans", autonym: "简体中文", englishName: "Simplified Chinese", isRTL: false),
        NuruLanguageOption(code: "zh-Hant", autonym: "繁體中文", englishName: "Traditional Chinese", isRTL: false),
        NuruLanguageOption(code: "ko", autonym: "한국어", englishName: "Korean", isRTL: false),
        NuruLanguageOption(code: "th", autonym: "ไทย", englishName: "Thai", isRTL: false),
        NuruLanguageOption(code: "ar", autonym: "العربية", englishName: "Arabic", isRTL: true),
    ]

    public static let systemOption = NuruLanguageOption(
        code: "system",
        autonym: "System Default",
        englishName: "System Default",
        isRTL: false
    )

    public static var bundle: Bundle { Bundle.module }

    public static func isRTL(languageCode: String) -> Bool {
        let code = resolvedCode(from: languageCode)
        if code == "ar" { return true }
        return Locale.Language(identifier: code).characterDirection == .rightToLeft
    }

    public static func layoutDirection(for languageCode: String) -> LayoutDirection {
        isRTL(languageCode: languageCode) ? .rightToLeft : .leftToRight
    }

    public static func resolvedCode(
        from selectedCode: String,
        preferredLanguages: [String] = Locale.preferredLanguages
    ) -> String {
        let trimmed = selectedCode.trimmingCharacters(in: .whitespacesAndNewlines)
        if !trimmed.isEmpty, trimmed != "system" {
            if let direct = matchSupportedCode(trimmed) {
                return direct
            }
        }
        for preferred in preferredLanguages {
            if let matched = matchSupportedCode(preferred) {
                return matched
            }
        }
        return "en"
    }

    private static func matchSupportedCode(_ raw: String) -> String? {
        let lower = raw.replacingOccurrences(of: "_", with: "-").lowercased()
        if let exact = lumixS5IILanguageCodes.first(where: { $0.lowercased() == lower }) {
            return exact
        }
        if lower.hasPrefix("zh-hant") || lower.hasPrefix("zh-tw") || lower.hasPrefix("zh-hk") || lower.hasPrefix("zh-mo") {
            return "zh-Hant"
        }
        if lower.hasPrefix("zh-hans") || lower.hasPrefix("zh-cn") || lower.hasPrefix("zh-sg") || lower == "zh" {
            return "zh-Hans"
        }
        if lower == "nb" || lower.hasPrefix("nb-") || lower == "nn" || lower.hasPrefix("nn-") {
            return "no"
        }
        let base = lower.split(separator: "-").first.map(String.init) ?? lower
        return lumixS5IILanguageCodes.first(where: { $0.lowercased() == base })
    }

    public static func string(_ key: String, languageCode: String) -> String {
        let code = resolvedCode(from: languageCode)
        return string(key, locale: Locale(identifier: code))
    }

    public static func string(_ key: String, locale: Locale) -> String {
        let identifier = matchSupportedCode(locale.identifier) ?? locale.identifier
        let lprojCandidates: [String] = identifier == "no" ? ["nb", "no"] : [identifier]
        for lproj in lprojCandidates {
            if let path = bundle.path(forResource: lproj, ofType: "lproj"),
               let lprojBundle = Bundle(path: path) {
                let value = lprojBundle.localizedString(forKey: key, value: nil, table: nil)
                if value != key || lproj == "en" {
                    return value
                }
            }
        }
        let localized = String(localized: String.LocalizationValue(key), bundle: bundle, locale: locale)
        return localized
    }

    @MainActor
    public static func t(_ key: String) -> String {
        string(key, locale: NuruLanguageSettings.shared.effectiveLocale)
    }
}

@MainActor
public final class NuruLanguageSettings: ObservableObject {
    public static let shared = NuruLanguageSettings()
    public static let defaultsKey = "nuru.languageCode"

    @Published public var selectedCode: String {
        didSet {
            let normalized = Self.normalizeSelection(selectedCode)
            if normalized != selectedCode {
                selectedCode = normalized
                return
            }
            defaults.set(normalized, forKey: Self.defaultsKey)
        }
    }

    private let defaults: UserDefaults

    public init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
        let saved = defaults.string(forKey: Self.defaultsKey) ?? "system"
        self.selectedCode = Self.normalizeSelection(saved)
    }

    public var effectiveLanguageCode: String {
        NuruL10n.resolvedCode(from: selectedCode)
    }

    public var effectiveLocale: Locale {
        Locale(identifier: effectiveLanguageCode)
    }

    public var isRTL: Bool {
        NuruL10n.isRTL(languageCode: effectiveLanguageCode)
    }

    public var layoutDirection: LayoutDirection {
        isRTL ? .rightToLeft : .leftToRight
    }

    public var selectedOption: NuruLanguageOption {
        if selectedCode == "system" { return NuruL10n.systemOption }
        return NuruL10n.supportedLanguages.first(where: { $0.code == selectedCode }) ?? NuruL10n.systemOption
    }

    public func select(_ code: String) {
        selectedCode = Self.normalizeSelection(code)
    }

    private static func normalizeSelection(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        if trimmed.isEmpty || trimmed == "system" { return "system" }
        if let exact = NuruL10n.lumixS5IILanguageCodes.first(where: { $0.caseInsensitiveCompare(trimmed) == .orderedSame }) {
            return exact
        }
        return "system"
    }
}
