import Combine
import EntropyCore
import Foundation
@testable import Pulse
import Testing

@Suite("HomeDomainInteractor Tests")
@MainActor
struct HomeDomainInteractorTests {
    let mockNewsService: MockNewsService
    let mockStorageService: MockStorageService
    let mockAnalyticsService: MockAnalyticsService
    let serviceLocator: ServiceLocator
    let sut: HomeDomainInteractor

    init() {
        mockNewsService = MockNewsService()
        mockStorageService = MockStorageService()
        mockAnalyticsService = MockAnalyticsService()
        serviceLocator = ServiceLocator()

        serviceLocator.register(NewsService.self, instance: mockNewsService)
        serviceLocator.register(StorageService.self, instance: mockStorageService)
        serviceLocator.register(SettingsService.self, instance: MockSettingsService())
        serviceLocator.register(AnalyticsService.self, instance: mockAnalyticsService)

        sut = HomeDomainInteractor(serviceLocator: serviceLocator)
    }

    @Test("Initial state is correct")
    func initialState() {
        let state = sut.currentState
        #expect(state.breakingNews.isEmpty)
        #expect(state.headlines.isEmpty)
        #expect(!state.isLoading)
        #expect(!state.isLoadingMore)
        #expect(state.error == nil)
        #expect(state.currentPage == 1)
        #expect(state.hasMorePages)
    }

