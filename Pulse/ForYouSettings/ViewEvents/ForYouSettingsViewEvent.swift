import Foundation

/// Events emitted by the For You settings screen.
enum ForYouSettingsViewEvent: Equatable {
    case onAppear
    case onRemoveTopic(topicID: String)
    case onResetTapped
    case onResetConfirmed
    case onResetCancelled
}
