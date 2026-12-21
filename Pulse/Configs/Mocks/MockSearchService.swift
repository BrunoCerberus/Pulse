import Combine
import Foundation

final class MockSearchService: SearchService {
    var searchResult: Result<[Article], Error> = .success(Article.mockArticles)
    var suggestionsResult: [String] = ["Swift", "iOS", "Apple", "Technology"]
    var clearRecentSearchesCallCount = 0
    var lastSearchLanguage: String?

    func search(query _: String, language: String, page _: Int, sortBy _: String) -> AnyPublisher<[Article], Error> {
        lastSearchLanguage = language
        return searchResult.publisher.eraseToAnyPublisher()
    }

    func getSuggestions(for query: String) -> AnyPublisher<[String], Never> {
        Just(suggestionsResult.filter { $0.localizedStandardContains(query) })
            .eraseToAnyPublisher()
    }

    func clearRecentSearches() {
        clearRecentSearchesCallCount += 1
    }
}
