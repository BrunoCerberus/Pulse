import Combine
import EntropyCore
import Foundation

/// Domain interactor for the Home feature.
///
/// Manages business logic and state for the main news feed, including:
/// - Loading breaking news carousel and headline articles
/// - Infinite scroll pagination with deduplication
/// - Pull-to-refresh with cache invalidation
/// - Article selection, bookmarking, and sharing
///
/// ## Data Flow
/// 1. Views dispatch `HomeDomainAction` via `dispatch(action:)`
/// 2. Interactor processes actions and updates `HomeDomainState`
/// 3. State changes are published via `statePublisher`
///
/// ## Dependencies
/// - `NewsService`: Fetches articles from Supabase backend
/// - `StorageService`: Persists reading history and bookmarks
@MainActor
final class HomeDomainInteractor: CombineInteractor {
    typealias DomainState = HomeDomainState
    typealias DomainAction = HomeDomainAction

    let newsService: NewsService
    private let storageService: StorageService
    let settingsService: SettingsService
    let analyticsService: AnalyticsService?
    let stateSubject = CurrentValueSubject<DomainState, Never>(.initial)
    var cancellables = Set<AnyCancellable>()
    private var backgroundTasks = Set<Task<Void, Never>>()
    /// Tracks the in-flight "current view" headlines fetch (initial load, category change,
    /// refresh, language-change reload) so a newer fetch supersedes the previous one.
    /// Pagination uses `cancellables` instead, since load-more must coexist.
    var headlinesCancellable: AnyCancellable?
    var preferredLanguage: String = "en"
    /// Backing store for the persisted category filter; injectable so tests
    /// don't share `.standard` with the rest of the suite.
    let defaults: UserDefaults

    var statePublisher: AnyPublisher<DomainState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    var currentState: DomainState {
        stateSubject.value
    }

    init(serviceLocator: ServiceLocator, defaults: UserDefaults = .standard) {
        self.defaults = defaults

        do {
            newsService = try serviceLocator.retrieve(NewsService.self)
        } catch {
            Logger.shared.service("Failed to retrieve NewsService: \(error)", level: .warning)
            newsService = LiveNewsService()
        }

        do {
            storageService = try serviceLocator.retrieve(StorageService.self)
        } catch {
            Logger.shared.service("Failed to retrieve StorageService: \(error)", level: .warning)
            storageService = LiveStorageService(enableCloudKit: false)
        }

        do {
            settingsService = try serviceLocator.retrieve(SettingsService.self)
        } catch {
            Logger.shared.service("Failed to retrieve SettingsService: \(error)", level: .warning)
            settingsService = LiveSettingsService(storageService: storageService)
        }

        analyticsService = try? serviceLocator.retrieve(AnalyticsService.self)

        // Observe preference changes to update followed topics when returning from Settings.
        // Ignore notifications we posted ourselves (from toggleTopic) so we don't redundantly
        // re-fetch — the local save path already updates state.followedTopics directly.
        NotificationCenter.default.publisher(for: .userPreferencesDidChange)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] note in
                guard let self, (note.object as AnyObject?) !== self else { return }
                loadFollowedTopicsAndCheckLanguage()
            }
            .store(in: &cancellables)

        // Observe reading history clear to reset read indicators
        NotificationCenter.default.publisher(for: .readingHistoryDidClear)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateState { state in
                    state.readArticleIDs = []
                    state.recentlyRead = []
                }
            }
            .store(in: &cancellables)

        // Refresh read indicators + recently-read list when CloudKit merges
        // remote bookmarks/history into the local store.
        NotificationCenter.default.publisher(for: .cloudSyncDidComplete)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.loadReadArticleIDs()
                self?.loadRecentlyRead()
            }
            .store(in: &cancellables)
    }

    func dispatch(action: DomainAction) {
        if handleLoadingActions(action) {
            return
        }
        if handleArticleActions(action) {
            return
        }
        handlePreferenceActions(action)
    }

    private func handleLoadingActions(_ action: DomainAction) -> Bool {
        switch action {
        case .loadInitialData:
            loadInitialData()
        case .loadMoreHeadlines:
            loadMoreHeadlines()
        case .refresh:
            refresh()
        case let .selectCategory(category):
            handleSelectCategory(category)
        default:
            return false
        }
        return true
    }

    private func handleArticleActions(_ action: DomainAction) -> Bool {
        switch action {
        case let .selectArticle(articleId):
            if let article = findArticle(by: articleId) {
                selectArticle(article)
            }
        case .clearSelectedArticle:
            clearSelectedArticle()
        case let .bookmarkArticle(articleId):
            if let article = findArticle(by: articleId) {
                toggleBookmark(article)
            }
        case let .shareArticle(articleId):
            if let article = findArticle(by: articleId) {
                shareArticle(article)
            }
        case .clearArticleToShare:
            clearArticleToShare()
        case let .selectRecentlyRead(articleId):
            selectRecentlyReadArticle(articleId)
        default:
            return false
        }
        return true
    }

    private func selectRecentlyReadArticle(_ articleId: String) {
        if let article = currentState.recentlyRead.first(where: { $0.id == articleId }) {
            selectArticle(article)
        }
    }

    private func handlePreferenceActions(_ action: DomainAction) {
        switch action {
        case let .toggleTopic(topic):
            toggleTopic(topic)
        case let .setEditingTopics(editing):
            setEditingTopics(editing)
        default:
            break
        }
    }

    private func findArticle(by id: String) -> Article? {
        currentState.breakingNews.first { $0.id == id }
            ?? currentState.headlines.first { $0.id == id }
    }

    deinit {
        // Cancel all pending tasks on deallocation
        for task in backgroundTasks {
            task.cancel()
        }
    }

    // deduplicateArticles and updateState moved to HomeDomainInteractor+DataLoading.swift
}