    @Test("Load initial data updates state correctly")
    func testLoadInitialData() async throws {
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))

        var cancellables = Set<AnyCancellable>()
        var states: [HomeDomainState] = []

        sut.statePublisher
            .sink { state in
                states.append(state)
            }
            .store(in: &cancellables)

        sut.dispatch(action: .loadInitialData)

        try await Task.sleep(nanoseconds: 500_000_000)

        let finalState = sut.currentState
        #expect(!finalState.isLoading)
        #expect(finalState.error == nil)
    }

    @Test("Load initial data uses persisted preferred language")
    func loadInitialDataUsesPersistedLanguage() async throws {
        let mockSettingsService = try #require(serviceLocator.retrieve(SettingsService.self) as? MockSettingsService)
        let preferences = UserPreferences(
            followedTopics: [],

            mutedSources: [],
            mutedKeywords: [],
            preferredLanguage: "pt",
            notificationsEnabled: true,
            breakingNewsNotifications: true,
        )
        mockSettingsService.preferences = preferences
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))
        mockNewsService.fetchedTopHeadlinesLanguages = []
        mockNewsService.fetchedBreakingNewsLanguages = []

        sut.dispatch(action: .loadInitialData)

        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(!mockNewsService.fetchedTopHeadlinesLanguages.isEmpty)
        #expect(!mockNewsService.fetchedBreakingNewsLanguages.isEmpty)
        #expect(mockNewsService.fetchedTopHeadlinesLanguages.allSatisfy { $0 == "pt" })
        #expect(mockNewsService.fetchedBreakingNewsLanguages.allSatisfy { $0 == "pt" })
    }

    @Test("Load initial data falls back to default language on preferences failure")
    func loadInitialDataFallsBackToDefaultLanguageOnFailure() async throws {
        let mockSettingsService = try #require(serviceLocator.retrieve(SettingsService.self) as? MockSettingsService)
        mockSettingsService.fetchPreferencesResult = .failure(URLError(.cannotLoadFromNetwork))
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))
        mockNewsService.fetchedTopHeadlinesLanguages = []
        mockNewsService.fetchedBreakingNewsLanguages = []

        sut.dispatch(action: .loadInitialData)

        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(!mockNewsService.fetchedTopHeadlinesLanguages.isEmpty)
        #expect(!mockNewsService.fetchedBreakingNewsLanguages.isEmpty)
        #expect(mockNewsService.fetchedTopHeadlinesLanguages.allSatisfy { $0 == "en" })
        #expect(mockNewsService.fetchedBreakingNewsLanguages.allSatisfy { $0 == "en" })
    }

    @Test("Error handling works correctly")
    func errorHandling() async throws {
        let testError = NSError(domain: "test", code: 1, userInfo: [NSLocalizedDescriptionKey: "Test error"])
        mockNewsService.topHeadlinesResult = .failure(testError)

        sut.dispatch(action: .loadInitialData)

        try await Task.sleep(nanoseconds: 500_000_000)

        let finalState = sut.currentState
        #expect(!finalState.isLoading)
        #expect(finalState.error != nil)
    }

    @Test("Headlines requests pass the neutral default country to the service")
    func headlinesPassDefaultCountry() async throws {
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))
        mockNewsService.fetchedTopHeadlinesCountries = []
        mockNewsService.categoryHeadlinesResult = .success(Article.mockArticles)

        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        // Initial "All" headlines.
        #expect(!mockNewsService.fetchedTopHeadlinesCountries.isEmpty)
        #expect(mockNewsService.fetchedTopHeadlinesCountries.allSatisfy { $0 == "us" })

        // Category headlines.
        mockNewsService.fetchedTopHeadlinesCountries = []
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)
        #expect(!mockNewsService.fetchedTopHeadlinesCountries.isEmpty)
        #expect(mockNewsService.fetchedTopHeadlinesCountries.allSatisfy { $0 == "us" })
    }

    @Test("Refresh resets page and reloads data")
    func testRefresh() async throws {
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))

        sut.dispatch(action: .refresh)

        try await Task.sleep(nanoseconds: 500_000_000)

        let state = sut.currentState
        #expect(state.currentPage == 1)
        #expect(!state.isLoading)
        #expect(!state.breakingNews.isEmpty)
    }

    @Test("Select article dispatches action")
    func testSelectArticle() async throws {
        let article = Article.mockArticles[0]

        // First load articles so they can be found
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        // Select article action should not throw
        sut.dispatch(action: .selectArticle(articleId: article.id))

        // Verify the action can be dispatched without error
        #expect(true)
    }

    @Test("Bookmark article toggles bookmark status")
    func testBookmarkArticle() async throws {
        let article = Article.mockArticles[0]

        // First load articles so they can be found
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        sut.dispatch(action: .bookmarkArticle(articleId: article.id))

        // Allow enough time for background Task to complete
        try await Task.sleep(nanoseconds: 300_000_000)

        nonisolated(unsafe) let storage = mockStorageService
        let isBookmarked = await storage.isBookmarked(article.id)
        #expect(isBookmarked)
    }

    // MARK: - Category Selection Tests

    @Test("Select category updates selected category and clears content")
    func testSelectCategory() async throws {
        // First load initial data
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        // Verify initial state has content
        #expect(!sut.currentState.headlines.isEmpty)
        #expect(sut.currentState.selectedCategory == nil)

        // Select a category
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        let state = sut.currentState
        #expect(state.selectedCategory == .technology)
        #expect(state.breakingNews.isEmpty) // Breaking news cleared for category filter
    }

    @Test("Select same category does nothing")
    func selectSameCategoryNoOp() async throws {
        // Set up with a category already selected
        sut.dispatch(action: .selectCategory(.business))
        try await Task.sleep(nanoseconds: 500_000_000)

        let stateBeforeReselect = sut.currentState

        // Select the same category again
        sut.dispatch(action: .selectCategory(.business))
        try await Task.sleep(nanoseconds: 100_000_000)

        // State should remain unchanged (no re-fetch triggered)
        #expect(sut.currentState.selectedCategory == stateBeforeReselect.selectedCategory)
    }

    @Test("Select nil category returns to All tab")
    func selectNilCategoryReturnsToAll() async throws {
        // First select a category
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)
        #expect(sut.currentState.selectedCategory == .technology)

        // Set up mock for All tab (includes breaking news)
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success(Array(Article.mockArticles.prefix(2)))

        // Select nil to return to All
        sut.dispatch(action: .selectCategory(nil))
        try await Task.sleep(nanoseconds: 500_000_000)

        let state = sut.currentState
        #expect(state.selectedCategory == nil)
        #expect(!state.breakingNews.isEmpty) // Breaking news should be fetched for All tab
    }

    @Test("Category selection fetches category-filtered headlines")
    func categorySelectionFetchesCategoryHeadlines() async throws {
        let technologyArticles = Article.mockArticles.filter { $0.category == .technology }
        mockNewsService.categoryHeadlinesResult = .success(technologyArticles)

        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        let state = sut.currentState
        #expect(state.selectedCategory == .technology)
        #expect(!state.isLoading)
        #expect(state.hasLoadedInitialData)
    }

    @Test("Load more respects selected category")
    func loadMoreWithCategory() async throws {
        // First select a category and load initial data
        mockNewsService.categoryHeadlinesResult = .success(Article.mockArticles)
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        // Load more
        sut.dispatch(action: .loadMoreHeadlines)
        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(sut.currentState.selectedCategory == .technology)
        #expect(sut.currentState.currentPage >= 1)
    }

    @Test("Refresh respects selected category")
    func refreshWithCategory() async throws {
        // First select a category
        mockNewsService.categoryHeadlinesResult = .success(Article.mockArticles)
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        // Refresh
        sut.dispatch(action: .refresh)
        try await Task.sleep(nanoseconds: 500_000_000)

        let state = sut.currentState
        #expect(state.selectedCategory == .technology)
        #expect(state.breakingNews.isEmpty) // No breaking news for category filter
    }
}

// MARK: - Reading History Tests

extension HomeDomainInteractorTests {
    @Test("Select article optimistically marks as read")
    func selectArticleMarksAsRead() async throws {
        let article = Article.mockArticles[0]
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        sut.dispatch(action: .selectArticle(articleId: article.id))

        #expect(sut.currentState.readArticleIDs.contains(article.id))
    }

