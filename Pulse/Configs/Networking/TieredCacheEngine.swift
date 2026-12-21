import Combine
import EntropyCore
import Foundation

/**
 * Shared L1/L2 tiered-cache engine used by `CachingNewsService` and
 * `CachingMediaService`.
 *
 * Strategy:
 * 1. L1 hit (non-expired) → return immediately
 * 2. L2 hit (non-expired) → promote to L1, return
 * 3. Offline: serve stale from L1 or L2; if nothing → `PulseError.offlineNoCache`
 * 4. Online: network fetch → write-through L1+L2; on failure → bounded-stale L2
 */
final class TieredCacheEngine {
    let memoryCacheStore: ContentCacheStore
    let diskCacheStore: ContentCacheStore?

    private let networkMonitor: NetworkMonitorService?
    private let networkResilienceEnabled: Bool

    /// Upper bound on how stale an L2 entry may be to still satisfy an *online*
    /// network-error fallback. Deliberately longer than `DiskContentCacheStore.diskTTL`
    /// (the normal L2-hit window): when the backend is reachable-but-failing it's
    /// better to serve slightly-older-than-TTL content than an error, but it MUST
    /// stay bounded so a dead backend eventually surfaces an error instead of
    /// looking like success forever (and pull-to-refresh silently no-opping).
    static let networkErrorStaleGrace: TimeInterval = 48 * 60 * 60

    init(
        memoryCacheStore: ContentCacheStore,
        diskCacheStore: ContentCacheStore? = nil,
        networkMonitor: NetworkMonitorService? = nil,
        networkResilienceEnabled: Bool = true,
    ) {
        self.memoryCacheStore = memoryCacheStore
        self.diskCacheStore = diskCacheStore
        self.networkMonitor = networkMonitor
        self.networkResilienceEnabled = networkResilienceEnabled
    }

    // MARK: - Fetch

    func fetch<T>(
        key: ContentCacheKey,
        label: String,
        networkFetch: @escaping () -> AnyPublisher<T, Error>,
    ) -> AnyPublisher<T, Error> {
        // 1. Check L1 (memory) cache
        if let cached: CacheEntry<T> = memoryCacheStore.get(for: key),
           !cached.isExpired(ttl: ContentCacheTTL.default)
        {
            Logger.shared.service("L1 cache hit for \(label)", level: .debug)
            return Just(cached.data).setFailureType(to: Error.self).eraseToAnyPublisher()
        }

        // 2. Check L2 (disk) cache
        if let diskCached: CacheEntry<T> = diskCacheStore?.get(for: key),
           !diskCached.isExpired(ttl: DiskContentCacheStore.diskTTL)
        {
            Logger.shared.service("L2 cache hit for \(label)", level: .debug)
            memoryCacheStore.set(diskCached, for: key)
            return Just(diskCached.data).setFailureType(to: Error.self).eraseToAnyPublisher()
        }

        // 3. If offline: serve stale data or fail
        if networkMonitor?.isConnected == false {
            return serveStaleOrFail(key: key, label: label)
        }

        // 4. Online: fetch from network, write-through to both caches
        // Retry budget: 2 retries × 15s timeout = up to ~48s worst case per cache miss
        // (includes exponential backoff delays: 1s + 2s). Retries re-attempt the full fallback chain.
        Logger.shared.service("Cache miss for \(label)", level: .debug)
        let fetch = networkFetch()
        let resilientFetch = networkResilienceEnabled
            ? fetch.withNetworkResilience()
            : fetch.eraseToAnyPublisher()
        return resilientFetch
            .handleEvents(receiveOutput: { [weak self] data in
                let entry = CacheEntry(data: data, timestamp: .now)
                self?.memoryCacheStore.set(entry, for: key)
                self?.diskCacheStore?.set(entry, for: key)
            })
            .catch { [weak self] error -> AnyPublisher<T, Error> in
                self?.serveBoundedStale(key: key, label: label, error: error)
                    ?? Fail(error: error).eraseToAnyPublisher()
            }
            .eraseToAnyPublisher()
    }

    // MARK: - Invalidation

    /// Removes the given keys from L1 only; disk cache is preserved as offline fallback.
    func invalidate(for keys: [ContentCacheKey]) {
        for key in keys {
            memoryCacheStore.remove(for: key)
        }
    }

    /// Removes all L1 entries; disk cache is preserved as offline fallback.
    func invalidateAll() {
        memoryCacheStore.removeAll()
    }

    /// Removes all entries from both L1 and L2 (sign-out path).
    func invalidateEverything() {
        memoryCacheStore.removeAll()
        diskCacheStore?.removeAll()
    }

    // MARK: - Private

    private func serveBoundedStale<T>(key: ContentCacheKey, label: String, error: Error) -> AnyPublisher<T, Error> {
        // On network failure, fall back to disk cache only if still within the
        // bounded staleness grace window - otherwise propagate the error so the
        // interactor surfaces an error/offline state instead of a dead backend
        // looking like success forever (and pull-to-refresh silently no-opping).
        if let staleL2: CacheEntry<T> = diskCacheStore?.get(for: key),
           !staleL2.isExpired(ttl: Self.networkErrorStaleGrace)
        {
            Logger.shared.service(
                "Network error, serving bounded-stale L2 for \(label): \(error)",
                level: .warning,
            )
            return Just(staleL2.data).setFailureType(to: Error.self).eraseToAnyPublisher()
        }
        return Fail(error: error).eraseToAnyPublisher()
    }

    private func serveStaleOrFail<T>(key: ContentCacheKey, label: String) -> AnyPublisher<T, Error> {
        if let staleL1: CacheEntry<T> = memoryCacheStore.get(for: key) {
            Logger.shared.service("Offline: serving stale L1 for \(label)", level: .debug)
            return Just(staleL1.data).setFailureType(to: Error.self).eraseToAnyPublisher()
        }
        if let staleL2: CacheEntry<T> = diskCacheStore?.get(for: key) {
            Logger.shared.service("Offline: serving stale L2 for \(label)", level: .debug)
            return Just(staleL2.data).setFailureType(to: Error.self).eraseToAnyPublisher()
        }
        Logger.shared.service("Offline: no cache for \(label)", level: .debug)
        return Fail(error: PulseError.offlineNoCache).eraseToAnyPublisher()
    }
}
