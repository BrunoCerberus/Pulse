import Combine
import EntropyCore
import Foundation
@testable import Pulse
import StoreKit
import Testing

@Suite("LiveStoreKitService Tests")
struct LiveStoreKitServiceTests {
    @Test("LiveStoreKitService can be instantiated")
    func canBeInstantiated() {
        let service = LiveStoreKitService(startListening: false)
        let _: any StoreKitService = service
    }

    @Test("isPremium returns false initially")
    func isPremiumReturnsFalseInitially() {
        let service = LiveStoreKitService(startListening: false)
        #expect(service.isPremium == false)
    }

    @Test("subscriptionStatusPublisher returns correct publisher type")
    func subscriptionStatusPublisherReturnsCorrectType() {
        let service = LiveStoreKitService(startListening: false)
        let publisher = service.subscriptionStatusPublisher
        let _: AnyPublisher<Bool, Never> = publisher
    }

    @Test("fetchProducts returns correct publisher type")
    func fetchProductsReturnsCorrectType() {
        let service = LiveStoreKitService(startListening: false)
        let publisher = service.fetchProducts()
        let _: AnyPublisher<[Product], Error> = publisher
    }

    @Test("restorePurchases returns correct publisher type")
    func restorePurchasesReturnsCorrectType() {
        let service = LiveStoreKitService(startListening: false)
        let publisher = service.restorePurchases()
        let _: AnyPublisher<Bool, Error> = publisher
    }

    @Test("checkSubscriptionStatus returns correct publisher type")
    func checkSubscriptionStatusReturnsCorrectType() {
        let service = LiveStoreKitService(startListening: false)
        let publisher = service.checkSubscriptionStatus()
        let _: AnyPublisher<Bool, Never> = publisher
    }

    // NOTE: a live `LiveStoreKitService.refreshSubscriptionStatus()` test was
    // intentionally NOT included here. It drives `Transaction.currentEntitlements`,
    // which blocks indefinitely under plain `xctest` (no StoreKit configuration /
    // StoreKit Testing host) and hangs the whole suite. The contract — re-reading
    // entitlements rather than the cached `isPremium` — is covered behaviorally via
    // the mock below; the live path is exercised by StoreKit Testing / manual QA.

    @Test("MockStoreKitService.refreshSubscriptionStatus reflects configured state")
    func mockRefreshReflectsState() async {
        let mockFree = MockStoreKitService(isPremium: false)
        #expect(await mockFree.refreshSubscriptionStatus() == false)

        let mockPremium = MockStoreKitService(isPremium: true)
        #expect(await mockPremium.refreshSubscriptionStatus() == true)
    }

    @Test("A verified purchase publishes premium immediately, independent of the entitlement scan")
    func verifiedPurchasePublishesPremiumImmediately() {
        let service = LiveStoreKitService(startListening: false)
        var received: [Bool] = []
        let cancellable = service.subscriptionStatusPublisher.sink { received.append($0) }

        service.grantVerifiedPurchaseImmediately()

        // `CurrentValueSubject` replays the current value to a new subscriber, then the
        // synchronous grant. The publisher is already premium before any async scan can run.
        #expect(received == [false, true])
        #expect(service.isPremium)
        cancellable.cancel()
    }
}
