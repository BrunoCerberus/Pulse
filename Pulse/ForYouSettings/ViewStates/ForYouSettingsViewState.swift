import Foundation

/// View state for the For You settings screen.
struct ForYouSettingsViewState: Equatable {
    var rows: [ForYouTopicRow]
    var isLoading: Bool
    var showEmptyState: Bool
    var showResetConfirmation: Bool
    var errorMessage: String?

    static var initial: ForYouSettingsViewState {
        ForYouSettingsViewState(
            rows: [],
            isLoading: false,
            showEmptyState: false,
            showResetConfirmation: false,
            errorMessage: nil,
        )
    }
}

/// View item for a single interest-topic row in the settings list.
struct ForYouTopicRow: Identifiable, Equatable {
    let id: String
    let displayName: String
    /// Pre-formatted weight string (e.g. `"2.4"`) for the trailing label.
    let weightLabel: String
    let sourceLabel: String
    /// Normalised `[0, 1]` weight for any progress-bar visualization.
    let weightFraction: Double

    init(from topic: InterestTopic) {
        id = topic.topicID
        displayName = topic.displayName.isEmpty
            ? TopicExtractionPromptBuilder.displayName(for: topic.topicID)
            : topic.displayName
        weightLabel = String(format: "%.1f", topic.weight)
        sourceLabel = topic.source.rawValue.capitalized
        // Normalise visually: anything >=10 is "full" - keeps the bar
        // useful without making early seed rows look maxed out.
        weightFraction = max(0, min(1, topic.weight / 10))
    }
}
