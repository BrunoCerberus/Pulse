import Combine
import EntropyCore
import Foundation
@testable import Pulse
import Testing

@Suite("PaywallDomainInteractor Tests")
@MainActor
struct PaywallDomainInteractorTests {
    let mockStoreKitService: MockStoreKitService
    let mockAnalyticsService: MockAnalyticsService
    let serviceLocator: ServiceLocator
    let sut: PaywallDomainInteractor

    init() {
        mockStoreKitService = MockStoreKitService()
        mockAnalyticsService = MockAnalyticsService()
        serviceLocator = ServiceLocator()

        serviceLocator.register(StoreKitService.self, instance: mockStoreKitService)
        serviceLocator.register(AnalyticsService.self, instance: mockAnalyticsService)

        sut = PaywallDomainInteractor(serviceLocator: serviceLocator)
    }

    @Test("Initial state is correct")
    func initialState() {
        let state = sut.currentState
        #expect(state.products.isEmpty)
        #expect(state.selectedProduct == nil)
        #expect(!state.isPremium)
        #expect(!state.isLoadingProducts)
        #expect(!state.isPurchasing)
        #expect(!state.isRestoring)
        #expect(state.error == nil)
        #expect(!state.purchaseSuccessful)
        #expect(!state.restoreSuccessful)
        #expect(!state.shouldDismiss)
    }

    @Test("Load products action sets loading state")
    func loadProductsSetsLoadingState() async throws {
        var cancellables = Set<AnyCancellable>()
        var loadingStates: [Bool] = []

        sut.statePublisher
            .map(\.isLoadingProducts)
            .sink { isLoading in
                loadingStates.append(isLoading)
            }
            .store(in: &cancellables)

        sut.dispatch(action: .loadProducts)

        try await Task.sleep(nanoseconds: 200_000_000)

        // Should have at least loading = true then loading = false
        #expect(loadingStates.contains(true))
    }

    @Test("Restore purchases action sets restoring state")
    func restorePurchasesSetsRestoringState() async throws {
        var cancellables = Set<AnyCancellable>()
        var restoringStates: [Bool] = []

        sut.statePublisher
            .map(\.isRestoring)
            .sink { isRestoring in
                restoringStates.append(isRestoring)
            }
            .store(in: &cancellables)

        sut.dispatch(action: .restorePurchases)

        try await Task.sleep(nanoseconds: 200_000_000)

        // Should have at least one restoring = true state
        #expect(restoringStates.contains(true))
    }

    @Test("Dismiss action sets shouldDismiss")
    func dismissAction() async throws {
        sut.dispatch(action: .dismiss)

        try await Task.sleep(nanoseconds: 100_000_000)

        #expect(sut.currentState.shouldDismiss)
    }

    @Test("Subscription status is observed from service")
    func subscriptionStatusObserved() async throws {
        mockStoreKitService.setSubscriptionStatus(true)

        try await Task.sleep(nanoseconds: 200_000_000)

        #expect(sut.currentState.isPremium)
    }

    @Test("Restore with premium status sets isPremium")
    func restoreWithPremiumStatus() async throws {
        mockStoreKitService.setSubscriptionStatus(true)

        sut.dispatch(action: .restorePurchases)

        try await Task.sleep(nanoseconds: 200_000_000)

        #expect(sut.currentState.isPremium)
        #expect(sut.currentState.restoreSuccessful)
    }

    @Test("Check subscription status action updates premium status")
    func checkSubscriptionStatusAction() async throws {
        mockStoreKitService.setSubscriptionStatus(true)

        sut.dispatch(action: .checkSubscriptionStatus)

        try await Task.sleep(nanoseconds: 200_000_000)

        #expect(sut.currentState.isPremium)
    }

    @Test("purchaseSucceeded unlocks premium and dismisses")
    func purchaseSucceededUnlocks() {
        // Mirrors production: handleCompletedPurchase publishes true through the pending-purchase
        // vouch, so the subscription observer does not overwrite the unlocked state.
        mockStoreKitService.setSubscriptionStatus(true)

        sut.dispatch(action: .purchaseSucceeded(productID: "com.pulse.premium"))

        #expect(sut.currentState.isPremium)
        #expect(sut.currentState.purchaseSuccessful)
        #expect(sut.currentState.shouldDismiss)
    }

