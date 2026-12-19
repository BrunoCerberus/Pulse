import EntropyCore
import Foundation

/// Transforms `BookmarksDomainState` into `BookmarksViewState`.
struct BookmarksViewStateReducer: ViewStateReducing {
    func reduce(domainState: BookmarksDomainState) -> BookmarksViewState {
        BookmarksViewState(
            bookmarks: domainState.bookmarks.enumerated().map { index, article in
                ArticleViewItem(from: article, index: index)
            },
            isLoading: domainState.isLoading,
            isRefreshing: domainState.isRefreshing,
            errorMessage: domainState.error,
            showEmptyState: !domainState.isLoading && !domainState.isRefreshing && domainState.bookmarks.isEmpty,
            selectedArticle: domainState.selectedArticle,
            articleToShare: domainState.articleToShare,
        )
    }
}
