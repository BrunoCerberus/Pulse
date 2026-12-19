import EntropyCore
import Foundation

/// Transforms `PlaybackDomainState` into `PlaybackViewState`.
struct PlaybackViewStateReducer: ViewStateReducing {
    func reduce(domainState: PlaybackDomainState) -> PlaybackViewState {
        let queue = domainState.queueState
        return PlaybackViewState(
            isVisible: queue.currentIndex != nil,
            title: queue.currentItem?.title ?? "",
            sourceName: queue.currentItem?.sourceName ?? "",
            isPlaying: queue.playbackState == .playing,
            itemProgress: queue.itemProgress,
            speedLabel: queue.speedPreset.label,
            hasNext: queue.hasNext,
            hasPrevious: queue.hasPrevious,
            queuePositionLabel: queue.queuePositionLabel,
            isQueueSheetPresented: domainState.isQueueSheetPresented,
            queueItems: queue.items.enumerated().map { index, item in
                PlaybackQueueItemViewItem(
                    id: item.id,
                    title: item.title,
                    sourceName: item.sourceName,
                    isCurrent: index == queue.currentIndex,
                    isDigest: item.kind == .digest,
                )
            },
        )
    }
}
