import EntropyCore
import Foundation

/// Maps `BookmarksViewEvent`s to `BookmarksDomainAction`s.
struct BookmarksEventActionMap: DomainEventActionMap {
    func map(event: BookmarksViewEvent) -> BookmarksDomainAction? {
        switch event {
        case .onAppear:
            .loadBookmarks
        case .onRefresh:
            .refresh
        case let .onArticleTapped(articleId):
            .selectArticle(articleId: articleId)
        case .onArticleNavigated:
            .clearSelectedArticle
        case let .onRemoveBookmark(articleId):
            .removeBookmark(articleId: articleId)
        case let .onShareTapped(articleId):
            .shareArticle(articleId: articleId)
        case .onShareDismissed:
            .clearArticleToShare
        }
    }
}
