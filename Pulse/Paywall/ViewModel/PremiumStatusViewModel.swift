import Combine
import EntropyCore
import Foundation

/**
 * Owns the premium-status lifecycle for premium-gated screens.
 *
 * Seeds `isPremium` from the cached `StoreKitService` value for an instant
 * first render, follows `subscriptionStatusPublisher` for live changes, and
 * re-verifies against StoreKit 2 in a `.task`. Extracted from the identical
 * seed/refresh/publisher block duplicated across `FeedView`,
 * `ArticleDetailView`, and `SettingsView` (AGENTS.md rule 7).
 */
@MainActor
final class PremiumStatusViewModel: ObservableObject {
    /// Current premium entitlement, seeded from cache then re-verified.
    @Published private(set) var isPremium = false

    private let storeKitService: StoreKitService?
    private var cancellables = Set<AnyCancellable>()

    init(serviceLocator: ServiceLocator) {
        storeKitService = try? serviceLocator.retrieve(StoreKitService.self)
        isPremium = storeKitService?.isPremium ?? false

        storeKitService?.subscriptionStatusPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] status in self?.isPremium = status }
            .store(in: &cancellables)
    }

    /// Forces a re-read of StoreKit 2 entitlements instead of trusting the
    /// in-memory cached value. Premium gates rely on this - without it, a
    /// jailbroken device can flip the cached Bool to unlock features.
    func refresh() async {
        guard let storeKitService else {
            isPremium = false
            return
        }
        let boxed = UncheckedSendableBox(value: storeKitService)
        isPremium = await boxed.value.refreshSubscriptionStatus()
    }
}
