import EntropyCore
import Foundation

/// Transforms `SearchDomainState` into `SearchViewState`.
struct SearchViewStateReducer: ViewStateReducing {
    func reduce(domainState: SearchDomainState) -> SearchViewState {
        SearchViewState(
            query: domainState.query,
            results: domainState.results.enumerated().map { index, article in
                ArticleViewItem(from: article, index: index, isRead: domainState.readArticleIDs.contains(article.id))
            },
            suggestions: domainState.suggestions,
            isLoading: domainState.isLoading,
            isLoadingMore: domainState.isLoadingMore,
            isSorting: domainState.isSorting,
            errorMessage: domainState.error,
            showNoResults: domainState.hasSearched && !domainState.isLoading && !domainState.isSorting
                && domainState.results.isEmpty,
            hasSearched: domainState.hasSearched,
            sortOption: domainState.sortBy,
            selectedArticle: domainState.selectedArticle,
            isOfflineError: domainState.isOfflineError,
            articleToShare: domainState.articleToShare,
        )
    }
}
