import Foundation

/**
 Shared bookmark-toggle behavior used by the Home, ReadingHistory, Search,
 ArticleDetail, and MediaDetail interactors.

 The list screens use `toggle(article:storageService:analyticsService:)`:
 read the current bookmark state, flip it, log the matching analytics event.
 The detail screens use `toggleOptimistic(article:wasBookmarked:
 storageService:onRevert:)` to flip the UI first and revert it if the storage
 write fails.

 Services are passed through `UncheckedSendableBox` because callers invoke
 these from `Task` closures and `StorageService`/`AnalyticsService` are not
 `Sendable`.
 */
@MainActor
enum BookmarkToggler {
    /// Toggles a bookmark, logging the corresponding analytics event.
    static func toggle(
        article: Article,
        storageService: UncheckedSendableBox<StorageService>,
        analyticsService: UncheckedSendableBox<AnalyticsService?>,
    ) async {
        let isBookmarked = await storageService.value.isBookmarked(article.id)
        if isBookmarked {
            try? await storageService.value.deleteArticle(article)
            analyticsService.value?.logEvent(.articleUnbookmarked)
        } else {
            try? await storageService.value.saveArticle(article)
            analyticsService.value?.logEvent(.articleBookmarked)
        }
    }

    /// Toggles a bookmark optimistically, calling `onRevert` if the storage
    /// write fails. `wasBookmarked` is the pre-toggle state the UI currently
    /// shows.
    static func toggleOptimistic(
        article: Article,
        wasBookmarked: Bool,
        storageService: UncheckedSendableBox<StorageService>,
        onRevert: @escaping @MainActor () -> Void,
    ) async {
        do {
            if wasBookmarked {
                try await storageService.value.deleteArticle(article)
            } else {
                try await storageService.value.saveArticle(article)
            }
        } catch {
            onRevert()
        }
    }
}
