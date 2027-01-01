/// The passkeys an import compares with and adds to, such as
/// ``PasskeysViewModel``; tests pass their own.
protocol PasskeyImporting: AnyObject {
    /// A Boolean value that indicates whether the passkeys have loaded.
    var hasLoaded: Bool { get }
    /// Loads the passkeys.
    func refresh() async
    /// Returns the passkeys that aren't stored yet.
    func newPasskeys(in passkeys: [ImportedPasskey]) -> [ImportedPasskey]
    /// Encrypts and stores passkeys.
    ///
    /// - Returns: The number of passkeys added.
    func add(_ passkeys: [ImportedPasskey]) async throws -> Int
}
