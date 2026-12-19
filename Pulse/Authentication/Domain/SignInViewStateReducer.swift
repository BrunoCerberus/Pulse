import EntropyCore
import Foundation

/// Transforms `AuthDomainState` into `SignInViewState`.
struct SignInViewStateReducer: ViewStateReducing {
    func reduce(domainState: AuthDomainState) -> SignInViewState {
        SignInViewState(
            isLoading: domainState.isLoading,
            errorMessage: domainState.error,
        )
    }
}
