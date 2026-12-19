import Combine
import EntropyCore
import Foundation

/// ViewModel for the global mini player and queue sheet.
///
/// Implements `CombineViewModel` to transform playback domain state into view
/// state. Lives on the `Coordinator` for the app's lifetime so the mini player
/// can render above every screen.
@MainActor
final class PlaybackViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = PlaybackViewState
    typealias ViewEvent = PlaybackViewEvent

    @Published private(set) var viewState: PlaybackViewState = .initial

    private let interactor: PlaybackDomainInteractor
    private let eventMap = PlaybackEventActionMap()
    private let reducer = PlaybackViewStateReducer()

    init(serviceLocator: ServiceLocator) {
        interactor = PlaybackDomainInteractor(serviceLocator: serviceLocator)
        setupBindings()
    }

    func handle(event: PlaybackViewEvent) {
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
