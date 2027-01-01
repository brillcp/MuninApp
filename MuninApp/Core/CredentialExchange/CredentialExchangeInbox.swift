import AuthenticationServices
import Observation

/// Holds the token of a credential exchange until the vault unlocks, when the
/// main view receives its items.
///
/// Another app, such as Apple Passwords, sends it when the user exports items
/// to Munin. On macOS it reaches the app delegate, possibly before any view
/// exists, so the token is kept here rather than in a view.
@Observable
final class CredentialExchangeInbox {
    /// The inbox the app delegate and the views share.
    static let shared = CredentialExchangeInbox()

    /// The token of the pending exchange, cleared once handled.
    var token: UUID?
}

// MARK: - Public functions
extension CredentialExchangeInbox {
    /// Keeps the token of a credential exchange activity.
    func receive(_ activity: NSUserActivity) {
        guard activity.activityType == ASCredentialExchangeActivity else { return }
        switch activity.userInfo?[ASCredentialImportToken] {
        case let token as UUID:
            self.token = token
        case let token as String:
            self.token = UUID(uuidString: token)
        default:
            break
        }
    }
}
