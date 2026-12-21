import Combine
import EntropyCore
import Foundation

/// Domain interactor for the Reading History feature.
///
/// Manages business logic for browsing and clearing the user's reading history.
///
/// ## Dependencies
/// - `StorageService`: Fetches and clears reading history
@MainActor
final class ReadingHistoryDomainInteractor: CombineInteractor {
    typealias DomainState = ReadingHistoryDomainState
    typealias DomainAction = ReadingHistoryDomainAction

    private let storageService: StorageService
    private let analyticsService: AnalyticsService?
    private let stateSubject = CurrentValueSubject<DomainState, Never>(.initial)
    private let backgroundTaskTracker = BackgroundTaskTracker()
    private var cancellables = Set<AnyCancellable>()

    var statePublisher: AnyPublisher<DomainState, Never> {
        stateSubject.eraseToAnyPublisher()
    }

    var currentState: DomainState {
        stateSubject.value
    }

    init(serviceLocator: ServiceLocator) {
        storageService = serviceLocator.require(StorageService.self)

        analyticsService = try? serviceLocator.retrieve(AnalyticsService.self)

        NotificationCenter.default.publisher(for: .cloudSyncDidComplete)
            .receive(on: DispatchQueue.main)
            .sink { [weak self] _ in
                self?.loadHistory()
            }
            .store(in: &cancellables)
    }

    func dispatch(action: DomainAction) {
        switch action {
        case .loadHistory:
            loadHistory()
        case .clearHistory:
            clearHistory()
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
        currentState.articles.first { $0.id == id }
    }

    private func loadHistory() {
        updateState { state in
            state.isLoading = true
            state.error = nil
        }

        let service = UncheckedSendableBox(value: storageService)
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                let articles = try await service.value.fetchReadArticles()
                await MainActor.run {
                    self.updateState { state in
                        state.articles = articles
                        state.isLoading = false
                    }
                }
            } catch {
                await MainActor.run {
                    self.updateState { state in
                        state.isLoading = false
                        state.error = error.localizedDescription
                    }
                }
            }
        }
        backgroundTaskTracker.track(task)
    }

    private func clearHistory() {
        let service = UncheckedSendableBox(value: storageService)
        let task = Task { [weak self] in
            guard let self else { return }
            do {
                try await service.value.clearReadingHistory()
                await MainActor.run {
                    self.updateState { state in
                        state.articles = []
                    }
                }
                // Notify Home/Search to clear read indicators
                await MainActor.run {
                    NotificationCenter.default.post(name: .readingHistoryDidClear, object: nil)
                }
            } catch {
                Logger.shared.service("Failed to clear reading history: \(error)", level: .warning)
            }
        }
        backgroundTaskTracker.track(task)
    }

    private func selectArticle(_ article: Article) {
        updateState { state in
            state.selectedArticle = article
        }
    }

    private func clearSelectedArticle() {
        updateState { state in
            state.selectedArticle = nil
        }
    }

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
        let analytics = UncheckedSendableBox(value: analyticsService)
        let task = Task { [weak self] in
            guard self != nil else { return }
            await BookmarkToggler.toggle(
                article: article,
                storageService: service,
                analyticsService: analytics,
            )
        }
        backgroundTaskTracker.track(task)
    }

    private func updateState(_ transform: (inout DomainState) -> Void) {
        var state = stateSubject.value
        transform(&state)
        stateSubject.send(state)
    }
}

extension Notification.Name {
    static let readingHistoryDidClear = Notification.Name("readingHistoryDidClear")
}
