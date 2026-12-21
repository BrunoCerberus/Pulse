import Combine
import Foundation

final class MockNewsService: NewsService {
    var topHeadlinesResult: Result<[Article], Error> = .success(Article.mockArticles)
    var breakingNewsResult: Result<[Article], Error> = .success(Array(Article.mockArticles.prefix(3)))
    var categoryHeadlinesResult: Result<[Article], Error>?
    var fetchArticleResult: Result<Article, Error>?
    /// Set to hold a fetch open, so tests can observe the in-flight state.
    var fetchArticlePublisher: PassthroughSubject<Article, Error>?
    var fetchedTopHeadlinesLanguages: [String] = []
    var fetchedCategoryHeadlinesLanguages: [String] = []
    var fetchedBreakingNewsLanguages: [String] = []
    var fetchedArticleIDs: [String] = []
    private let accessLock = NSLock()

    private func withLock<T>(_ operation: () -> T) -> T {
        accessLock.lock()
        defer { accessLock.unlock() }
        return operation()
    }

    func fetchTopHeadlines(language: String, page _: Int) -> AnyPublisher<[Article], Error> {
        let result = withLock {
            fetchedTopHeadlinesLanguages.append(language)
            return topHeadlinesResult
        }
        return result.publisher.eraseToAnyPublisher()
    }

    func fetchTopHeadlines(
        category _: NewsCategory,
        language: String,
        page _: Int,
    ) -> AnyPublisher<[Article], Error> {
        // Mirrors LiveNewsService: the requested category is only the
        // server-side filter, articles keep their own category.
        let result = withLock {
            fetchedCategoryHeadlinesLanguages.append(language)
            return categoryHeadlinesResult ?? topHeadlinesResult
        }
        return result.publisher.eraseToAnyPublisher()
    }

    func fetchBreakingNews(language: String) -> AnyPublisher<[Article], Error> {
        let result = withLock {
            fetchedBreakingNewsLanguages.append(language)
            return breakingNewsResult
        }
        return result.publisher.eraseToAnyPublisher()
    }

    func fetchArticle(id: String) -> AnyPublisher<Article, Error> {
        withLock { fetchedArticleIDs.append(id) }

        // Precedence: a held-open publisher (in-flight observation), then the
        // result the test configured, then a lookup against the mock article
        // set (convenience so a test can fetch a known ID without seeding a
        // result), then the same not-found error the live backend returns.
        if let subject = fetchArticlePublisher {
            return subject.eraseToAnyPublisher()
        }
        if let result = fetchArticleResult {
            return result.publisher.eraseToAnyPublisher()
        }
        if let article = Article.mockArticles.first(where: { $0.id == id }) {
            return Just(article)
                .setFailureType(to: Error.self)
                .eraseToAnyPublisher()
        }
        return Fail(error: URLError(.resourceUnavailable))
            .eraseToAnyPublisher()
    }
}
