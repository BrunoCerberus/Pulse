import Foundation

/// Events emitted by the mini player and queue sheet.
enum PlaybackViewEvent: Equatable {
    case onPlayPauseTapped
    case onNextTapped
    case onPreviousTapped
    case onStopTapped
    case onSpeedTapped
    case onExpandTapped
    case onQueueSheetDismissed
    case onQueueItemTapped(itemID: String)
}
