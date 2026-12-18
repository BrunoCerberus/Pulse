//
//  PaywallDomainAction.swift
//  Pulse
//
//  Created by bruno on paywall functionality.
//

import Foundation
import StoreKit

/// Domain actions for the Paywall feature business logic.
///
/// These actions represent the business operations that can be performed
/// within the Paywall domain, independent of UI concerns.
enum PaywallDomainAction: Equatable {
    case loadProducts
    case selectProduct(Product)
    case purchase(Product)
    /// A purchase completed by the native store UI (`SubscriptionStoreView`), bypassing
    /// `purchase(_:)`. Carries only the product identifier so the action stays constructible in
    /// tests; the transaction itself is delivered to the service separately.
    case purchaseSucceeded(productID: String)
    case restorePurchases
    case dismiss
    case checkSubscriptionStatus

    static func == (lhs: PaywallDomainAction, rhs: PaywallDomainAction) -> Bool {
        switch (lhs, rhs) {
        case (.loadProducts, .loadProducts),
             (.restorePurchases, .restorePurchases),
             (.dismiss, .dismiss),
             (.checkSubscriptionStatus, .checkSubscriptionStatus):
            true
        case let (.selectProduct(lhsProduct), .selectProduct(rhsProduct)),
             let (.purchase(lhsProduct), .purchase(rhsProduct)):
            lhsProduct.id == rhsProduct.id
        case let (.purchaseSucceeded(lhsProductID), .purchaseSucceeded(rhsProductID)):
            lhsProductID == rhsProductID
        default:
            false
        }
    }
}
