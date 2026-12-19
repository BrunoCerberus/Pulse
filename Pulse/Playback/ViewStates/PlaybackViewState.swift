import Foundation

/// View state for the mini player and queue sheet.
struct PlaybackViewState: Equatable {
    /// Whether the mini player should be shown at all.
    var isVisible: Bool

    /// Title of the item currently being narrated.
    var title: String

    /// Source name of the current item.
    var sourceName: String

    var isPlaying: Bool

    /// Progress (0...1) through the current item.
    var itemProgress: Double

    /// Current speed preset label (e.g. "1.25x").
    var speedLabel: String

    var hasNext: Bool

    var hasPrevious: Bool

    /// Queue position (e.g. "2/11"); `nil` for single-article playback.
    var queuePositionLabel: String?

    var isQueueSheetPresented: Bool

    var queueItems: [PlaybackQueueItemViewItem]

    static let initial = PlaybackViewState(
        isVisible: false,
        title: "",
        sourceName: "",
        isPlaying: false,
        itemProgress: 0.0,
        speedLabel: TTSSpeedPreset.normal.label,
        hasNext: false,
        hasPrevious: false,
        queuePositionLabel: nil,
        isQueueSheetPresented: false,
        queueItems: [],
    )
}

/// One row in the queue sheet.
struct PlaybackQueueItemViewItem: Identifiable, Equatable {
    let id: String
    let title: String
    let sourceName: String
    let isCurrent: Bool
    let isDigest: Bool
}
