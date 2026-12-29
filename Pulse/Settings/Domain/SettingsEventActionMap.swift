import EntropyCore
import Foundation

/// Maps `SettingsViewEvent`s to `SettingsDomainAction`s.
///
/// Events the view model handles itself (theme toggles, auth-flow entry
/// points, draft adds that read the interactor's current text) map to `nil`
/// and are excluded from this table.
struct SettingsEventActionMap: DomainEventActionMap {
    // swiftlint:disable:next cyclomatic_complexity
    func map(event: SettingsViewEvent) -> SettingsDomainAction? {
        switch event {
        case .onAppear:
            .loadPreferences
        case .onSignOutTapped:
            .setShowSignOutConfirmation(true)
        case .onCancelSignOut:
            .setShowSignOutConfirmation(false)
        case .onDeleteAccountTapped:
            .setShowDeleteAccountConfirmation(true)
        case .onCancelDeleteAccount:
            .setShowDeleteAccountConfirmation(false)
        case .onDismissError:
            .dismissError
        case .onDismissNotificationsDeniedAlert:
            .dismissNotificationsDeniedAlert
        case let .onNewMutedSourceChanged(source):
            .setNewMutedSource(source)
        case let .onRemoveMutedSource(source):
            .removeMutedSource(source)
        case let .onNewMutedKeywordChanged(keyword):
            .setNewMutedKeyword(keyword)
        case let .onRemoveMutedKeyword(keyword):
            .removeMutedKeyword(keyword)
        case let .onToggleNotifications(enabled):
            .toggleNotifications(enabled)
        case let .onToggleBreakingNews(enabled):
            .toggleBreakingNews(enabled)
        case let .onToggleMorningBriefing(enabled):
            .toggleMorningBriefing(enabled)
        case let .onMorningBriefingTimeChanged(time):
            Self.briefingTimeAction(from: time)
        case let .onMorningBriefingArticleCountChanged(count):
            .changeMorningBriefingArticleCount(count)
        case let .onLanguageChanged(language):
            .changeLanguage(language)
        default:
            nil
        }
    }

    private static func briefingTimeAction(from time: Date) -> SettingsDomainAction {
        let components = Calendar.current.dateComponents([.hour, .minute], from: time)
        return .changeMorningBriefingTime(
            hour: components.hour ?? 7,
            minute: components.minute ?? 0,
        )
    }
}
