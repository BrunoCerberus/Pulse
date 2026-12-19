import Combine
import EntropyCore
import Foundation

/// ViewModel for the Bookmarks screen.
///
/// Implements `CombineViewModel` to transform domain state into view state.
/// Manages the list of user's bookmarked articles with pull-to-refresh support.
///
/// ## Features
/// - Load bookmarked articles from local storage
/// - Pull-to-refresh functionality
/// - Remove bookmarks via swipe action
@MainActor
final class BookmarksViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = BookmarksViewState
    typealias ViewEvent = BookmarksViewEvent

    @Published private(set) var viewState: BookmarksViewState = .initial

    private let interactor: BookmarksDomainInteractor
    private let eventMap = BookmarksEventActionMap()
    private let reducer = BookmarksViewStateReducer()

    init(serviceLocator: ServiceLocator) {
        interactor = BookmarksDomainInteractor(serviceLocator: serviceLocator)
        setupBindings()
    }

    func handle(event: BookmarksViewEvent) {
        guard let action = eventMap.map(event: event) else { return }
        interactor.dispatch(action: action)
    }

    private func setupBindings() {
        interactor.statePublisher
            .map { [reducer] state in reducer.reduce(domainState: state) }
            .removeDuplicates()
            .receive(on: DispatchQueue.main)
            .assign(to: &$viewState)
    }
}
