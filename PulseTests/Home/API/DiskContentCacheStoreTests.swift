import Foundation
@testable import Pulse
import Testing

@Suite("DiskContentCacheStore Tests")
struct DiskContentCacheStoreTests {
    let sut: DiskContentCacheStore
    let testDirectory: URL

    init() {
        testDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStoreTests_\(UUID().uuidString)", isDirectory: true)
        sut = DiskContentCacheStore(directory: testDirectory)
    }

    private func cleanup() {
        try? FileManager.default.removeItem(at: testDirectory)
    }

    // MARK: - Write/Read Tests

    @Test("Set and get article array")
    func setAndGetArticleArray() {
        defer { cleanup() }

        let articles = Article.mockArticles
        let key = ContentCacheKey.topHeadlines(language: "en", page: 1)
        let entry = CacheEntry(data: articles, timestamp: Date())

        sut.set(entry, for: key)

        let retrieved: CacheEntry<[Article]>? = sut.get(for: key)

        #expect(retrieved != nil)
        #expect(retrieved?.data.count == articles.count)
        #expect(retrieved?.data.first?.id == articles.first?.id)
    }

    @Test("Set and get single article")
    func setAndGetSingleArticle() {
        defer { cleanup() }

        let article = Article.mockArticles[0]
        let key = ContentCacheKey.article(id: article.id)
        let entry = CacheEntry(data: article, timestamp: Date())

        sut.set(entry, for: key)

        let retrieved: CacheEntry<Article>? = sut.get(for: key)

        #expect(retrieved != nil)
        #expect(retrieved?.data.id == article.id)
        #expect(retrieved?.data.title == article.title)
    }

    @Test("Get returns nil for nonexistent key")
    func getNonexistentKey() {
        defer { cleanup() }

        let key = ContentCacheKey.topHeadlines(language: "en", page: 99)
        let result: CacheEntry<[Article]>? = sut.get(for: key)

        #expect(result == nil)
    }

    // MARK: - TTL Tests

    @Test("Timestamp is preserved for TTL checking")
    func timestampPreserved() throws {
        defer { cleanup() }

        let articles = Article.mockArticles
        let key = ContentCacheKey.breakingNews(language: "en")
        let pastTimestamp = Date().addingTimeInterval(-3600)
        let entry = CacheEntry(data: articles, timestamp: pastTimestamp)

        sut.set(entry, for: key)

        let retrieved: CacheEntry<[Article]>? = sut.get(for: key)
        let unwrapped = try #require(retrieved)

        let timeDiff = Swift.abs(unwrapped.timestamp.timeIntervalSince(pastTimestamp))
        #expect(timeDiff < 1.0)
        #expect(unwrapped.isExpired(ttl: 1800))
    }

    // MARK: - Remove Tests

    @Test("Remove deletes specific cached entry")
    func removeSpecificEntry() {
        defer { cleanup() }

        let key1 = ContentCacheKey.topHeadlines(language: "en", page: 1)
        let key2 = ContentCacheKey.breakingNews(language: "en")
        let entry = CacheEntry(data: Article.mockArticles, timestamp: Date())

        sut.set(entry, for: key1)
        sut.set(entry, for: key2)

        sut.remove(for: key1)

        let removed: CacheEntry<[Article]>? = sut.get(for: key1)
        let kept: CacheEntry<[Article]>? = sut.get(for: key2)

        #expect(removed == nil)
        #expect(kept != nil)
    }

    @Test("RemoveAll clears all entries")
    func removeAllEntries() {
        defer { cleanup() }

        let key1 = ContentCacheKey.topHeadlines(language: "en", page: 1)
        let key2 = ContentCacheKey.breakingNews(language: "en")
        let entry = CacheEntry(data: Article.mockArticles, timestamp: Date())

        sut.set(entry, for: key1)
        sut.set(entry, for: key2)

        sut.removeAll()

        let result1: CacheEntry<[Article]>? = sut.get(for: key1)
        let result2: CacheEntry<[Article]>? = sut.get(for: key2)

        #expect(result1 == nil)
        #expect(result2 == nil)
    }

