import Combine
import EntropyCore
import Foundation

/// Domain interactor for the Search feature.
///
/// Manages business logic and state for article search, including:
/// - Full-text search with pagination
/// - Autocomplete suggestions
/// - Sort options (relevance, date, popularity)
/// - Reading history tracking for selected articles
///
/// ## Data Flow
/// 1. Views dispatch `SearchDomainAction` via `dispatch(action:)`
/// 2. Interactor processes actions and updates `SearchDomainState`
/// 3. State changes are published via `statePublisher`
///
/// ## Dependencies
/// - `SearchService`: Performs search queries
/// - `StorageService`: Persists reading history
@MainActor
final class SearchDomainInteractor: CombineInteractor {
    typealias DomainState = SearchDomainState
    typealias DomainAction = SearchDomainAction

    private let searchService: SearchService
    private let storageService: StorageService
    private let analyticsService: AnalyticsService?
    private let stateSubject = CurrentValueSubject<DomainState, Never>(.initial)
    private let suggestionQuerySubject = PassthroughSubject<String, Never>()
    private var cancellables = Set<AnyCancellable>()
    private var searchCancellable: AnyCancellable?
    private var suggestionCancellable: AnyCancellable?
    private var backgroundTasks = Set<Task<Void, Never>>()

    var statePublisher: AnyPublisher<DomainState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    var currentState: DomainState {
        stateSubject.value
    }

