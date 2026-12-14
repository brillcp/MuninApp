/// The user's subscription, as far as making changes goes, such as
/// ``SubscriptionManager``.
protocol SubscriptionState: AnyObject {
    /// The subscription status, or `nil` until it's loaded.
    var status: SubscriptionStatus? { get }
    /// A Boolean value that indicates whether changes are blocked because a
    /// required subscription is inactive.
    var isReadOnly: Bool { get }
}

/// An object that restores App Store purchases, such as ``SubscriptionManager``.
protocol PurchaseRestoring: AnyObject {
    /// Syncs with the App Store and links any current purchases to the account.
    func restore() async
}

extension SubscriptionManager: SubscriptionState, PurchaseRestoring {}
