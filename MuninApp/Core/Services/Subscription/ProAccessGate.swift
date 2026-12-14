import Observation

/// An object that every action needing an account and a subscription goes
/// through, such as creating, importing, editing, or deleting items.
///
/// With access, ``perform(_:)`` runs the action right away. Otherwise it keeps
/// the action and presents ``ProGateView``: Sign in with Apple before sign-in,
/// which also saves a vault created before sign-in, and then the paywall
/// without an active subscription. Once the user has access, the sheet closes
/// and the action runs. Closing the sheet without access forgets the action.
@Observable
final class ProAccessGate {
    /// The signed-in user, if any.
    private let user: any UserSession
    /// The vault session, which must be unlocked, such as ``VaultSession``.
    private let session: any VaultKeyProvider
    /// The subscription state, which must allow changes.
    private let subscriptions: any SubscriptionState
    /// The action waiting for access.
    private var pendingAction: (() -> Void)?

    /// A Boolean value that indicates whether the gate's sheet is presented.
    var isPresented = false
    /// A Boolean value that indicates whether the gate opened since launch.
    ///
    /// The action it holds presents its own sheet once the gate closes, so
    /// sheets that open by themselves, like the AutoFill guide, wait until the
    /// next launch instead of colliding with it.
    private(set) var hasOpened = false

    /// Creates a gate.
    ///
    /// - Parameters:
    ///   - user: The signed-in user, if any.
    ///   - session: The vault session, which must be unlocked.
    ///   - subscriptions: The subscription state, which must allow changes.
    init(user: any UserSession, session: any VaultKeyProvider, subscriptions: any SubscriptionState) {
        self.user = user
        self.session = session
        self.subscriptions = subscriptions
    }
}

// MARK: - Public functions
extension ProAccessGate {
    /// A Boolean value that indicates whether the user can make changes: they
    /// are signed in, the vault is unlocked, and the subscription is loaded and
    /// allows changes.
    var hasAccess: Bool {
        user.isSignedIn && session.isUnlocked && subscriptions.status != nil && !subscriptions.isReadOnly
    }

    /// Runs the action if the user has access; otherwise presents the gate
    /// and runs the action once they do.
    ///
    /// A later call replaces an action that's still waiting.
    ///
    /// - Parameter action: The action that needs an account and a subscription.
    func perform(_ action: @escaping () -> Void) {
        guard !hasAccess else {
            action()
            return
        }
        pendingAction = action
        hasOpened = true
        isPresented = true
    }

    /// Closes the sheet once the user has access, so the waiting action can run.
    func accessChanged() {
        if hasAccess, isPresented { isPresented = false }
    }

    /// Runs the waiting action after the sheet closes, if the user now has
    /// access, and forgets it either way.
    func sheetDismissed() {
        let action = pendingAction
        pendingAction = nil
        guard hasAccess, let action else { return }
        action()
    }

    /// Closes the sheet and forgets the waiting action, for example when the
    /// vault locks.
    func cancel() {
        pendingAction = nil
        isPresented = false
    }
}
