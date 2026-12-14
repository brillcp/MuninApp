import CryptoKit
import Foundation
@testable import MuninApp
import Testing

@Suite("Vault session")
struct VaultSessionTests {
    /// The master password the test vault is wrapped with.
    private let password = "correct horse"

    /// Returns a locked session over a fake API, and the vault's recovery key.
    private func makeLockedSession() async throws -> (VaultSession, recoveryKey: String) {
        let api = FakeMuninAPI()
        let key = SymmetricKey(size: .bits256)
        let (body, _) = try await VaultKeyCrypto.makeVaultKeyBody(key: key, password: password, userID: "user-1", currentProof: nil, parameters: fastKDF)
        api.record = VaultKeyCrypto.record(for: body)
        let settings = VaultSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let session = VaultSession(api: api, user: FakeUser(), settings: settings, biometricsAvailable: false)
        await session.prepare()
        return (session, VaultKeyStore.recoveryString(for: key))
    }

    @Test("A wrong master password keeps the vault locked")
    func wrongPassword() async throws {
        let (session, _) = try await makeLockedSession()

        await session.unlock(masterPassword: "wrong")

        #expect(session.state == .locked)
        #expect(session.vault == nil)
        #expect(session.errorMessage != nil)
    }

    @Test("Locking removes the vault key")
    func lock() async throws {
        let (session, _) = try await makeLockedSession()
        await session.unlock(masterPassword: password)
        #expect(session.isUnlocked)

        session.lock()

        #expect(session.state == .locked)
        #expect(session.vault == nil)
    }

    @Test("The recovery key starts a reset, which can be canceled")
    func cancelReset() async throws {
        let (session, recoveryKey) = try await makeLockedSession()

        session.unlock(recoveryKey: recoveryKey)
        #expect(session.state == .needsMasterPassword)
        #expect(session.isResettingMasterPassword)
        #expect(session.vault == nil)

        session.cancelReset()
        #expect(session.state == .locked)
        #expect(!session.isResettingMasterPassword)
    }

    @Test("A wrong recovery key doesn't start a reset")
    func wrongRecoveryKey() async throws {
        let (session, _) = try await makeLockedSession()

        session.unlock(recoveryKey: "not a key")

        #expect(session.state == .locked)
        #expect(session.errorMessage != nil)
    }

    @Test("A reset unlocks with the same key and the new password")
    func reset() async throws {
        let (session, recoveryKey) = try await makeLockedSession()
        session.unlock(recoveryKey: recoveryKey)

        await session.setMasterPassword("new password 12!")

        let vault = try #require(session.vault)
        #expect(session.state == .unlocked)
        #expect(session.newRecoveryKey == nil)
        #expect(VaultKeyStore.recoveryString(for: vault.key) == recoveryKey)

        session.lock()
        await session.unlock(masterPassword: "new password 12!")
        #expect(session.isUnlocked)
    }
}
