import UIKit

/// Events that can be triggered from the Sign In view.
enum SignInViewEvent {
    case onGoogleSignInTapped(UIViewController)
    case onAppleSignInTapped
    /// Hidden reviewer entry point. Fired by the 5-tap gesture on the logo
    /// and dispatched as an anonymous Firebase sign-in. See `SignInView` and
    /// the App Review Information section in App Store Connect.
    case onReviewerSignInTriggered
    case onDismissError
}
