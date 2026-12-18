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
    /// A purchase completed by the native store UI (`SubscriptionStoreView`). Carries only the
    /// product identifier so the event stays constructible in tests; the transaction itself is
    /// delivered to the service separately.
    case purchaseSucceeded(productID: String)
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
        case let (.purchaseSucceeded(lhsProductID), .purchaseSucceeded(rhsProductID)):
            lhsProductID == rhsProductID
        default:
            false
        }
    }
}
