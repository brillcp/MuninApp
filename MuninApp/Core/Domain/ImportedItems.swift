import Foundation

/// The items read from an import, before they're compared with what's stored.
///
/// A CSV file holds passwords and 2FA secrets; another app can also send
/// cards and passkeys through credential exchange.
nonisolated struct ImportedItems: Sendable {
    /// The logins.
    var passwords: [PasswordFields] = []
    /// The 2FA accounts.
    var twoFactorAccounts: [OTPAccount] = []
    /// The payment cards.
    var cards: [CardFields] = []
    /// The passkeys.
    var passkeys: [ImportedPasskey] = []
    /// The number of items and credentials that Munin can't store.
    var skipped = 0
}
