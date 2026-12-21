import EntropyCore
import Foundation

/// Maps `PlaybackViewEvent`s to `PlaybackDomainAction`s.
struct PlaybackEventActionMap: DomainEventActionMap {
    func map(event: PlaybackViewEvent) -> PlaybackDomainAction? {
        switch event {
        case .onPlayPauseTapped:
            .togglePlayPause
        case .onNextTapped:
            .next
        case .onPreviousTapped:
            .previous
        case .onStopTapped:
            .stop
        case .onSpeedTapped:
            .cycleSpeed
        case .onExpandTapped:
            .showQueueSheet
        case .onQueueSheetDismissed:
            .dismissQueueSheet
        case let .onQueueItemTapped(itemID):
            .skipTo(itemID: itemID)
        }
    }
}
