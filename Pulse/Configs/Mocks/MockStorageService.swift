import Foundation

final class MockStorageService: StorageService {
    var bookmarkedArticles: [Article] = []
    var userPreferences: UserPreferences?
    var readArticles: [Article] = []

    // Error simulation properties
    var fetchBookmarksError: Error?
    var deleteArticleError: Error?
    var fetchPreferencesError: Error?
    var savePreferencesError: Error?
    var clearReadingHistoryError: Error?

    func saveArticle(_ article: Article) async throws {
        bookmarkedArticles.append(article)
    }

    func deleteArticle(_ article: Article) async throws {
        if let error = deleteArticleError {
            throw error
        }
        bookmarkedArticles.removeAll { $0.id == article.id }
    }

    func fetchBookmarkedArticles() async throws -> [Article] {
        if let error = fetchBookmarksError {
            throw error
        }
        return bookmarkedArticles
    }

    func isBookmarked(_ articleID: String) async -> Bool {
        bookmarkedArticles.contains { $0.id == articleID }
    }

    func saveUserPreferences(_ preferences: UserPreferences) async throws {
        if let error = savePreferencesError {
            throw error
        }
        userPreferences = preferences
    }

    func fetchUserPreferences() async throws -> UserPreferences? {
        if let error = fetchPreferencesError {
            throw error
        }
        return userPreferences
    }

    // MARK: - Reading History

    func markArticleAsRead(_ article: Article) async throws {
        if let index = readArticles.firstIndex(where: { $0.id == article.id }) {
            readArticles[index] = article
        } else {
            readArticles.append(article)
        }
    }

    func isRead(_ articleID: String) async -> Bool {
        readArticles.contains { $0.id == articleID }
    }

    func fetchReadArticleIDs() async throws -> Set<String> {
        Set(readArticles.map(\.id))
    }

    func fetchReadArticles() async throws -> [Article] {
        readArticles
    }

    func clearReadingHistory() async throws {
        if let error = clearReadingHistoryError {
            throw error
        }
        readArticles = []
    }

    func clearBookmarks() async throws {
        bookmarkedArticles = []
    }

    func clearUserPreferences() async throws {
        userPreferences = nil
    }

    func clearAllUserData() async throws {
        try await clearBookmarks()
        try await clearUserPreferences()
        try await clearReadingHistory()
    }

    func deduplicate() async throws -> Bool {
        false
    }
}
