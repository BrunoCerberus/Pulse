import EntropyCore
import Foundation

/// Transforms `ReadingHistoryDomainState` into `ReadingHistoryViewState`.
struct ReadingHistoryViewStateReducer: ViewStateReducing {
    func reduce(domainState: ReadingHistoryDomainState) -> ReadingHistoryViewState {
        ReadingHistoryViewState(
            articles: domainState.articles.enumerated().map { index, article in
                ArticleViewItem(from: article, index: index, isRead: true)
            },
            isLoading: domainState.isLoading,
            errorMessage: domainState.error,
            showEmptyState: !domainState.isLoading && domainState.articles.isEmpty,
            selectedArticle: domainState.selectedArticle,
            articleToShare: domainState.articleToShare,
        )
    }
}
