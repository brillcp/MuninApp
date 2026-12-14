import CryptoKit
import Foundation

/// An object that saves and replaces the wrapped vault key on the server, and
/// keeps a vault created before sign-in on the device until it's saved.
///
/// It wraps keys with ``VaultKeyCrypto``, stores a ``PendingVault`` with
/// ``PendingVaultStore``, and talks to the server. ``VaultSession`` decides
/// when to call it and tracks the lock state.
final class VaultKeyRepository {
    /// The API that stores the wrapped vault key and lists the items.
    private let api: any VaultKeyAPI & CodesAPI & PasswordsAPI

    /// Creates a repository.
    ///
    /// - Parameter api: The API that stores the wrapped vault key and lists the items.
    init(api: any VaultKeyAPI & CodesAPI & PasswordsAPI) {
        self.api = api
    }
}

// MARK: - Public functions
extension VaultKeyRepository {
    /// The outcome of saving a first vault key.
    enum CreateResult {
        /// The key was saved, with its record and the master password's proof.
        case created(VaultKeyRecord, proof: String)
        /// Another device saved a vault key first. This is the server's record.
        case exists(VaultKeyRecord?)
    }

    /// Errors that occur when keeping a vault on the device.
    enum PendingVaultError: Error {
        /// The Keychain didn't save the vault.
        case notSaved
    }

    /// The vault created before sign-in, if one is waiting on this device.
    var pendingVault: PendingVault? {
        PendingVaultStore.load()
    }

    /// Fetches the wrapped vault key, or `nil` if the account has none.
    func fetch() async throws -> VaultKeyRecord? {
        try await api.vaultKey()
    }

    /// Returns a Boolean value that indicates whether the account stores no
    /// items, so a first vault key can be created without orphaning data.
    func accountIsEmpty() async throws -> Bool {
        guard try await api.entries().isEmpty else { return false }
        return try await api.passwords().isEmpty
    }

    /// Wraps a new vault key with a master password and saves it as the
    /// account's first key.
    ///
    /// - Parameters:
    ///   - key: The vault key.
    ///   - password: The new master password.
    ///   - userID: The vault owner's user ID.
    func create(key: SymmetricKey, password: String, userID: String) async throws -> CreateResult {
        let (body, proof) = try await VaultKeyCrypto.makeVaultKeyBody(key: key, password: password, userID: userID, currentProof: nil)
        return try await save(body, proof: proof)
    }

    /// Wraps a vault created before sign-in with the user's ID and saves it as
    /// the account's first key.
    ///
    /// - Parameters:
    ///   - pending: The vault created before sign-in.
    ///   - userID: The vault owner's user ID.
    func create(_ pending: PendingVault, userID: String) async throws -> CreateResult {
        let body = try VaultKeyCrypto.makeVaultKeyBody(
            key: pending.key,
            passwordKeys: pending.passwordKeys,
            parameters: pending.parameters,
            userID: userID,
            currentProof: nil
        )
        return try await save(body, proof: pending.passwordKeys.proof)
    }

    /// Wraps the vault key with a new master password and replaces the
    /// account's key, after a master password change or reset.
    ///
    /// - Parameters:
    ///   - key: The vault key.
    ///   - password: The new master password.
    ///   - userID: The vault owner's user ID.
    ///   - currentProof: The proof that authorizes the change: the current
    ///     master password's, or the recovery key's.
    /// - Returns: The new record and the new master password's proof.
    func replace(key: SymmetricKey, password: String, userID: String, currentProof: String) async throws -> (record: VaultKeyRecord, proof: String) {
        let (body, proof) = try await VaultKeyCrypto.makeVaultKeyBody(key: key, password: password, userID: userID, currentProof: currentProof)
        try await api.replaceVaultKey(body)
        return (VaultKeyCrypto.record(for: body), proof)
    }

    /// Creates a vault before sign-in and keeps it on the device.
    ///
    /// - Parameter password: The new master password.
    /// - Returns: The vault, whose key is also its recovery key.
    /// - Throws: ``PendingVaultError/notSaved`` if the Keychain didn't save it.
    func createPendingVault(password: String) async throws -> PendingVault {
        let pending = try await VaultKeyCrypto.makePendingVault(password: password)
        guard PendingVaultStore.save(pending) else { throw PendingVaultError.notSaved }
        return pending
    }

    /// Deletes the vault created before sign-in from the device.
    func discardPendingVault() {
        PendingVaultStore.delete()
    }
}

// MARK: - Private functions
private extension VaultKeyRepository {
    /// Saves a first vault key, or returns the server's record if another
    /// device saved one first.
    func save(_ body: VaultKeyRequestBody, proof: String) async throws -> CreateResult {
        guard try await api.createVaultKey(body) else {
            return .exists(try await api.vaultKey())
        }
        return .created(VaultKeyCrypto.record(for: body), proof: proof)
    }
}
