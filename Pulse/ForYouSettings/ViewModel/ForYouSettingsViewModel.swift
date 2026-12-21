import Combine
import EntropyCore
import Foundation

/// ViewModel for the For You settings screen.
///
/// Implements `CombineViewModel` to transform the personalization profile's
/// domain state into view state via `ForYouSettingsEventActionMap` and
/// `ForYouSettingsViewStateReducer`.
@MainActor
final class ForYouSettingsViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = ForYouSettingsViewState
    typealias ViewEvent = ForYouSettingsViewEvent

    @Published private(set) var viewState: ForYouSettingsViewState = .initial

    private let interactor: ForYouSettingsDomainInteractor
    private let eventMap = ForYouSettingsEventActionMap()
    private let reducer = ForYouSettingsViewStateReducer()

    init(serviceLocator: ServiceLocator) {
        interactor = ForYouSettingsDomainInteractor(serviceLocator: serviceLocator)
        setupBindings()
    }

    func handle(event: ForYouSettingsViewEvent) {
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
