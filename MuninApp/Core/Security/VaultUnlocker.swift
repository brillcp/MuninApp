import Foundation

/// Unlocks the vault with Face ID or Touch ID, or with the master password.
///
/// The app's ``VaultSession`` and the AutoFill extension share it, so both
/// unlock the same way. It holds no state and shows no UI besides the system's
/// Face ID or Touch ID prompt.
struct VaultUnlocker {
    /// Returns a Boolean value that indicates whether this device has a Face
    /// ID or Touch ID copy of the user's key, without prompting.
    ///
    /// - Parameter userID: The user whose key to look for.
    func hasBiometricCopy(userID: String) -> Bool {
        VaultKeyStore.hasBiometric(userID: userID)
    }

    /// Reads this device's copy of the user's key after Face ID or Touch ID.
    ///
    /// The Keychain read waits for the prompt, so it runs off the main actor.
    ///
    /// - Parameter userID: The user whose key to read.
    /// - Returns: The unlocked vault, or why it couldn't be read.
    func unlockWithBiometrics(userID: String) async -> VaultKeyStore.BiometricResult {
        let reason = Localized("lock.reason")
        return await Task.detached(priority: .userInitiated) {
            VaultKeyStore.loadWithBiometrics(userID: userID, reason: reason)
        }.value
    }

    /// Unwraps the server's vault key with the master password.
    ///
    /// - Parameters:
    ///   - record: The wrapped vault key from the server.
    ///   - masterPassword: The master password the user entered.
    ///   - userID: The user the key belongs to.
    /// - Returns: The unlocked vault, or `nil` if the password is wrong.
    /// - Throws: An error if the record's key derivation parameters can't be read.
    func unlock(_ record: VaultKeyRecord, masterPassword: String, userID: String) async throws -> UnlockedVault? {
        try await VaultKeyCrypto.unlock(record, password: masterPassword, userID: userID)
    }
}