    // MARK: - Corrupted File Tests

    @Test("Get returns nil for corrupted file")
    func corruptedFileReturnsNil() {
        defer { cleanup() }

        // Write garbage data to a cache file
        let key = ContentCacheKey.topHeadlines(language: "en", page: 1)
        let sanitized = key.stringKey.replacingOccurrences(of: "/", with: "_")
        let fileURL = testDirectory.appendingPathComponent(sanitized + ".json")

        try? FileManager.default.createDirectory(at: testDirectory, withIntermediateDirectories: true)
        try? Data("not valid json".utf8).write(to: fileURL)

        let result: CacheEntry<[Article]>? = sut.get(for: key)

        #expect(result == nil)
    }

    // MARK: - Overwrite Tests

    @Test("Setting same key overwrites previous data")
    func overwriteExistingEntry() {
        defer { cleanup() }

        let key = ContentCacheKey.topHeadlines(language: "en", page: 1)
        let firstArticles = Array(Article.mockArticles.prefix(2))
        let secondArticles = Array(Article.mockArticles.prefix(4))

        sut.set(CacheEntry(data: firstArticles, timestamp: Date()), for: key)
        sut.set(CacheEntry(data: secondArticles, timestamp: Date()), for: key)

        let retrieved: CacheEntry<[Article]>? = sut.get(for: key)

        #expect(retrieved?.data.count == 4)
    }

    // MARK: - File Protection Migration Tests

