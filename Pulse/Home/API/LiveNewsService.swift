import Combine
import EntropyCore
import Foundation

/// News service that fetches articles from the Supabase backend.
///
/// Articles are fetched from the RSS aggregator backend which provides
/// high-resolution images and full article content from multiple sources.
final class LiveNewsService: APIRequest, NewsService {
    /// Per-instance config provider so tests can exercise the unconfigured
    /// path without mutating process-wide `SupabaseConfig`.
    private let isConfiguredProvider: @Sendable () -> Bool

    /// Computed, not cached: `SupabaseConfig.isConfigured` reads Remote Config,
    /// which is fetched asynchronously after this service is constructed.
    private var isConfigured: Bool {
        isConfiguredProvider()
    }

    init(isConfigured: @escaping @Sendable () -> Bool = { SupabaseConfig.isConfigured }) {
        isConfiguredProvider = isConfigured
    }

    func fetchTopHeadlines(language: String, country _: String, page: Int) -> AnyPublisher<[Article], Error> {
        guard isConfigured else { return backendNotConfigured() }
        return fetchFromSupabase(language: language, page: page)
    }

    func fetchTopHeadlines(
        category: NewsCategory,
        language: String,
        country _: String,
        page: Int,
    ) -> AnyPublisher<[Article], Error> {
        guard isConfigured else { return backendNotConfigured() }
        return fetchFromSupabase(language: language, category: category, page: page)
    }

    func fetchBreakingNews(language: String, country _: String) -> AnyPublisher<[Article], Error> {
        guard isConfigured else { return backendNotConfigured() }
        return fetchBreakingFromSupabase(language: language)
    }

    func fetchArticle(id: String) -> AnyPublisher<Article, Error> {
        guard isConfigured else { return backendNotConfigured() }
        return fetchArticleFromSupabase(id: id)
    }

    private func backendNotConfigured<T>() -> AnyPublisher<T, Error> {
        Fail(error: URLError(.badURL, userInfo: [
            NSLocalizedDescriptionKey: "Supabase backend not configured",
        ])).eraseToAnyPublisher()
    }

    // MARK: - Supabase Fetchers

    private func fetchFromSupabase(language: String, page: Int) -> AnyPublisher<[Article], Error> {
        fetchRequest(
            target: SupabaseAPI.articles(language: language, page: page, pageSize: 20),
            dataType: [SupabaseArticle].self,
        )
        .map { $0.map { $0.toArticle() } }
        .handleEvents(receiveOutput: { articles in
            Logger.shared.service("LiveNewsService: Supabase returned \(articles.count) articles", level: .debug)
        })
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    private func fetchFromSupabase(
        language: String,
        category: NewsCategory,
        page: Int,
    ) -> AnyPublisher<[Article], Error> {
        fetchRequest(
            target: SupabaseAPI.articlesByCategory(
                language: language,
                category: category.rawValue,
                page: page,
                pageSize: 20,
            ),
            dataType: [SupabaseArticle].self,
        )
        .map { $0.map { $0.toArticle() } }
        .handleEvents(receiveOutput: { articles in
            let count = articles.count
            let cat = category.rawValue
            Logger.shared.service("LiveNewsService: Supabase returned \(count) for \(cat)", level: .debug)
        })
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    private func fetchBreakingFromSupabase(language: String) -> AnyPublisher<[Article], Error> {
        fetchRequest(
            target: SupabaseAPI.breakingNews(language: language, limit: 10),
            dataType: [SupabaseArticle].self,
        )
        .map { $0.map { $0.toArticle() } }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }

    private func fetchArticleFromSupabase(id: String) -> AnyPublisher<Article, Error> {
        fetchRequest(
            target: SupabaseAPI.article(id: id),
            dataType: [SupabaseArticle].self,
        )
        .tryMap { response in
            guard let article = response.first else {
                throw URLError(.resourceUnavailable)
            }
            return article.toArticle()
        }
        .receive(on: DispatchQueue.main)
        .eraseToAnyPublisher()
    }
}
