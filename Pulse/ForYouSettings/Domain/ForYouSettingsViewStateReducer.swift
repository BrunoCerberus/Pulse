import EntropyCore
import Foundation

/// Transforms `ForYouSettingsDomainState` into `ForYouSettingsViewState`.
struct ForYouSettingsViewStateReducer: ViewStateReducing {
    func reduce(domainState: ForYouSettingsDomainState) -> ForYouSettingsViewState {
        ForYouSettingsViewState(
            rows: domainState.topics.map(ForYouTopicRow.init(from:)),
            isLoading: domainState.isLoading,
            showEmptyState: !domainState.isLoading && domainState.topics.isEmpty,
            showResetConfirmation: domainState.showResetConfirmation,
            errorMessage: domainState.error,
        )
    }
}
