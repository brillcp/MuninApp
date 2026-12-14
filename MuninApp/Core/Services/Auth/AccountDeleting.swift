/// An object that deletes the user's account, such as ``AuthManager``.
protocol AccountDeleting: AnyObject {
    /// Deletes the account and all its data, then signs out.
    ///
    /// - Parameters:
    ///   - appleAuthorizationCode: A fresh Sign in with Apple authorization code.
    ///   - proof: The master password proof from the unlocked vault.
    func deleteAccount(appleAuthorizationCode: String, proof: String?) async throws
}

extension AuthManager: AccountDeleting {}