    @Test("purchaseSucceeded logs purchase_completed analytics")
    func purchaseSucceededLogsAnalytics() async throws {
        mockStoreKitService.setSubscriptionStatus(true)

        sut.dispatch(action: .purchaseSucceeded(productID: "com.pulse.premium"))
        try await Task.sleep(nanoseconds: 100_000_000)

        let completed = mockAnalyticsService.loggedEvents.filter { $0.name == "purchase_completed" }
        #expect(completed.count == 1)
        #expect(completed.first?.parameters?["product_id"] as? String == "com.pulse.premium")
    }

    @Test("Domain state copy helper works correctly")
    func domainStateCopy() {
        let initial = PaywallDomainState.initial

        let modified = initial.copy(isPremium: true, isLoadingProducts: true)

        #expect(modified.isPremium)
        #expect(modified.isLoadingProducts)
        #expect(modified.products.isEmpty) // Unchanged
        #expect(!modified.isPurchasing) // Unchanged
    }

    // MARK: - Failure Path Tests

    @Test("Restore purchases failure sets error")
    func restorePurchasesFailureSetsError() async throws {
        mockStoreKitService.configureRestoreFailure(true)

        var cancellables = Set<AnyCancellable>()
        var errors: [String?] = []

        sut.statePublisher
            .map(\.error)
            .sink { error in
                errors.append(error)
            }
            .store(in: &cancellables)

        sut.dispatch(action: .restorePurchases)

        try await Task.sleep(nanoseconds: 300_000_000)

        // Should have received an error
        #expect(errors.contains(where: { $0 != nil }))
        #expect(!sut.currentState.isRestoring)
    }

    @Test("Check subscription status updates premium to false")
    func checkSubscriptionStatusUpdatesFalse() async throws {
        mockStoreKitService.setSubscriptionStatus(false)

        sut.dispatch(action: .checkSubscriptionStatus)

        try await Task.sleep(nanoseconds: 200_000_000)

        #expect(!sut.currentState.isPremium)
    }

    @Test("Multiple actions dispatched sequentially")
    func multipleActionsDispatched() async throws {
        sut.dispatch(action: .loadProducts)
        sut.dispatch(action: .restorePurchases)
        sut.dispatch(action: .dismiss)

        try await Task.sleep(nanoseconds: 300_000_000)

        #expect(sut.currentState.shouldDismiss)
    }

    @Test("Domain state copy preserves all fields when no overrides")
    func domainStateCopyPreservesFields() {
        var state = PaywallDomainState.initial
        state = state.copy(isPremium: true, isPurchasing: true, error: "test error")

        let copied = state.copy()

        #expect(copied.isPremium == state.isPremium)
        #expect(copied.isPurchasing == state.isPurchasing)
        #expect(copied.error == state.error)
    }

    @Test("Domain state copy with shouldDismiss")
    func domainStateCopyWithShouldDismiss() {
        let state = PaywallDomainState.initial
        let modified = state.copy(shouldDismiss: true)

        #expect(modified.shouldDismiss)
        #expect(!modified.isPremium) // Unchanged
    }

    @Test("Domain state copy with purchaseSuccessful")
    func domainStateCopyWithPurchaseSuccessful() {
        let state = PaywallDomainState.initial
        let modified = state.copy(purchaseSuccessful: true)

        #expect(modified.purchaseSuccessful)
    }

    @Test("Domain state copy with restoreSuccessful")
    func domainStateCopyWithRestoreSuccessful() {
        let state = PaywallDomainState.initial
        let modified = state.copy(restoreSuccessful: true)

        #expect(modified.restoreSuccessful)
    }

    @Test("Domain state copy with isRestoring")
    func domainStateCopyWithIsRestoring() {
        let state = PaywallDomainState.initial
        let modified = state.copy(isRestoring: true)

        #expect(modified.isRestoring)
    }
}

// MARK: - Analytics Tests

extension PaywallDomainInteractorTests {
    @Test("Logs paywall_shown on loadProducts")
    func logsPaywallShownOnLoad() async throws {
        sut.dispatch(action: .loadProducts)
        try await Task.sleep(nanoseconds: 300_000_000)

        let paywallEvents = mockAnalyticsService.loggedEvents.filter { $0.name == "paywall_shown" }
        #expect(paywallEvents.count == 1)
        #expect(paywallEvents.first?.parameters?["feature"] as? String == "subscription")
    }
}