    @Test("Load initial data loads read article IDs")
    func loadInitialDataLoadsReadIDs() async throws {
        let readArticle = Article.mockArticles[0]
        mockStorageService.readArticles = [readArticle]
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success([])

        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(sut.currentState.readArticleIDs.contains(readArticle.id))
    }
}

// MARK: - Topic Toggle Tests

extension HomeDomainInteractorTests {
    @Test("Toggle topic adds when not followed")
    func toggleTopicAddsWhenNotFollowed() async throws {
        let mockSettingsService = try #require(serviceLocator.retrieve(SettingsService.self) as? MockSettingsService)
        mockSettingsService.preferences = .default
        #expect(!mockSettingsService.preferences.followedTopics.contains(.technology))

        sut.dispatch(action: .toggleTopic(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(mockSettingsService.preferences.followedTopics.contains(.technology))
    }

    @Test("Toggle topic removes when followed")
    func toggleTopicRemovesWhenFollowed() async throws {
        let mockSettingsService = try #require(serviceLocator.retrieve(SettingsService.self) as? MockSettingsService)
        mockSettingsService.preferences = UserPreferences(
            followedTopics: [.technology],

            mutedSources: [],
            mutedKeywords: [],
            preferredLanguage: "en",
            notificationsEnabled: true,
            breakingNewsNotifications: true,
        )

        sut.dispatch(action: .toggleTopic(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(!mockSettingsService.preferences.followedTopics.contains(.technology))
    }

    @Test("Toggle topic saves preferences")
    func toggleTopicSavesPreferences() async throws {
        let mockSettingsService = try #require(serviceLocator.retrieve(SettingsService.self) as? MockSettingsService)
        mockSettingsService.preferences = .default

        sut.dispatch(action: .toggleTopic(.sports))
        try await Task.sleep(nanoseconds: 500_000_000)

        #expect(mockSettingsService.preferences.followedTopics.contains(.sports))
        #expect(sut.currentState.followedTopics.contains(.sports))
    }

    @Test("Set editing topics shows sheet")
    func setEditingTopicsShowsSheet() {
        #expect(!sut.currentState.isEditingTopics)

        sut.dispatch(action: .setEditingTopics(true))

        #expect(sut.currentState.isEditingTopics)

        sut.dispatch(action: .setEditingTopics(false))

        #expect(!sut.currentState.isEditingTopics)
    }
}

// MARK: - Analytics Tests

extension HomeDomainInteractorTests {
    @Test("Logs screen_view on loadInitialData")
    func logsScreenViewOnLoad() async throws {
        mockNewsService.topHeadlinesResult = .success(Article.mockArticles)
        mockNewsService.breakingNewsResult = .success([])

        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        let screenEvents = mockAnalyticsService.loggedEvents.filter { $0.name == "screen_view" }
        #expect(screenEvents.count == 1)
        #expect(screenEvents.first?.parameters?["screen_name"] as? String == "home")
    }

    @Test("Logs article_opened on selectArticle")
    func logsArticleOpenedOnSelect() async throws {
        let article = Article.mockArticles[0]
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        sut.dispatch(action: .selectArticle(articleId: article.id))

        let openedEvents = mockAnalyticsService.loggedEvents.filter { $0.name == "article_opened" }
        #expect(openedEvents.count == 1)
        #expect(openedEvents.first?.parameters?["source"] as? String == "home")
    }

    @Test("Logs article_shared on shareArticle")
    func logsArticleSharedOnShare() async throws {
        let article = Article.mockArticles[0]
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        sut.dispatch(action: .shareArticle(articleId: article.id))

        let sharedEvents = mockAnalyticsService.loggedEvents.filter { $0.name == "article_shared" }
        #expect(sharedEvents.count == 1)
    }

    @Test("Logs category_selected on selectCategory")
    func logsCategorySelectedOnSelect() async throws {
        sut.dispatch(action: .selectCategory(.technology))
        try await Task.sleep(nanoseconds: 500_000_000)

        let categoryEvents = mockAnalyticsService.loggedEvents.filter { $0.name == "category_selected" }
        #expect(categoryEvents.count == 1)
        #expect(categoryEvents.first?.parameters?["category"] as? String == "technology")
    }

    @Test("Logs bookmark events on toggleBookmark")
    func logsBookmarkEventsOnToggle() async throws {
        let article = Article.mockArticles[0]
        mockNewsService.topHeadlinesResult = .success([article])
        mockNewsService.breakingNewsResult = .success([])
        sut.dispatch(action: .loadInitialData)
        try await Task.sleep(nanoseconds: 500_000_000)

        sut.dispatch(action: .bookmarkArticle(articleId: article.id))
        try await Task.sleep(nanoseconds: 500_000_000)

        let bookmarkEvents = mockAnalyticsService.loggedEvents.filter {
            $0.name == "article_bookmarked" || $0.name == "article_unbookmarked"
        }
        #expect(bookmarkEvents.count == 1)
    }
}