// MARK: - Home Data Flow

private extension HomeDomainInteractor {
    func loadInitialData() {
        guard !currentState.isLoading, !currentState.hasLoadedInitialData else {
            loadFollowedTopics()
            loadRecentlyRead()
            return
        }

        analyticsService?.logEvent(.screenView(screen: .home))

        updateState { state in
            state.isLoading = true
            state.error = nil
        }

        loadReadArticleIDs()
        loadRecentlyRead()

        // Load preferences first to get the correct language before fetching
        settingsService.fetchPreferences()
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    if case let .failure(error) = completion {
                        Logger.shared.service("Failed to load followed topics: \(error)", level: .warning)
                        // Still fetch headlines with default language on preference load failure
                        self?.fetchHeadlinesForCurrentCategory(page: 1)
                    }
                },
                receiveValue: { [weak self] preferences in
                    guard let self else { return }
                    preferredLanguage = preferences.preferredLanguage
                    updateState { state in
                        state.followedTopics = preferences.followedTopics
                        // Restore the last filter the user left the app on, as long as
                        // it's still a followed topic.
                        if let restored = persistedSelectedCategory,
                           preferences.followedTopics.contains(restored)
                        {
                            state.selectedCategory = restored
                        }
                    }
                    fetchHeadlinesForCurrentCategory(page: 1)
                },
            )
            .store(in: &cancellables)
    }

    func loadMoreHeadlines() {
        guard !currentState.isLoadingMore, currentState.hasMorePages else { return }

        updateState { state in
            state.isLoadingMore = true
        }

        // The Supabase backend ignores `country` (kept in the service protocol
        // for NewsService compatibility); "us" is a neutral default.
        let country = "us"
        let language = preferredLanguage
        let nextPage = currentState.currentPage + 1
        let selectedCategory = currentState.selectedCategory

        let headlinesPublisher: AnyPublisher<[Article], Error> = if let category = selectedCategory {
            newsService.fetchTopHeadlines(
                category: category,
                language: language,
                country: country,
                page: nextPage,
            )
        } else {
            newsService.fetchTopHeadlines(language: language, country: country, page: nextPage)
        }

        headlinesPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] completion in
                if case let .failure(error) = completion {
                    self?.analyticsService?.recordError(error)
                    self?.updateState { state in
                        state.isLoadingMore = false
                    }
                }
            } receiveValue: { [weak self] articles in
                guard let self else { return }
                updateState { state in
                    // Filter out media items (videos/podcasts) - they belong in MediaView
                    let nonMediaArticles = articles.filter { !$0.isMedia }
                    let existingIDs = Set(state.headlines.map(\.id) + state.breakingNews.map(\.id))
                    let newArticles = nonMediaArticles.filter { !existingIDs.contains($0.id) }
                    state.headlines.append(contentsOf: newArticles)
                    // Cap headlines to prevent unbounded memory growth during infinite scroll
                    let maxHeadlines = 500
                    if state.headlines.count > maxHeadlines {
                        state.headlines.removeFirst(state.headlines.count - maxHeadlines)
                    }
                    state.isLoadingMore = false
                    state.currentPage = nextPage
                    // Use unfiltered count for pagination: backend page size determines if more exist.
                    // Filtering happens client-side; backend doesn't know about media exclusion.
                    state.hasMorePages = articles.count >= 20
                }
            }
            .store(in: &cancellables)
    }

    func refresh() {
        resetStateForRefresh()
        loadFollowedTopics()
        loadRecentlyRead()
        fetchHeadlinesForCurrentCategory(page: 1, isRefreshing: true)
    }

    func handleSelectCategory(_ category: NewsCategory?) {
        guard category != currentState.selectedCategory else { return }
        if let category {
            analyticsService?.logEvent(.categorySelected(category: category.rawValue))
        }
        applyCategorySelection(category)
    }
}

