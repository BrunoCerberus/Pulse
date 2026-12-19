import EntropyCore
import Foundation
import UIKit

// MARK: - Cache Entry

/// A generic cache entry that holds data along with its timestamp for TTL validation.
struct CacheEntry<T> {
    let data: T
    let timestamp: Date

    /// Checks if the cache entry has expired based on the given TTL.
    /// - Parameter ttl: Time-to-live in seconds
    /// - Returns: `true` if the entry has expired, `false` otherwise
    func isExpired(ttl: TimeInterval) -> Bool {
        Date.now.timeIntervalSince(timestamp) >= ttl
    }
}

// MARK: - Cache Key

/// Represents the different types of cacheable news content with their unique identifiers.
enum ContentCacheKey: Hashable {
    case breakingNews(language: String)
    case topHeadlines(language: String, page: Int)
    case categoryHeadlines(language: String, category: NewsCategory, page: Int)
    case article(id: String)
    case media(language: String, type: String?, page: Int)
    case featuredMedia(language: String, type: String?)

    /// String representation of the cache key for NSCache storage.
    var stringKey: String {
        switch self {
        case let .breakingNews(language):
            "\(language)_breaking"
        case let .topHeadlines(language, page):
            "\(language)_headlines_p\(page)"
        case let .categoryHeadlines(language, category, page):
            "\(language)_category_\(category.rawValue)_p\(page)"
        case let .article(id):
            "article_\(id)"
        case let .media(language, type, page):
            "\(language)_media_\(type ?? "all")_p\(page)"
        case let .featuredMedia(language, type):
            "\(language)_featured_media_\(type ?? "all")"
        }
    }
}

// MARK: - Cache TTL Configuration

/// Defines time-to-live for cached content.
enum ContentCacheTTL {
    /// Default TTL for all cached content (10 minutes)
    static let `default`: TimeInterval = 10 * 60
}

// MARK: - Cache Store Protocol

/// Protocol defining the interface for news cache storage.
protocol ContentCacheStore: AnyObject {
    /// Retrieves a cached entry for the given key.
    ///
    /// - Parameter key: The cache key to look up
    /// - Returns: The cached entry only when it exists **and** the requested `T`
    ///   matches the stored payload's type. Type-erased stores cannot distinguish
    ///   a wrong-type lookup from a miss, so `nil` is also returned when the
    ///   entry exists with a different `T`. Callers treat both as a miss.
    func get<T>(for key: ContentCacheKey) -> CacheEntry<T>?

    /// Stores a cache entry for the given key.
    /// - Parameters:
    ///   - entry: The cache entry to store
    ///   - key: The cache key to associate with the entry
    func set(_ entry: CacheEntry<some Any>, for key: ContentCacheKey)

    /// Removes a specific cached entry.
    /// - Parameter key: The cache key to remove
    func remove(for key: ContentCacheKey)

    /// Removes all cached entries.
    func removeAll()
}

// MARK: - Live Cache Store Implementation

/// NSCache-based implementation of ContentCacheStore with memory-aware limits.
final class LiveContentCacheStore: ContentCacheStore, @unchecked Sendable {
    /// Internal wrapper to allow storing any type in NSCache
    private final class CacheEntryWrapper: NSObject {
        let entry: Any

        init(entry: Any) {
            self.entry = entry
        }
    }

    private let cache: NSCache<NSString, CacheEntryWrapper>
    private var memoryWarningObserver: NSObjectProtocol?

    init() {
        cache = NSCache()
        // Limit to 100 entries (reasonable for news content)
        cache.countLimit = 100
        // Limit total cost to 50MB (rough estimate)
        cache.totalCostLimit = 50 * 1024 * 1024

        // Clear cache on memory warning
        memoryWarningObserver = NotificationCenter.default.addObserver(
            forName: UIApplication.didReceiveMemoryWarningNotification,
            object: nil,
            queue: .main,
        ) { [weak self] _ in
            self?.removeAll()
            Logger.shared.service("News cache cleared due to memory warning", level: .info)
        }
    }

    deinit {
        if let observer = memoryWarningObserver {
            NotificationCenter.default.removeObserver(observer)
        }
    }

    func get<T>(for key: ContentCacheKey) -> CacheEntry<T>? {
        let nsKey = key.stringKey as NSString
        guard let wrapper = cache.object(forKey: nsKey),
              let entry = wrapper.entry as? CacheEntry<T>
        else {
            return nil
        }
        return entry
    }

    func set(_ entry: CacheEntry<some Any>, for key: ContentCacheKey) {
        let nsKey = key.stringKey as NSString
        let wrapper = CacheEntryWrapper(entry: entry)
        // Estimate cost based on data type
        let cost = estimateCost(for: entry.data)
        cache.setObject(wrapper, forKey: nsKey, cost: cost)
    }

    func remove(for key: ContentCacheKey) {
        let nsKey = key.stringKey as NSString
        cache.removeObject(forKey: nsKey)
    }

    func removeAll() {
        cache.removeAllObjects()
    }

    /// Estimates memory cost for cache entries to help NSCache manage memory.
    private func estimateCost(for data: Any) -> Int {
        switch data {
        case let articles as [Article]:
            // ~4KB per article (title, description, URLs, source data)
            articles.count * 4096
        case _ as Article:
            4096
        default:
            1024
        }
    }
}
