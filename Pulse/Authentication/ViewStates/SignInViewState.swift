import Foundation

/// View state for the Sign In screen.
struct SignInViewState: Equatable {
    var isLoading: Bool
    var errorMessage: String?

    static var initial: SignInViewState {
        SignInViewState(isLoading: false, errorMessage: nil)
    }
}
