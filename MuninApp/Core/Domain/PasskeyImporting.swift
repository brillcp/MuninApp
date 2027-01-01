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
    /// - Parameters:
    ///   - passkeys: The passkeys to save.
    ///   - progress: Called with the number saved so far after each one.
    /// - Returns: The number of passkeys saved.
    func add(_ passkeys: [ImportedPasskey], progress: (Int) -> Void) async throws -> Int
}
