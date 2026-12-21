import Foundation

/**
 Tracks in-flight background `Task`s, pruning them as they complete and
 cancelling them when the owner is deallocated.

 Replaces the `Set<Task<Void, Never>>` + `trackBackgroundTask(_:)` + `deinit`
 triplet duplicated across five domain interactors (Home, ArticleDetail,
 MediaDetail, ReadingHistory, Search).
 */
@MainActor
final class BackgroundTaskTracker {
    private var tasks = Set<Task<Void, Never>>()

    /// Tracks an already-created task, removing it once it completes.
    func track(_ task: Task<Void, Never>) {
        tasks.insert(task)
        Task { [weak self] in
            _ = await task.result
            self?.tasks.remove(task)
        }
    }

    /// Creates a task for `operation` and tracks it.
    func track(_ operation: @escaping @Sendable () async -> Void) {
        track(Task { await operation() })
    }

    deinit {
        for task in tasks {
            task.cancel()
        }
    }
}