    init(serviceLocator: ServiceLocator) {
        do {
            searchService = try serviceLocator.retrieve(SearchService.self)
        } catch {
            Logger.shared.service("Failed to retrieve SearchService: \(error)", level: .warning)
            searchService = LiveSearchService()
        }

        do {
            storageService = try serviceLocator.retrieve(StorageService.self)
        } catch {
            Logger.shared.service("Failed to retrieve StorageService: \(error)", level: .warning)
            storageService = LiveStorageService(enableCloudKit: false)
        }

        analyticsService = try? serviceLocator.retrieve(AnalyticsService.self)

        setupSuggestionDebounce()
        loadReadArticleIDs()

        // Observe reading history clear to reset read indicators
        NotificationCenter.default.publisher(for: .readingHistoryDidClear)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.updateState { state in
                    state.readArticleIDs = []
                }
            }
            .store(in: &cancellables)
    }

    private func setupSuggestionDebounce() {
        suggestionQuerySubject
            .debounce(for: .milliseconds(300), scheduler: DispatchQueue.main)
            .removeDuplicates()
            .sink { [weak self] query in
                guard let self, !query.isEmpty else { return }
                fetchSuggestions(for: query)
            }
            .store(in: &cancellables)
    }

    private func fetchSuggestions(for query: String) {
        // Supersede the previous suggestion request so out-of-order responses can't overwrite
        // newer suggestions, and subscriptions don't accumulate per debounced keystroke. Kept
        // separate from `searchCancellable` so suggestions and results don't cancel each other.
        suggestionCancellable?.cancel()
        suggestionCancellable = searchService.getSuggestions(for: query)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] suggestions in
                self?.updateState { state in
                    state.suggestions = suggestions
                }
            }
    }

    // swiftlint:disable:next cyclomatic_complexity
    func dispatch(action: DomainAction) {
        switch action {
        case let .updateQuery(query):
            updateQuery(query)
        case .search:
            performSearch()
        case .loadMore:
            loadMore()
        case .clearResults:
            clearResults()
        case let .setSortOption(option):
            setSortOption(option)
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
        }
    }

    private func findArticle(by id: String) -> Article? {
        currentState.results.first { $0.id == id }
    }

    private static let maxQueryLength = 256

    private func updateQuery(_ query: String) {
        let trimmedQuery = String(query.prefix(Self.maxQueryLength))

        updateState { state in
            state.query = trimmedQuery
        }

        searchCancellable?.cancel()

        guard !trimmedQuery.isEmpty else {
            updateState { state in
                state.suggestions = []
                state.results = []
                state.error = nil
                state.hasSearched = false
                state.isOfflineError = false
                // Cancel above doesn't fire .sink completion, so reset manually to avoid stuck loading state.
                state.isLoading = false
                state.isLoadingMore = false
                state.isSorting = false
            }
            return
        }

        suggestionQuerySubject.send(trimmedQuery)
    }

    private func performSearch() {
        let query = currentState.query
        guard !query.isEmpty else { return }

        searchCancellable?.cancel()

        updateState { state in
            state.isLoading = true
            state.error = nil
            state.currentPage = 1
            state.results = []
            state.hasSearched = true
        }

        searchCancellable = searchService.search(
            query: query,
            language: AppLocalization.shared.language,
            page: 1,
            sortBy: currentState.sortBy.rawValue,
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] completion in
            if case let .failure(error) = completion {
                self?.analyticsService?.recordError(error)
                self?.updateState { state in
                    state.isLoading = false
                    state.error = error.localizedDescription
                    state.isOfflineError = error.isOfflineError
                }
            }
        } receiveValue: { [weak self] articles in
            self?.analyticsService?.logEvent(.searchPerformed(queryLength: query.count, resultCount: articles.count))
            self?.updateState { state in
                state.results = articles
                state.isLoading = false
                state.hasMorePages = articles.count >= 20
                state.isOfflineError = false
            }
        }
    }

    private func loadMore() {
        guard !currentState.isLoadingMore, currentState.hasMorePages else { return }

        updateState { state in
            state.isLoadingMore = true
        }

        let nextPage = currentState.currentPage + 1

        // Use `searchCancellable` (not `cancellables`) so a query change mid-pagination cancels
        // this in-flight page — otherwise a stale page appends onto the new query's results and
        // corrupts currentPage/hasMorePages. loadMore and performSearch never coexist: changing
        // the query invalidates pagination.
        searchCancellable = searchService.search(
            query: currentState.query,
            language: AppLocalization.shared.language,
            page: nextPage,
            sortBy: currentState.sortBy.rawValue,
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] completion in
            if case .failure = completion {
                self?.updateState { state in
                    state.isLoadingMore = false
                }
            }
        } receiveValue: { [weak self] articles in
            self?.updateState { state in
                let existingIDs = Set(state.results.map(\.id))
                let newArticles = articles.filter { !existingIDs.contains($0.id) }
                state.results.append(contentsOf: newArticles)
                state.isLoadingMore = false
                state.currentPage = nextPage
                state.hasMorePages = articles.count >= 20
            }
        }
    }

    private func clearResults() {
        searchCancellable?.cancel()
        updateState { state in
            state.query = ""
            state.results = []
            state.suggestions = []
            state.error = nil
            state.hasSearched = false
            state.isLoading = false
            state.isLoadingMore = false
            state.isSorting = false
        }
    }

    private func setSortOption(_ option: SearchSortOption) {
        updateState { state in
            state.sortBy = option
        }

        if !currentState.query.isEmpty, currentState.hasSearched {
            performSortedSearch()
        }
    }

    private func performSortedSearch() {
        let query = currentState.query

        searchCancellable?.cancel()

        updateState { state in
            state.isSorting = true
            state.error = nil
            state.currentPage = 1
        }

        searchCancellable = searchService.search(
            query: query,
            language: AppLocalization.shared.language,
            page: 1,
            sortBy: currentState.sortBy.rawValue,
        )
        .receive(on: DispatchQueue.main)
        .sink { [weak self] completion in
            if case let .failure(error) = completion {
                self?.updateState { state in
                    state.isSorting = false
                    state.error = error.localizedDescription
                    state.isOfflineError = error.isOfflineError
                }
            }
        } receiveValue: { [weak self] articles in
            self?.updateState { state in
                state.results = articles
                state.isSorting = false
                state.hasMorePages = articles.count >= 20
                state.isOfflineError = false
            }
        }
    }

    private func selectArticle(_ article: Article) {
        analyticsService?.logEvent(.articleOpened(source: .search))
        updateState { state in
            state.selectedArticle = article
            state.readArticleIDs.insert(article.id)
        }
    }

    private func clearSelectedArticle() {
        updateState { state in
            state.selectedArticle = nil
        }
    }

    // MARK: - Article Actions

    private func shareArticle(_ article: Article) {
        analyticsService?.logEvent(.articleShared)
        updateState { state in
            state.articleToShare = article
        }
    }

    private func clearArticleToShare() {
        updateState { state in
            state.articleToShare = nil
        }
    }

    private func toggleBookmark(_ article: Article) {
        let service = UncheckedSendableBox(value: storageService)
        let task = Task { [weak self] in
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
        trackBackgroundTask(task)
    }

    // MARK: - Reading History

    private func loadReadArticleIDs() {
        let service = UncheckedSendableBox(value: storageService)
        let task = Task { [weak self] in
            guard let self else { return }
            let readIDs = try? await service.value.fetchReadArticleIDs()
            await MainActor.run {
                self.updateState { state in
                    state.readArticleIDs = readIDs ?? []
                }
            }
        }
        trackBackgroundTask(task)
    }

    // MARK: - Background Task Management

    /// Safely tracks and auto-removes background tasks with proper cleanup on deinit.
    /// Uses a single MainActor Task to ensure atomic insertion and removal (no race condition).
    private func trackBackgroundTask(_ taskToTrack: Task<Void, Never>) {
        backgroundTasks.insert(taskToTrack)

        Task { @MainActor [weak self] in
            _ = await taskToTrack.result
            self?.backgroundTasks.remove(taskToTrack)
        }
    }

    deinit {
        for task in backgroundTasks {
            task.cancel()
        }
    }

    private func updateState(_ transform: (inout DomainState) -> Void) {
        var state = stateSubject.value
        transform(&state)
        stateSubject.send(state)
    }
}
