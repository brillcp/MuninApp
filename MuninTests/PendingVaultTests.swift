import CryptoKit
import Foundation
@testable import MuninApp
import Testing

/// These tests share the Keychain item for a vault created before sign-in, so
/// they run one at a time and delete it before and after each test.
@Suite("Vault created before sign-in", .serialized)
struct PendingVaultTests {
    private let password = "correct horse 12!"

    private func bytes(_ key: SymmetricKey) -> Data { key.withUnsafeBytes { Data($0) } }

    /// Returns a signed-out session with a fake API.
    private func makeSignedOutSession() -> (VaultSession, FakeMuninAPI, FakeUser) {
        PendingVaultStore.delete()
        let api = FakeMuninAPI()
        let user = FakeUser()
        user.isSignedIn = false
        user.userID = nil
        let settings = VaultSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let session = VaultSession(api: api, user: user, settings: settings, biometricsAvailable: false)
        return (session, api, user)
    }

    /// Signs the fake user in, as Sign in with Apple would.
    private func signIn(_ user: FakeUser) {
        user.isSignedIn = true
        user.userID = "user-1"
    }

    @Test("Round-trips through the Keychain")
    func store() async throws {
        PendingVaultStore.delete()
        defer { PendingVaultStore.delete() }
        let keys = try MasterKey.derive(password: password, parameters: fastKDF)
        let vault = PendingVault(key: SymmetricKey(size: .bits256), parameters: fastKDF, passwordKeys: keys)

        #expect(PendingVaultStore.save(vault))
        let loaded = try #require(PendingVaultStore.load())
        #expect(bytes(loaded.key) == bytes(vault.key))
        #expect(bytes(loaded.passwordKeys.wrappingKey) == bytes(keys.wrappingKey))
        #expect(loaded.passwordKeys.proof == keys.proof)
        #expect(loaded.parameters.salt == fastKDF.salt)

        PendingVaultStore.delete()
        #expect(PendingVaultStore.load() == nil)
    }

    @Test("A master password chosen before sign-in creates a vault on the device")
    func createBeforeSignIn() async throws {
        let (session, api, _) = makeSignedOutSession()
        defer { PendingVaultStore.delete() }

        await session.setMasterPassword(password)

        #expect(session.hasPendingVault)
        #expect(session.pendingRecoveryKey != nil)
        #expect(PendingVaultStore.load() != nil)
        #expect(api.record == nil)
        #expect(session.state != .unlocked)
    }

    @Test("Sign-in saves the vault to the server and unlocks it")
    func saveAfterSignIn() async throws {
        let (session, api, user) = makeSignedOutSession()
        defer { PendingVaultStore.delete() }
        await session.setMasterPassword(password)
        let recoveryKey = try #require(session.pendingRecoveryKey)

        signIn(user)
        await session.prepare()

        #expect(session.state == .unlocked)
        #expect(!session.hasPendingVault)
        #expect(PendingVaultStore.load() == nil)
        let unlockedKey = try #require(session.vault?.key)
        #expect(VaultKeyStore.recoveryString(for: unlockedKey) == recoveryKey.key)

        // The saved key opens with the master password, bound to the user ID.
        let record = try #require(api.record)
        let reopened = try #require(try await VaultKeyCrypto.unlock(record, password: password, userID: "user-1"))
        #expect(bytes(reopened.key) == bytes(unlockedKey))
        #expect(try await VaultKeyCrypto.unlock(record, password: password, userID: "user-2") == nil)
    }

    @Test("An account that already has a vault keeps it, and the device's is discarded")
    func accountHasVault() async throws {
        let (session, api, user) = makeSignedOutSession()
        defer { PendingVaultStore.delete() }
        let (body, _) = try await VaultKeyCrypto.makeVaultKeyBody(
            key: SymmetricKey(size: .bits256), password: "another password 34?", userID: "user-1", currentProof: nil, parameters: fastKDF
        )
        let existing = VaultKeyCrypto.record(for: body)
        api.record = existing
        await session.setMasterPassword(password)

        signIn(user)
        await session.prepare()

        #expect(session.state == .locked)
        #expect(!session.hasPendingVault)
        #expect(PendingVaultStore.load() == nil)
        #expect(session.errorMessage != nil)
        #expect(api.record?.passwordWrappedKey == existing.passwordWrappedKey)
    }
}
