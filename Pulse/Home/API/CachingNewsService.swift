import Combine
import EntropyCore
import Foundation

/// A decorator that wraps a NewsService implementation and adds tiered caching.
///
/// Uses a two-level cache strategy (see `TieredCacheEngine`):
/// - **L1 (memory)**: NSCache-based, 10-min TTL, cleared on memory warning
/// - **L2 (disk)**: File-based, 24-hour TTL, survives app restarts
///
/// When offline, serves stale data from either cache layer. When online,
/// network failures fall back to stale disk cache data.
final class CachingNewsService: NewsService {
    private let wrapped: NewsService
    private let cacheEngine: TieredCacheEngine

    /// Upper bound on how stale an L2 entry may be to still satisfy an *online*
    /// network-error fallback. Deliberately longer than `DiskContentCacheStore.diskTTL`
    /// (the normal L2-hit window): when the backend is reachable-but-failing it's
    /// better to serve slightly-older-than-TTL content than an error, but it MUST
    /// stay bounded so a dead backend eventually surfaces an error instead of
    /// looking like success forever (and pull-to-refresh silently no-opping).
    static let networkErrorStaleGrace: TimeInterval = TieredCacheEngine.networkErrorStaleGrace

    /// Creates a new caching news service.
    /// - Parameters:
    ///   - wrapped: The underlying news service to wrap
    ///   - cacheStore: The L1 memory cache store (defaults to LiveContentCacheStore)
    ///   - diskCacheStore: The L2 disk cache store (defaults to DiskContentCacheStore)
    ///   - networkMonitor: Network monitor for offline detection (optional)
    ///   - networkResilienceEnabled: Whether to apply retry/timeout on cache misses (default: true)
    init(
        wrapping wrapped: NewsService,
        cacheStore: ContentCacheStore = LiveContentCacheStore(),
        diskCacheStore: ContentCacheStore? = DiskContentCacheStore(),
        networkMonitor: NetworkMonitorService? = nil,
        networkResilienceEnabled: Bool = true,
    ) {
        self.wrapped = wrapped
        cacheEngine = TieredCacheEngine(
            memoryCacheStore: cacheStore,
            diskCacheStore: diskCacheStore,
            networkMonitor: networkMonitor,
            networkResilienceEnabled: networkResilienceEnabled,
        )
    }

    // MARK: - NewsService Implementation

    func fetchTopHeadlines(language: String, page: Int) -> AnyPublisher<[Article], Error> {
        let cacheKey = ContentCacheKey.topHeadlines(language: language, page: page)
        return cacheEngine.fetch(key: cacheKey, label: "headlines (lang: \(language), page: \(page))") {
            self.wrapped.fetchTopHeadlines(language: language, page: page)
        }
    }

    func fetchTopHeadlines(
        category: NewsCategory,
        language: String,
        page: Int,
    ) -> AnyPublisher<[Article], Error> {
        let cacheKey = ContentCacheKey.categoryHeadlines(
            language: language,
            category: category,
            page: page,
        )
        return cacheEngine.fetch(
            key: cacheKey,
            label: "category headlines (lang: \(language), category: \(category.rawValue), page: \(page))",
        ) {
            self.wrapped.fetchTopHeadlines(category: category, language: language, page: page)
        }
    }

    func fetchBreakingNews(language: String) -> AnyPublisher<[Article], Error> {
        let cacheKey = ContentCacheKey.breakingNews(language: language)
        return cacheEngine.fetch(key: cacheKey, label: "breaking news (lang: \(language))") {
            self.wrapped.fetchBreakingNews(language: language)
        }
    }

    func fetchArticle(id: String) -> AnyPublisher<Article, Error> {
        let cacheKey = ContentCacheKey.article(id: id)
        return cacheEngine.fetch(key: cacheKey, label: "article (id: \(id))") {
            self.wrapped.fetchArticle(id: id)
        }
    }

    // MARK: - Cache Management

    /// Invalidates L1 memory cache for the given keys only.
    /// Disk cache is preserved as offline fallback.
    func invalidateCache(for keys: [ContentCacheKey]) {
        cacheEngine.invalidate(for: keys)
        Logger.shared.service("L1 cache invalidated for \(keys.count) key(s)", level: .debug)
    }

    /// Invalidates all L1 memory cache.
    /// Disk cache is preserved as offline fallback.
    func invalidateCache() {
        cacheEngine.invalidateAll()
        Logger.shared.service("L1 cache invalidated", level: .debug)
    }

    /// Invalidates both L1 (memory) and L2 (disk) caches.
    /// Used during sign-out to remove all cached user data.
    func invalidateAllCaches() {
        cacheEngine.invalidateEverything()
        Logger.shared.service("All caches invalidated (L1 + L2)", level: .debug)
    }
}
