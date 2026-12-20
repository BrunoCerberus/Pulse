import Combine
import EntropyCore
import Foundation

/// A decorator that wraps a MediaService implementation and adds tiered caching.
///
/// Uses the same two-level cache strategy as `CachingNewsService` (see
/// `TieredCacheEngine`):
/// - **L1 (memory)**: NSCache-based, 10-min TTL, cleared on memory warning
/// - **L2 (disk)**: File-based, 24-hour TTL, survives app restarts
///
/// When offline, serves stale data from either cache layer. When online,
/// network failures fall back to stale disk cache data.
final class CachingMediaService: MediaService {
    private let wrapped: MediaService
    private let cacheEngine: TieredCacheEngine

    /// Upper bound on how stale an L2 entry may be to still satisfy an *online*
    /// network-error fallback. Deliberately longer than `DiskContentCacheStore.diskTTL`
    /// (the normal L2-hit window): when the backend is reachable-but-failing it's
    /// better to serve slightly-older-than-TTL content than an error, but it MUST
    /// stay bounded so a dead backend eventually surfaces an error instead of
    /// looking like success forever (and pull-to-refresh silently no-opping).
    static let networkErrorStaleGrace: TimeInterval = TieredCacheEngine.networkErrorStaleGrace

    /// Creates a new caching media service.
    /// - Parameters:
    ///   - wrapped: The underlying media service to wrap
    ///   - cacheStore: The L1 memory cache store (defaults to LiveContentCacheStore)
    ///   - diskCacheStore: The L2 disk cache store (defaults to DiskContentCacheStore)
    ///   - networkMonitor: Network monitor for offline detection (optional)
    ///   - networkResilienceEnabled: Whether to apply retry/timeout on cache misses (default: true)
    init(
        wrapping wrapped: MediaService,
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

    // MARK: - MediaService Implementation

    func fetchMedia(type: MediaType?, language: String, page: Int) -> AnyPublisher<[Article], Error> {
        let cacheKey = ContentCacheKey.media(language: language, type: type?.rawValue, page: page)
        return cacheEngine.fetch(
            key: cacheKey,
            label: "media (lang: \(language), type: \(type?.rawValue ?? "all"), page: \(page))",
        ) {
            self.wrapped.fetchMedia(type: type, language: language, page: page)
        }
    }

    func fetchFeaturedMedia(type: MediaType?, language: String) -> AnyPublisher<[Article], Error> {
        let cacheKey = ContentCacheKey.featuredMedia(language: language, type: type?.rawValue)
        let label = "featured media (lang: \(language), type: \(type?.rawValue ?? "all"))"
        return cacheEngine.fetch(key: cacheKey, label: label) {
            self.wrapped.fetchFeaturedMedia(type: type, language: language)
        }
    }

    // MARK: - Cache Management

    /// Invalidates L1 memory cache for the given keys only.
    /// Disk cache is preserved as offline fallback.
    func invalidateCache(for keys: [ContentCacheKey]) {
        cacheEngine.invalidate(for: keys)
        Logger.shared.service("Media L1 cache invalidated for \(keys.count) key(s)", level: .debug)
    }

    /// Invalidates all L1 memory cache.
    /// Disk cache is preserved as offline fallback.
    func invalidateCache() {
        cacheEngine.invalidateAll()
        Logger.shared.service("Media L1 cache invalidated", level: .debug)
    }

    /// Invalidates both L1 (memory) and L2 (disk) caches.
    /// Used during sign-out to remove all cached user data.
    func invalidateAllCaches() {
        cacheEngine.invalidateEverything()
        Logger.shared.service("Media: all caches invalidated (L1 + L2)", level: .debug)
    }
}
