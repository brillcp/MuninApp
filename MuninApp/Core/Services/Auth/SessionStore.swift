import Foundation

/// A store that keeps the signed-in session between launches: the session
/// tokens and the user's ID and email.
///
/// The app and the AutoFill extension read the same store, so a session
/// refreshed in one is used by the other. Its methods can be called from any
/// actor, because the network services read the tokens from their own.
nonisolated protocol SessionStore: Sendable {
    /// Returns the stored access token, if any.
    func loadAccessToken() -> String?
    /// Returns the stored refresh token, if any.
    func loadRefreshToken() -> String?
    /// Stores a new pair of session tokens.
    ///
    /// - Parameters:
    ///   - access: The access token.
    ///   - refresh: The refresh token.
    func saveTokens(access: String, refresh: String)
    /// Deletes the session tokens.
    func deleteTokens()

    /// Returns the stored user's ID, if any.
    func loadUserID() -> String?
    /// Returns the stored user's email, if any.
    func loadEmail() -> String?
    /// Stores the signed-in user; `nil` deletes a value.
    ///
    /// - Parameters:
    ///   - id: The user's ID.
    ///   - email: The user's email.
    func saveUser(id: String?, email: String?)
}

/// The session store in the Keychain group shared with the AutoFill extension.
nonisolated struct KeychainSessionStore: SessionStore {
    /// Returns the access token from the Keychain.
    func loadAccessToken() -> String? {
        KeychainService.loadAccessToken()
    }

    /// Returns the refresh token from the Keychain.
    func loadRefreshToken() -> String? {
        KeychainService.loadRefreshToken()
    }

    /// Saves both tokens to the Keychain.
    func saveTokens(access: String, refresh: String) {
        KeychainService.saveAccessToken(access)
        KeychainService.saveRefreshToken(refresh)
    }

    /// Deletes both tokens from the Keychain.
    func deleteTokens() {
        KeychainService.deleteAccessToken()
        KeychainService.deleteRefreshToken()
    }

    /// Returns the user's ID from the Keychain.
    func loadUserID() -> String? {
        KeychainService.loadUserID()
    }

    /// Returns the user's email from the Keychain.
    func loadEmail() -> String? {
        KeychainService.loadEmail()
    }

    /// Saves the user's ID and email to the Keychain, deleting `nil` values.
    func saveUser(id: String?, email: String?) {
        if let id { KeychainService.saveUserID(id) } else { KeychainService.deleteUserID() }
        if let email { KeychainService.saveEmail(email) } else { KeychainService.deleteEmail() }
    }
}
