import Foundation
@testable import Pulse
import Testing

@Suite("AppLocalization Tests")
@MainActor
struct AppLocalizationTests {
    @Test("locale identifier matches the current language")
    func localeMatchesLanguage() {
        let original = AppLocalization.shared.language
        defer { AppLocalization.shared.updateLanguage(original) }

        AppLocalization.shared.updateLanguage("pt")

        #expect(AppLocalization.shared.locale.identifier == "pt")
    }

    @Test("nonisolated shorthand matches the instance localized value")
    func shorthandMatchesInstance() {
        let original = AppLocalization.shared.language
        defer { AppLocalization.shared.updateLanguage(original) }

        AppLocalization.shared.updateLanguage("en")

        #expect(AppLocalization.localized("tab.home") == AppLocalization.shared.localized("tab.home"))
        #expect(AppLocalization.shared.localized("tab.home") == "Home")
    }

    @Test("localized value switches with the language")
    func localizedValueSwitchesWithLanguage() {
        let original = AppLocalization.shared.language
        defer { AppLocalization.shared.updateLanguage(original) }

        AppLocalization.shared.updateLanguage("pt")
        #expect(AppLocalization.shared.localized("tab.home") == "Início")

        AppLocalization.shared.updateLanguage("es")
        #expect(AppLocalization.shared.localized("tab.home") == "Inicio")
    }

    @Test("es catalog resolves a Spanish-only translation")
    func spanishCatalogResolves() {
        let original = AppLocalization.shared.language
        defer { AppLocalization.shared.updateLanguage(original) }

        AppLocalization.shared.updateLanguage("es")

        #expect(AppLocalization.shared.localized("tab.bookmarks") == "Guardados")
    }

    @Test("updateLanguage with the current code is a no-op")
    func updateLanguageSameCodeIsNoOp() {
        let original = AppLocalization.shared.language
        let stored = UserDefaults.standard.string(forKey: "pulse.preferredLanguage")
        defer {
            AppLocalization.shared.updateLanguage(original)
            UserDefaults.standard.set(stored, forKey: "pulse.preferredLanguage")
        }

        AppLocalization.shared.updateLanguage("en")
        UserDefaults.standard.set("sentinel", forKey: "pulse.preferredLanguage")

        AppLocalization.shared.updateLanguage("en")

        #expect(AppLocalization.shared.language == "en")
        #expect(UserDefaults.standard.string(forKey: "pulse.preferredLanguage") == "sentinel")
    }

    @Test("updateLanguage persists the new language to UserDefaults")
    func updateLanguagePersists() {
        let original = AppLocalization.shared.language
        let stored = UserDefaults.standard.string(forKey: "pulse.preferredLanguage")
        defer {
            AppLocalization.shared.updateLanguage(original)
            UserDefaults.standard.set(stored, forKey: "pulse.preferredLanguage")
        }

        // Seed a different in-memory + stored language so the switch to "pt"
        // is a real change, not a no-op against an already-Portuguese singleton.
        AppLocalization.shared.updateLanguage("en")
        UserDefaults.standard.set("en", forKey: "pulse.preferredLanguage")

        AppLocalization.shared.updateLanguage("pt")

        #expect(AppLocalization.shared.language == "pt")
        #expect(UserDefaults.standard.string(forKey: "pulse.preferredLanguage") == "pt")
    }
}
