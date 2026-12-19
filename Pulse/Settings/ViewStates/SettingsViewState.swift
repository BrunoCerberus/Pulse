import Foundation

/// View state for the Settings screen.
///
/// Combines interactor preferences, the shared `ThemeManager`, and the global
/// `AuthenticationManager` state into one snapshot consumed by `SettingsView`.
struct SettingsViewState: Equatable {
    var mutedSources: [String]
    var mutedKeywords: [String]
    var notificationsEnabled: Bool
    var breakingNewsEnabled: Bool
    var morningBriefingEnabled: Bool
    var morningBriefingTime: Date
    var morningBriefingArticleCount: Int
    var isDarkMode: Bool
    var useSystemTheme: Bool
    var isLoading: Bool
    var showSignOutConfirmation: Bool
    var showDeleteAccountConfirmation: Bool
    var isDeletingAccount: Bool
    var currentUser: AuthUser?
    var errorMessage: String?
    var showNotificationsDeniedAlert: Bool
    var newMutedSource: String
    var newMutedKeyword: String
    var selectedLanguage: String

    static var initial: SettingsViewState {
        SettingsViewState(
            mutedSources: [],
            mutedKeywords: [],
            notificationsEnabled: true,
            breakingNewsEnabled: true,
            morningBriefingEnabled: false,
            morningBriefingTime: Calendar.current.date(bySettingHour: 7, minute: 0, second: 0, of: Date()) ?? Date(),
            morningBriefingArticleCount: 10,
            isDarkMode: false,
            useSystemTheme: true,
            isLoading: false,
            showSignOutConfirmation: false,
            showDeleteAccountConfirmation: false,
            isDeletingAccount: false,
            currentUser: nil,
            errorMessage: nil,
            showNotificationsDeniedAlert: false,
            newMutedSource: "",
            newMutedKeyword: "",
            selectedLanguage: "en",
        )
    }
}
