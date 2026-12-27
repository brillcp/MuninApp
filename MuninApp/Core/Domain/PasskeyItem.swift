import Foundation

/// A passkey held in memory.
///
/// The site, user name, user handle and credential identifier are decrypted
/// for display, AutoFill and sign-in. The private key stays encrypted until a
/// sign-in needs it.
nonisolated struct PasskeyItem: Identifiable, Hashable, Sendable {
    /// The passkey's server identifier.
    let id: UUID
    /// The site's identifier, such as `github.com`.
    let relyingParty: String
    /// The user name the site gave the passkey, usually an email address.
    let userName: String
    /// The site's identifier for the account.
    let userHandle: Data
    /// The credential's identifier, which the site sends back at sign-in.
    let credentialID: Data
    /// The encrypted private key.
    let encryptedPrivateKey: String
    /// The date the passkey was created.
    let created: Date
    /// The date the passkey was last used to sign in.
    var lastUsed: Date
}
