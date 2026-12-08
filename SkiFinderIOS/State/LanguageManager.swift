import Foundation
import SwiftUI

public enum Language: String, CaseIterable, Identifiable {
    case en = "en"
    case zhTW = "zh-TW"
    public var id: String { rawValue }
    public var displayName: String {
        switch self {
        case .en: return "English"
        case .zhTW: return "繁體中文"
        }
    }

    /// Languages shown greyed-out with a "COMING SOON" badge — mirrors the web
    /// selector's list. Not selectable; not part of `allCases`.
    public static let upcoming: [String] = [
        "简体中文", "日本語", "한국어", "Deutsch", "Italiano", "Español",
        "Português", "Français", "Norsk", "Svenska", "Български",
    ]
}

@MainActor
public final class LanguageManager: ObservableObject {
    public static let shared = LanguageManager()
    @Published public var current: Language {
        didSet {
            UserDefaults.standard.set(current.rawValue, forKey: "skifinder_language")
            Self.applySystemLanguage(current)
        }
    }

    private init() {
        let stored = UserDefaults.standard.string(forKey: "skifinder_language") ?? "en"
        let lang = Language(rawValue: stored) ?? .en
        self.current = lang
        // Apply at launch, before any map is created, so MapKit labels start out
        // in the right language.
        Self.applySystemLanguage(lang)
    }

    /// Align the system-framework language with the in-app language. MapKit has
    /// no per-map language API and otherwise renders place labels in the device
    /// language — so in English mode on a Chinese device the map showed Chinese.
    /// Pinning `AppleLanguages` makes MapKit (and other system controls) follow
    /// the app's choice. Applied at launch; a mid-session switch takes full
    /// effect on freshly created maps (existing tiles refresh on next launch).
    private static func applySystemLanguage(_ lang: Language) {
        let code = lang == .en ? "en" : "zh-Hant"
        let existing = UserDefaults.standard.stringArray(forKey: "AppleLanguages")
        if existing?.first != code {
            UserDefaults.standard.set([code], forKey: "AppleLanguages")
        }
    }

    public func t(_ key: String) -> String {
        Strings.lookup(key, language: current)
    }

    /// Localize a free-text resort "term" — an amenity, best-for tag, or price
    /// label stored in English in the catalog. Returns the Traditional-Chinese
    /// translation in zh-TW when known, otherwise the original English.
    public func term(_ english: String) -> String {
        Strings.term(english, language: current)
    }
}

/// Convenience: call `tr("key")` inside any View.
@MainActor public func tr(_ key: String) -> String { LanguageManager.shared.t(key) }
