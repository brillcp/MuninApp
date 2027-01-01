import Foundation

/// A passkey received from another app, with its P-256 private key.
nonisolated struct ImportedPasskey: Sendable, Hashable {
    /// The site's identifier, such as `github.com`.
    let relyingParty: String
    /// The user name the site gave the passkey.
    let userName: String
    /// The site's identifier for the account.
    let userHandle: Data
    /// The credential's identifier, which the site sends back at sign-in.
    let credentialID: Data
    /// The private key in its raw form, as ``PasskeyAuthenticator`` stores keys.
    let privateKey: Data
}
