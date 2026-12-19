import EntropyCore
import Foundation

/// Maps `ReadingHistoryViewEvent`s to `ReadingHistoryDomainAction`s.
struct ReadingHistoryEventActionMap: DomainEventActionMap {
    func map(event: ReadingHistoryViewEvent) -> ReadingHistoryDomainAction? {
        switch event {
        case .onAppear:
            .loadHistory
        case .onClearHistoryTapped:
            .clearHistory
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
        }
    }
}
