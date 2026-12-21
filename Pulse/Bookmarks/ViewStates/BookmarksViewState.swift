import Foundation

/// View state for the Bookmarks screen.
///
/// Contains the user's saved articles and UI state for loading,
/// refreshing, and navigation.
struct BookmarksViewState: Equatable {
    /// Bookmarked articles as view items for display.
    var bookmarks: [ArticleViewItem]

    /// Indicates whether bookmarks are being loaded from storage.
    var isLoading: Bool

    /// Indicates whether a pull-to-refresh operation is in progress.
    var isRefreshing: Bool

    /// Error message to display, if any.
    var errorMessage: String?

    /// Whether to show the empty state view (no bookmarks saved).
    var showEmptyState: Bool

    /// Article selected for navigation to detail view.
    var selectedArticle: Article?

    /// Article selected for sharing via the system share sheet.
    var articleToShare: Article?

    /// Creates the default initial state with empty bookmarks.
    static var initial: BookmarksViewState {
        BookmarksViewState(
            bookmarks: [],
            isLoading: false,
            isRefreshing: false,
            errorMessage: nil,
            showEmptyState: false,
            selectedArticle: nil,
            articleToShare: nil,
        )
    }
}
