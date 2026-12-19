import Foundation

/// Events that can be triggered from the Bookmarks view.
///
/// These events are handled by the `BookmarksViewModel` and mapped
/// to domain actions via `BookmarksEventActionMap`.
enum BookmarksViewEvent: Equatable {
    /// View appeared, should load bookmarks.
    case onAppear

    /// User initiated pull-to-refresh.
    case onRefresh

    /// User tapped on a bookmarked article.
    /// - Parameter articleId: The unique identifier of the tapped article.
    case onArticleTapped(articleId: String)

    /// Navigation to article detail completed.
    case onArticleNavigated

    /// User requested to remove a bookmark (swipe action).
    /// - Parameter articleId: The unique identifier of the article to unbookmark.
    case onRemoveBookmark(articleId: String)

    /// User tapped share on a bookmarked article.
    case onShareTapped(articleId: String)

    /// Share sheet was dismissed.
    case onShareDismissed
}
