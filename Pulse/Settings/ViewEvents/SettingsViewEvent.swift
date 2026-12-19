import Foundation

/// Events that can be triggered from the Settings view.
enum SettingsViewEvent: Equatable {
    case onAppear
    case onToggleNotifications(Bool)
    case onToggleBreakingNews(Bool)
    case onToggleMorningBriefing(Bool)
    case onMorningBriefingTimeChanged(Date)
    case onMorningBriefingArticleCountChanged(Int)
    case onToggleDarkMode(Bool)
    case onToggleSystemTheme(Bool)
    case onLanguageChanged(String)
    case onNewMutedSourceChanged(String)
    case onAddMutedSource
    case onRemoveMutedSource(String)
    case onNewMutedKeywordChanged(String)
    case onAddMutedKeyword
    case onRemoveMutedKeyword(String)
    case onSignOutTapped
    case onConfirmSignOut
    case onCancelSignOut
    case onDeleteAccountTapped
    case onConfirmDeleteAccount
    case onCancelDeleteAccount
    case onDismissError
    case onDismissNotificationsDeniedAlert
}
