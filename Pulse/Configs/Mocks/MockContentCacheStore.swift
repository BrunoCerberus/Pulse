import Foundation

final class MockContentCacheStore: ContentCacheStore {
    private var storage: [String: Any] = [:]

    // Tracking properties for tests
    var getCallCount = 0
    var setCallCount = 0
    var removeCallCount = 0
    var removeAllCallCount = 0

    func get<T>(for key: ContentCacheKey) -> CacheEntry<T>? {
        getCallCount += 1
        return storage[key.stringKey] as? CacheEntry<T>
    }

    func set(_ entry: CacheEntry<some Any>, for key: ContentCacheKey) {
        setCallCount += 1
        storage[key.stringKey] = entry
    }

    func remove(for key: ContentCacheKey) {
        removeCallCount += 1
        storage.removeValue(forKey: key.stringKey)
    }

    func removeAll() {
        removeAllCallCount += 1
        storage.removeAll()
    }

    /// Helper to check if a key exists in the cache
    func contains(key: ContentCacheKey) -> Bool {
        storage[key.stringKey] != nil
    }
}
