import EntropyCore
import Foundation

/// Combined inputs the Settings view state is derived from. The screen merges
/// three independent sources: the interactor's preferences, the shared
/// `ThemeManager`, and the global `AuthenticationManager`.
struct SettingsViewInputs {
    let domainState: SettingsDomainState
    let isDarkMode: Bool
    let useSystemTheme: Bool
    let authState: AuthenticationManager.AuthState
}

/// Transforms `SettingsViewInputs` into `SettingsViewState`.
struct SettingsViewStateReducer: ViewStateReducing {
    func reduce(domainState: SettingsViewInputs) -> SettingsViewState {
        let state = domainState.domainState
        let currentUser: AuthUser? = {
            if case let .authenticated(user) = domainState.authState {
                return user
            }
            return nil
        }()
        let morningBriefingTime = Calendar.current.date(
            bySettingHour: state.preferences.morningBriefingHour,
            minute: state.preferences.morningBriefingMinute,
            second: 0,
            of: Date(),
        ) ?? Date()
        return SettingsViewState(
            mutedSources: state.preferences.mutedSources,
            mutedKeywords: state.preferences.mutedKeywords,
            notificationsEnabled: state.preferences.notificationsEnabled,
            breakingNewsEnabled: state.preferences.breakingNewsNotifications,
            morningBriefingEnabled: state.preferences.morningBriefingEnabled,
            morningBriefingTime: morningBriefingTime,
            morningBriefingArticleCount: state.preferences.morningBriefingArticleCount,
            isDarkMode: domainState.isDarkMode,
            useSystemTheme: domainState.useSystemTheme,
            isLoading: state.isLoading,
            showSignOutConfirmation: state.showSignOutConfirmation,
            showDeleteAccountConfirmation: state.showDeleteAccountConfirmation,
            isDeletingAccount: state.isDeletingAccount,
            currentUser: currentUser,
            errorMessage: state.error,
            showNotificationsDeniedAlert: state.showNotificationsDeniedAlert,
            newMutedSource: state.newMutedSource,
            newMutedKeyword: state.newMutedKeyword,
            selectedLanguage: state.preferences.preferredLanguage,
        )
    }
}
