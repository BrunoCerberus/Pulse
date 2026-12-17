//
//  PaywallViewEvent.swift
//  Pulse
//
//  Created by bruno on paywall functionality.
//

import Foundation
import StoreKit

/// User/intention events originating from the Paywall view.
enum PaywallViewEvent: Equatable {
    case viewDidAppear
    case productSelected(Product)
    case purchaseRequested(Product)
    /// A purchase completed by the native store UI (`SubscriptionStoreView`). Carries the
    /// verified transaction so the service can record it and finish it.
    case purchaseSucceeded(Transaction)
    case restorePurchasesTapped
    case dismissTapped

    static func == (lhs: PaywallViewEvent, rhs: PaywallViewEvent) -> Bool {
        switch (lhs, rhs) {
        case (.viewDidAppear, .viewDidAppear),
             (.restorePurchasesTapped, .restorePurchasesTapped),
             (.dismissTapped, .dismissTapped):
            true
        case let (.productSelected(lhsProduct), .productSelected(rhsProduct)),
             let (.purchaseRequested(lhsProduct), .purchaseRequested(rhsProduct)):
            lhsProduct.id == rhsProduct.id
        case let (.purchaseSucceeded(lhsTransaction), .purchaseSucceeded(rhsTransaction)):
            lhsTransaction.id == rhsTransaction.id
        default:
            false
        }
    }
}
