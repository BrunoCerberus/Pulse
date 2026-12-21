import EntropyCore
import Foundation
import UIKit

/// Maps `SignInViewEvent`s to `AuthDomainAction`s.
struct SignInEventActionMap: DomainEventActionMap {
    func map(event: SignInViewEvent) -> AuthDomainAction? {
        switch event {
        case let .onGoogleSignInTapped(viewController):
            .signInWithGoogle(presenting: viewController)
        case .onAppleSignInTapped:
            .signInWithApple
        case .onReviewerSignInTriggered:
            .signInAnonymously
        case .onDismissError:
            .clearError
        }
    }
}
