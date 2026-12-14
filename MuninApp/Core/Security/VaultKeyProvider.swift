/// An object that provides the unlocked vault's key, such as ``VaultSession``.
///
/// Models read the vault through it on each use, so a lock or a changed
/// master password takes effect immediately.
protocol VaultKeyProvider: AnyObject {
    /// The vault key and password proof, or `nil` while the vault is locked.
    var vault: UnlockedVault? { get }
}

extension VaultKeyProvider {
    /// A Boolean value that indicates whether the vault is unlocked.
    var isUnlocked: Bool { vault != nil }

    /// Returns the unlocked vault.
    ///
    /// - Throws: ``VaultError/keyMissing`` while the vault is locked.
    func unlockedVault() throws -> UnlockedVault {
        guard let vault else { throw VaultError.keyMissing }
        return vault
    }
}
