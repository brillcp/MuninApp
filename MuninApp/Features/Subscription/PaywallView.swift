import StoreKit
import SwiftUI

/// A view that offers the yearly and monthly subscriptions using the system subscription store.
///
/// ``ProAccessGate`` shows the paywall when the user tries to make a change
/// without an active subscription, and the read-only banner and Settings open
/// it too. Dismissing it leaves the vault read-only. Purchases are tagged with the
/// user's identifier as their app account token and sent to the server for
/// verification. The view dismisses itself once the server confirms the subscription.
struct PaywallView: View {
    /// The subscription state that tags and verifies purchases.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The action that closes the paywall once the subscription is confirmed.
    @Environment(\.dismiss) private var dismiss

    var body: some View {
        SubscriptionStoreView(productIDs: SubscriptionManager.productIDs) {
            PaywallHeader()
        }
        .subscriptionStoreControlStyle(PlanPickerStyle())
        .storeButton(.visible, for: .restorePurchases)
        .storeButton(.visible, for: .cancellation)
        .subscriptionStorePolicyDestination(url: AppLinks.privacyPolicy, for: .privacyPolicy)
        .subscriptionStorePolicyDestination(url: AppLinks.termsOfUse, for: .termsOfService)
        .inAppPurchaseOptions(purchaseOptions)
        .onInAppPurchaseCompletion(perform: purchaseCompleted)
        .tint(.accent)
        .scrollEdgeEffectStyle(.soft, for: .top)
        .frameOnMac(minWidth: 460, minHeight: 560)
    }
}

private extension PaywallView {
    /// Returns purchase options that tag the purchase with the user's identifier, so the server can match it to the account.
    func purchaseOptions(_ product: Product) async -> Set<Product.PurchaseOption> {
        guard let token = subscriptions.appAccountToken() else { return [] }
        return [.appAccountToken(token)]
    }

    /// Sends a completed purchase to the server and dismisses the paywall once it's confirmed.
    ///
    /// If confirmation fails, the header shows the error.
    func purchaseCompleted(_ product: Product, _ result: Result<Product.PurchaseResult, any Error>) async {
        await subscriptions.handlePurchase(result)
        if subscriptions.status?.active == true { dismiss() }
    }
}
