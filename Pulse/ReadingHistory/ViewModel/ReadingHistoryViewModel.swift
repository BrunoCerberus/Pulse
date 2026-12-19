import Combine
import EntropyCore
import Foundation

/// ViewModel for the Reading History screen.
///
/// Implements `CombineViewModel` to transform domain state into view state.
@MainActor
final class ReadingHistoryViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = ReadingHistoryViewState
    typealias ViewEvent = ReadingHistoryViewEvent

    @Published private(set) var viewState: ReadingHistoryViewState = .initial

    private let interactor: ReadingHistoryDomainInteractor
    private let eventMap = ReadingHistoryEventActionMap()
    private let reducer = ReadingHistoryViewStateReducer()

    init(serviceLocator: ServiceLocator) {
        interactor = ReadingHistoryDomainInteractor(serviceLocator: serviceLocator)
        setupBindings()
    }

    func handle(event: ReadingHistoryViewEvent) {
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