    @Test("Init walks pre-existing files without corrupting them")
    func initWalksExistingFilesWithoutCorruption() throws {
        // Coverage target: `applyCompleteProtection(to:)` enumerates the
        // directory and re-applies `.complete` to every entry. We can't
        // assert the protection class itself on the simulator —
        // `attributesOfItem(atPath:)` doesn't expose `protectionKey` there —
        // but we *can* prove the loop runs by planting files first and
        // confirming they survive intact (instead of, say, being deleted or
        // truncated by a buggy migration).
        let migrationDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_Migration_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: migrationDirectory) }

        try FileManager.default.createDirectory(
            at: migrationDirectory,
            withIntermediateDirectories: true,
        )

        let legacyFile = migrationDirectory.appendingPathComponent("legacy.json")
        let secondFile = migrationDirectory.appendingPathComponent("other.json")
        try Data("legacy payload".utf8).write(to: legacyFile)
        try Data("second payload".utf8).write(to: secondFile)

        // Init triggers `applyCompleteProtection`, which iterates the
        // directory contents and calls `setAttributes` on each file.
        _ = DiskContentCacheStore(directory: migrationDirectory)

        let firstPayload = try Data(contentsOf: legacyFile)
        let secondPayload = try Data(contentsOf: secondFile)
        #expect(String(data: firstPayload, encoding: .utf8) == "legacy payload")
        #expect(String(data: secondPayload, encoding: .utf8) == "second payload")
    }

    @Test("Empty cache directory init does not crash")
    func emptyDirectoryInitDoesNotCrash() {
        let emptyDirectory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_Empty_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: emptyDirectory) }

        _ = DiskContentCacheStore(directory: emptyDirectory)

        #expect(FileManager.default.fileExists(atPath: emptyDirectory.path))
    }

    // MARK: - Legacy Country-Key Migration Tests

    /// Writes a cache file in the pre-`country`-removal `DiskCacheWrapper`
    /// shape under the given (legacy) filename stem.
    private func writeLegacyCacheFile(
        name: String,
        articles: [Article],
        to directory: URL,
    ) throws {
        struct LegacyWrapper: Codable {
            let timestamp: Date
            let payload: Data
        }
        let payload = try JSONEncoder().encode(articles)
        let wrapper = LegacyWrapper(timestamp: Date(), payload: payload)
        try JSONEncoder().encode(wrapper).write(to: directory.appendingPathComponent(name + ".json"))
    }

    private func fileExists(_ name: String, in directory: URL) -> Bool {
        FileManager.default.fileExists(atPath: directory.appendingPathComponent(name).path)
    }

    @Test("Migrates a legacy headlines file to the country-free key")
    func migratesLegacyHeadlinesFile() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_LegacyHeadlines_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let articles = Array(Article.mockArticles.prefix(2))
        try writeLegacyCacheFile(name: "en_headlines_us_p1", articles: articles, to: directory)

        let sut = DiskContentCacheStore(directory: directory)
        let retrieved: CacheEntry<[Article]>? = sut.get(for: .topHeadlines(language: "en", page: 1))

        let unwrapped = try #require(retrieved)
        #expect(unwrapped.data.count == 2)
        #expect(!fileExists("en_headlines_us_p1.json", in: directory))
        #expect(fileExists("en_headlines_p1.json", in: directory))
    }

    @Test("Migrates a legacy breaking-news file to the country-free key")
    func migratesLegacyBreakingFile() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_LegacyBreaking_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let articles = Array(Article.mockArticles.prefix(1))
        try writeLegacyCacheFile(name: "en_breaking_us", articles: articles, to: directory)

        let sut = DiskContentCacheStore(directory: directory)
        let retrieved: CacheEntry<[Article]>? = sut.get(for: .breakingNews(language: "en"))

        let unwrapped = try #require(retrieved)
        #expect(unwrapped.data.count == 1)
        #expect(!fileExists("en_breaking_us.json", in: directory))
        #expect(fileExists("en_breaking.json", in: directory))
    }

    @Test("Migrates a legacy category file to the country-free key")
    func migratesLegacyCategoryFile() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_LegacyCategory_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let articles = Array(Article.mockArticles.prefix(3))
        try writeLegacyCacheFile(name: "en_category_technology_us_p1", articles: articles, to: directory)

        let sut = DiskContentCacheStore(directory: directory)
        let retrieved: CacheEntry<[Article]>? = sut.get(
            for: .categoryHeadlines(language: "en", category: .technology, page: 1),
        )

        let unwrapped = try #require(retrieved)
        #expect(unwrapped.data.count == 3)
        #expect(!fileExists("en_category_technology_us_p1.json", in: directory))
        #expect(fileExists("en_category_technology_p1.json", in: directory))
    }

    @Test("Drops a legacy file when the current-format file already exists")
    func dropsLegacyFileWhenCurrentExists() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_LegacyConflict_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let legacyArticles = Array(Article.mockArticles.prefix(2))
        let currentArticles = Array(Article.mockArticles.prefix(1))
        try writeLegacyCacheFile(name: "en_headlines_us_p1", articles: legacyArticles, to: directory)
        try writeLegacyCacheFile(name: "en_headlines_p1", articles: currentArticles, to: directory)

        let sut = DiskContentCacheStore(directory: directory)

        // The stale legacy copy is removed; the current file is preserved.
        #expect(!fileExists("en_headlines_us_p1.json", in: directory))
        #expect(fileExists("en_headlines_p1.json", in: directory))

        let retrieved: CacheEntry<[Article]>? = sut.get(for: .topHeadlines(language: "en", page: 1))
        #expect(retrieved?.data.count == 1)
    }

    @Test("Leaves current-format files untouched during migration")
    func leavesCurrentFormatFilesUntouched() throws {
        let directory = FileManager.default.temporaryDirectory
            .appendingPathComponent("DiskContentCacheStore_Current_\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: directory) }
        try FileManager.default.createDirectory(at: directory, withIntermediateDirectories: true)

        let twoArticles = Array(Article.mockArticles.prefix(2))
        let oneArticle = Array(Article.mockArticles.prefix(1))
        try writeLegacyCacheFile(name: "en_headlines_p1", articles: twoArticles, to: directory)
        try writeLegacyCacheFile(name: "en_media_all_p1", articles: oneArticle, to: directory)

        _ = DiskContentCacheStore(directory: directory)

        #expect(fileExists("en_headlines_p1.json", in: directory))
        #expect(fileExists("en_media_all_p1.json", in: directory))

        let sut = DiskContentCacheStore(directory: directory)
        let headlines: CacheEntry<[Article]>? = sut.get(for: .topHeadlines(language: "en", page: 1))
        #expect(headlines?.data.count == 2)
    }
}