// MARK: - Headlines Fetching

extension HomeDomainInteractor {
    func fetchHeadlinesForCurrentCategory(page: Int, isRefreshing: Bool = false) {
        // Supersede any in-flight "current view" fetch so a late response from the previous
        // category/language can't overwrite newer state. Pagination uses its own subscription.
        headlinesCancellable?.cancel()
        let country = "us"
        if let category = currentState.selectedCategory {
            headlinesCancellable = fetchCategoryHeadlines(
                category: category,
                country: country,
                page: page,
                isRefreshing: isRefreshing,
            )
            .sink { _ in }
        } else {
            headlinesCancellable = fetchAllHeadlines(country: country, page: page, isRefreshing: isRefreshing)
                .sink { _ in }
        }
    }
}

// MARK: - Home Article Actions

private extension HomeDomainInteractor {
    func selectArticle(_ article: Article) {
        analyticsService?.logEvent(.articleOpened(source: .home))
        updateState { state in
            state.selectedArticle = article
            state.readArticleIDs.insert(article.id)
        }
    }

    func clearSelectedArticle() {
        updateState { state in
            state.selectedArticle = nil
        }
    }

    func shareArticle(_ article: Article) {
        analyticsService?.logEvent(.articleShared)
        updateState { state in
            state.articleToShare = article
        }
    }

    func clearArticleToShare() {
        updateState { state in
            state.articleToShare = nil
        }
    }

    func toggleBookmark(_ article: Article) {
        let service = UncheckedSendableBox(value: storageService)
        trackBackgroundTask { [weak self] in
            guard let self else { return }
            let isBookmarked = await service.value.isBookmarked(article.id)
            if isBookmarked {
                try? await service.value.deleteArticle(article)
                await MainActor.run { self.analyticsService?.logEvent(.articleUnbookmarked) }
            } else {
                try? await service.value.saveArticle(article)
                await MainActor.run { self.analyticsService?.logEvent(.articleBookmarked) }
            }
        }
    }

    /// Safely tracks and auto-removes background tasks with proper cleanup on deinit.
    func trackBackgroundTask(_ operation: @escaping @Sendable () async -> Void) {
        let task = Task {
            await operation()
        }
        backgroundTasks.insert(task)

        Task { [weak self] in
            _ = await task.result
            self?.backgroundTasks.remove(task)
        }
    }
}

// MARK: - Home Preferences

private extension HomeDomainInteractor {
    func loadReadArticleIDs() {
        let service = UncheckedSendableBox(value: storageService)
        trackBackgroundTask { [weak self] in
            guard let self else { return }
            let readIDs = try? await service.value.fetchReadArticleIDs()
            await MainActor.run {
                self.updateState { state in
                    state.readArticleIDs = readIDs ?? []
                }
            }
        }
    }

    func loadRecentlyRead() {
        let service = UncheckedSendableBox(value: storageService)
        trackBackgroundTask { [weak self] in
            guard let self else { return }
            let articles = await (try? service.value.fetchReadArticles()) ?? []
            let recent = Array(articles.filter { !$0.isMedia }.prefix(10))
            await MainActor.run {
                self.updateState { state in
                    state.recentlyRead = recent
                }
            }
        }
    }
}
