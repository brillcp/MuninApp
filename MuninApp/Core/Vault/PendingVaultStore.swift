import CryptoKit
import Foundation

/// A vault created on this device before the user signs in.
///
/// The user chooses a master password during onboarding, before Sign in with
/// Apple. The vault key and the keys derived from the password are kept on the
/// device until sign-in, when the vault key is wrapped with the user's ID and
/// saved to the server. The master password itself is never stored.
nonisolated struct PendingVault: Sendable {
    /// The new vault key, which is also the recovery key.
    let key: SymmetricKey
    /// The key derivation parameters the password keys were derived with.
    let parameters: KDFParameters
    /// The wrapping key and proof derived from the master password.
    let passwordKeys: DerivedKeys
}

/// Storage for a ``PendingVault`` in the device's Keychain.
///
/// The item is readable only while the device is unlocked, never syncs, and
/// is deleted once the vault is saved to the server.
nonisolated enum PendingVaultStore {
    /// The stored format: every key base64-encoded.
    private struct Stored: Codable {
        /// The vault key, base64-encoded.
        let key: String
        /// The key derivation parameters.
        let parameters: KDFParameters
        /// The password's wrapping key, base64-encoded.
        let wrappingKey: String
        /// The password's proof, base64-encoded.
        let proof: String
    }

    /// Saves the vault, replacing any vault saved before.
    ///
    /// - Returns: `true` if the vault was saved.
    @discardableResult
    static func save(_ vault: PendingVault) -> Bool {
        let stored = Stored(
            key: vault.key.withUnsafeBytes { Data($0) }.base64EncodedString(),
            parameters: vault.parameters,
            wrappingKey: vault.passwordKeys.wrappingKey.withUnsafeBytes { Data($0) }.base64EncodedString(),
            proof: vault.passwordKeys.proof
        )
        guard let data = try? JSONEncoder().encode(stored) else { return false }
        return KeychainService.savePendingVault(data)
    }

    /// Returns the saved vault, or `nil` if there's none or it can't be read.
    static func load() -> PendingVault? {
        guard let data = KeychainService.loadPendingVault(),
              let stored = try? JSONDecoder().decode(Stored.self, from: data),
              let key = Data(base64Encoded: stored.key), key.count == 32,
              let wrappingKey = Data(base64Encoded: stored.wrappingKey), wrappingKey.count == 32 else { return nil }
        return PendingVault(
            key: SymmetricKey(data: key),
            parameters: stored.parameters,
            passwordKeys: DerivedKeys(wrappingKey: SymmetricKey(data: wrappingKey), proof: stored.proof)
        )
    }

    /// Deletes the saved vault.
    static func delete() {
        KeychainService.deletePendingVault()
    }
}
