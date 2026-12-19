import EntropyCore
import Foundation

/// Maps `ForYouSettingsViewEvent`s to `ForYouSettingsDomainAction`s.
struct ForYouSettingsEventActionMap: DomainEventActionMap {
    func map(event: ForYouSettingsViewEvent) -> ForYouSettingsDomainAction? {
        switch event {
        case .onAppear:
            .loadProfile
        case let .onRemoveTopic(topicID):
            .removeTopic(topicID: topicID)
        case .onResetTapped:
            .requestReset
        case .onResetConfirmed:
            .confirmReset
        case .onResetCancelled:
            .cancelReset
        }
    }
}
