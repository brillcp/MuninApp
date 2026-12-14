/// The 2FA accounts that a password import adds to, such as the 2FA list.
///
/// Password managers' exports can include 2FA setup keys, so the password
/// import adds those through this protocol instead of depending on the 2FA
/// feature.
protocol TwoFactorAccountImporting: AnyObject {
    /// A Boolean value that indicates whether the accounts have loaded.
    var hasLoaded: Bool { get }
    /// Loads the accounts.
    func refresh() async
    /// Returns the accounts that aren't stored yet.
    func newAccounts(in accounts: [OTPAccount]) -> [OTPAccount]
    /// Encrypts and stores accounts, skipping ones already stored.
    ///
    /// - Returns: The number of accounts added.
    func add(_ accounts: [OTPAccount]) async throws -> Int
}
