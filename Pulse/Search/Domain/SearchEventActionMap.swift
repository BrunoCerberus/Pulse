import EntropyCore
import Foundation

/// Maps `SearchViewEvent`s to `SearchDomainAction`s.
///
/// The three search-trigger paths (`onQueryChanged`, `onSearch`,
/// `onSuggestionTapped`) are excluded: they need the view model's debounce
/// and duplicate-search state and are handled in `SearchViewModel`.
struct SearchEventActionMap: DomainEventActionMap {
    func map(event: SearchViewEvent) -> SearchDomainAction? {
        switch event {
        case .onLoadMore:
            .loadMore
        case .onClear:
            .clearResults
        case let .onSortChanged(option):
            .setSortOption(option)
        case let .onArticleTapped(articleId):
            .selectArticle(articleId: articleId)
        case .onArticleNavigated:
            .clearSelectedArticle
        case let .onBookmarkTapped(articleId):
            .bookmarkArticle(articleId: articleId)
        case let .onShareTapped(articleId):
            .shareArticle(articleId: articleId)
        case .onShareDismissed:
            .clearArticleToShare
        default:
            nil
        }
    }
}
