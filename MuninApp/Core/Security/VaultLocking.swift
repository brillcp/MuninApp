import SwiftUI

/// An object that can lock the vault.
///
/// ``VaultSession`` provides it in the environment, so ``LockToolbarButton``
/// and navigation titles can lock without depending on the session.
protocol VaultLocking: AnyObject {
    /// A Boolean value that indicates whether the vault is unlocked, and so
    /// can be locked.
    var isUnlocked: Bool { get }

    /// Locks the vault.
    func lock()
}

extension EnvironmentValues {
    /// The object that locks the vault, or `nil` where the vault can't be
    /// locked, such as in previews.
    @Entry var vaultLock: (any VaultLocking)?
}
