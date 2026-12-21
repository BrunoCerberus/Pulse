import Foundation

/// Manages in-app localization based on the user's Content Language preference.
///
/// Unlike `String(localized:)` which follows the iOS system locale,
/// `AppLocalization` loads strings from the `.lproj` bundle matching
/// the user's in-app `ContentLanguage` selection. This ensures that
/// UI labels (tabs, categories, buttons) update when the user switches
/// Content Language in Settings — not just article content.
///
/// Usage:
/// ```swift
/// // Instead of String(localized: "home.title")
/// AppLocalization.localized("home.title")
/// ```
@MainActor
final class AppLocalization: ObservableObject {
    static let shared = AppLocalization()

    /// Backing storage for the `nonisolated static func localized(_:)` shorthand.
    /// Safe because `_instance` is set once in `init()` and never reassigned.
    private nonisolated(unsafe) static var _instance: AppLocalization?

    /// The current language code (e.g. "en", "pt", "es").
    /// Drives SwiftUI reactivity via `@Published`.
    @Published private(set) var language: String = "en" {
        didSet { _languageStorage = language }
    }

    /// Thread-safe copy of `language` for `nonisolated` access from `localized(_:)`.
    private nonisolated(unsafe) var _languageStorage: String = "en"

    /// Locale matching the current language, for `.environment(\.locale, ...)`.
    var locale: Locale {
        Locale(identifier: language)
    }

    private init() {
        let saved = UserDefaults.standard.string(forKey: UserDefaultsKeys.preferredLanguage)
        let initial = saved ?? (Locale.current.language.languageCode?.identifier ?? "en")
        language = initial
        _languageStorage = initial
        Self._instance = self
    }

    /// Updates the current language and persists it to UserDefaults.
    ///
    /// Called by `SettingsDomainInteractor.changeLanguage()` when the user
    /// switches Content Language, and by `PulseSceneDelegate` on app launch
    /// to sync from SwiftData.
    func updateLanguage(_ code: String) {
        guard language != code else { return }
        language = code
        UserDefaults.standard.set(code, forKey: UserDefaultsKeys.preferredLanguage)
    }

    /// Convenience shorthand that avoids referencing the actor-isolated `shared` property.
    ///
    /// Call sites can write `AppLocalization.localized("key")` instead of
    /// `AppLocalization.shared.localized("key")`, which eliminates the Swift 6
    /// warning about accessing a `@MainActor`-isolated static from a nonisolated context.
    nonisolated static func localized(_ key: String) -> String {
        guard let instance = _instance else {
            // Before shared is initialized (e.g. in tests), fall back to base bundle
            return Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        }
        return instance.localized(key)
    }

    /// Returns the localized string for `key` from the current language bundle.
    ///
    /// This method is `nonisolated` so it can be called from any context
    /// (e.g. `LocalizedError.errorDescription`). Bundle lookup is thread-safe.
    nonisolated func localized(_ key: String) -> String {
        let lang = _languageStorage
        guard let path = Bundle.main.path(forResource: lang, ofType: "lproj"),
              let bundle = Bundle(path: path)
        else {
            return Bundle.main.localizedString(forKey: key, value: nil, table: nil)
        }
        return bundle.localizedString(forKey: key, value: nil, table: nil)
    }
}
