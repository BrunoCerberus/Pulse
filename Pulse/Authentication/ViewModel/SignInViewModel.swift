import Combine
import EntropyCore
import Foundation

/// ViewModel for the Sign In screen.
///
/// Implements `CombineViewModel` to handle authentication via Google and Apple Sign-In.
/// Provides loading state and error handling for auth operations.
///
/// ## Features
/// - Google Sign-In via Firebase Auth
/// - Apple Sign-In via Firebase Auth
/// - Error display with dismiss action
@MainActor
final class SignInViewModel: CombineViewModel, ObservableObject {
    typealias ViewState = SignInViewState
    typealias ViewEvent = SignInViewEvent

    @Published private(set) var viewState: SignInViewState = .initial

    private let interactor: AuthDomainInteractor
    private let eventMap = SignInEventActionMap()
    private let reducer = SignInViewStateReducer()

    init(serviceLocator: ServiceLocator) {
        interactor = AuthDomainInteractor(serviceLocator: serviceLocator)
        setupBindings()
    }

    func handle(event: SignInViewEvent) {
        guard let action = eventMap.map(event: event) else { return }
        interactor.dispatch(action: action)
    }

    private func setupBindings() {
        interactor.statePublisher
            .map { [reducer] state in reducer.reduce(domainState: state) }
            .receive(on: DispatchQueue.main)
            .assign(to: &$viewState)
    }
}
