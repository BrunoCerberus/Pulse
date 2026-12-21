import Foundation

/// Central registry of UserDefaults keys.
///
/// Keys prefixed `pulse.` live in `UserDefaults.standard`. The widget and
/// share extensions read/write the shared App Group suite (`appGroupSuiteName`).
/// Services that own a key keep a local alias pointing here, so the literal
/// exists exactly once.
enum UserDefaultsKeys {
    // MARK: - Standard defaults

    static let hasCompletedOnboarding = "pulse.hasCompletedOnboarding"
    static let isDarkMode = "pulse.isDarkMode"
    static let useSystemTheme = "pulse.useSystemTheme"
    static let hasLaunched = "pulse.hasLaunched"
    static let preferredLanguage = "pulse.preferredLanguage"
    static let notificationsEnabled = "pulse.notificationsEnabled"
    static let recentSearches = "pulse.recentSearches"
    static let pendingCleanupError = "pulse.pendingCleanupErrorMessage"
    static let homeSelectedCategory = "pulse.home.selectedCategory"
    static let smartBriefingServedRecord = "pulse.smartBriefingServedRecord"
    static let pregeneratedBriefing = "pulse.pregeneratedBriefing"
    static let legacyDeviceToken = "pulse.deviceToken"
    static let legacyAppLockEnabled = "pulse.appLockEnabled"
    static let hasPromptedFaceID = "pulse.hasPromptedFaceID"
    static let anonymousSignInLastAttempt = "pulse.anonymousSignInLastAttempt"

    // MARK: - App Group (shared with extensions)

    static let appGroupSuiteName = "group.com.bruno.Pulse-News"
    static let sharedArticles = "shared_articles"
}
