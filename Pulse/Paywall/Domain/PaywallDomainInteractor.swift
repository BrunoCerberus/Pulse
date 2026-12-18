//
//  PaywallDomainInteractor.swift
//  Pulse
//
//  Created by bruno on paywall functionality.
//

import Combine
import EntropyCore
import Foundation
import StoreKit

/// Domain interactor for the Paywall feature business logic.
///
/// This interactor handles all business logic for the Paywall feature using Clean Architecture principles.
/// It processes domain actions and manages domain state while communicating with StoreKit services.
@MainActor
final class PaywallDomainInteractor: CombineInteractor {
    // MARK: - CombineInteractor Requirements

    typealias DomainState = PaywallDomainState
    typealias DomainAction = PaywallDomainAction

    var statePublisher: AnyPublisher<DomainState, Never> {
        currentStateSubject.eraseToAnyPublisher()
    }

    // MARK: - Properties

    private let currentStateSubject: CurrentValueSubject<DomainState, Never>
    private let storeKitService: StoreKitService
    private let analyticsService: AnalyticsService?
    private var cancellables: Set<AnyCancellable> = []

    var currentState: DomainState {
        currentStateSubject.value
    }

    // MARK: - Initialization

    init(
        serviceLocator: ServiceLocator,
        initialState: DomainState = .initial,
    ) {
        currentStateSubject = CurrentValueSubject(initialState)

        do {
            storeKitService = try serviceLocator.retrieve(StoreKitService.self)
        } catch {
            // StoreKitService is always registered in registerLiveServices(); reaching here means
            // a DI misconfiguration. Use a non-listening instance so we do NOT spin up a second
            // Transaction.updates listener (which would double-observe/finish transactions and let
            // isPremium diverge from the registered service).
            Logger.shared.service("Failed to retrieve StoreKitService: \(error)", level: .error)
            storeKitService = LiveStoreKitService(startListening: false)
        }

        analyticsService = try? serviceLocator.retrieve(AnalyticsService.self)

        observeSubscriptionStatus()
    }

    // MARK: - CombineInteractor Implementation

    func dispatch(action: DomainAction) {
        switch action {
        case .loadProducts:
            handleLoadProducts()

        case let .selectProduct(product):
            handleSelectProduct(product)

        case let .purchase(product):
            handlePurchase(product)

        case let .purchaseSucceeded(productID):
            handlePurchaseSucceeded(productID: productID)

        case .restorePurchases:
            handleRestorePurchases()

        case .dismiss:
            handleDismiss()

        case .checkSubscriptionStatus:
            handleCheckSubscriptionStatus()
        }
    }

    // MARK: - Private Action Handlers

    private func handleLoadProducts() {
        analyticsService?.logEvent(.paywallShown(feature: "subscription"))
        // Presentation resets the transient purchase/dismissal flags. The paywall's view model is
        // retained across presentations (Settings, Article Detail, Premium Gate), so a purchase on
        // an earlier open must not leave `shouldDismiss` set and auto-close the next one once
        // products load.
        updateState(currentState.copy(
            isLoadingProducts: true,
            error: nil,
            purchaseSuccessful: false,
            restoreSuccessful: false,
            shouldDismiss: false,
        ))

        storeKitService.fetchProducts()
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    guard let self else { return }
                    if case let .failure(error) = completion {
                        updateState(currentState.copy(
                            isLoadingProducts: false,
                            error: error.localizedDescription,
                        ))
                    }
                },
                receiveValue: { [weak self] products in
                    guard let self else { return }
                    updateState(currentState.copy(
                        products: products,
                        isLoadingProducts: false,
                    ))
                },
            )
            .store(in: &cancellables)
    }

    private func handleSelectProduct(_ product: Product) {
        updateState(currentState.copy(selectedProduct: product))
    }

    private func handlePurchase(_ product: Product) {
        analyticsService?.logEvent(.purchaseStarted(productId: product.id))
        updateState(currentState.copy(isPurchasing: true, error: nil))

        storeKitService.purchase(product)
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    guard let self else { return }
                    if case let .failure(error) = completion {
                        analyticsService?.logEvent(
                            .purchaseFailed(productId: product.id, error: error.localizedDescription),
                        )
                        updateState(currentState.copy(
                            isPurchasing: false,
                            error: error.localizedDescription,
                        ))
                    }
                },
                receiveValue: { [weak self] success in
                    guard let self else { return }
                    if success {
                        analyticsService?.logEvent(.purchaseCompleted(productId: product.id))
                    }
                    updateState(currentState.copy(
                        isPremium: success,
                        isPurchasing: false,
                        purchaseSuccessful: success,
                        shouldDismiss: success,
                    ))
                },
            )
            .store(in: &cancellables)
    }

    /// Handles a purchase completed by the native store UI, which bypasses `purchase(_:)`:
    /// grants access immediately by logging the purchase and unlocking the domain state.
    private func handlePurchaseSucceeded(productID: String) {
        analyticsService?.logEvent(.purchaseCompleted(productId: productID))
        updateState(currentState.copy(
            isPremium: true,
            purchaseSuccessful: true,
            shouldDismiss: true,
        ))
    }

    /// Hands the transaction of a purchase completed by the native store UI to the service, which
    /// records, refreshes, and finishes it. `Transaction` has no public initializer and cannot be
    /// constructed in unit tests, so this glue line is exercised only on device; the observable
    /// state change it accompanies is covered by `handlePurchaseSucceeded(productID:)`.
    func handleCompletedPurchase(_ transaction: Transaction) {
        storeKitService.handleCompletedPurchase(transaction)
    }

    private func handleRestorePurchases() {
        updateState(currentState.copy(isRestoring: true, error: nil))

        storeKitService.restorePurchases()
            .receive(on: DispatchQueue.main)
            .sink(
                receiveCompletion: { [weak self] completion in
                    guard let self else { return }
                    if case let .failure(error) = completion {
                        updateState(currentState.copy(
                            isRestoring: false,
                            error: error.localizedDescription,
                        ))
                    }
                },
                receiveValue: { [weak self] hasPurchases in
                    guard let self else { return }
                    updateState(currentState.copy(
                        isPremium: hasPurchases,
                        isRestoring: false,
                        restoreSuccessful: true,
                        shouldDismiss: currentState.shouldDismiss || hasPurchases,
                    ))
                },
            )
            .store(in: &cancellables)
    }

    private func handleDismiss() {
        updateState(currentState.copy(shouldDismiss: true))
    }

    private func handleCheckSubscriptionStatus() {
        storeKitService.checkSubscriptionStatus()
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isPremium in
                guard let self else { return }
                updateState(currentState.copy(
                    isPremium: isPremium,
                    shouldDismiss: currentState.shouldDismiss || isPremium,
                ))
            }
            .store(in: &cancellables)
    }

    // MARK: - Private Helper Methods

    private func observeSubscriptionStatus() {
        storeKitService.subscriptionStatusPublisher
            .receive(on: DispatchQueue.main)
            .sink { [weak self] isPremium in
                guard let self else { return }
                updateState(currentState.copy(isPremium: isPremium))
            }
            .store(in: &cancellables)
    }

    private func updateState(_ newState: DomainState) {
        currentStateSubject.send(newState)
    }
}
