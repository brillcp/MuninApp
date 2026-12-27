import CryptoKit
import Foundation
@testable import MuninApp
import Testing

@Suite("PasskeyDecoder")
struct PasskeyDecoderTests {
    let vault = UnlockedVault(userID: "user-1", key: SymmetricKey(size: .bits256), proof: "proof")
    let registration = PasskeyAuthenticator.register(relyingPartyID: "github.com")
    let userHandle = Data([1, 2, 3, 4])

    private func record(_ body: PasskeyFieldsBody) -> EncryptedPasskey {
        EncryptedPasskey(
            id: UUID(), relyingParty: body.relyingParty, userName: body.userName, userHandle: body.userHandle,
            credentialID: body.credentialID, privateKey: body.privateKey, createdAt: .now, updatedAt: .now
        )
    }

    private func sealed(for vault: UnlockedVault) throws -> PasskeyFieldsBody {
        try PasskeyDecoder.seal(registration, relyingParty: "github.com", userName: "me@example.com", userHandle: userHandle, vault: vault)
    }

    @Test("Decrypts the listed fields and keeps the private key encrypted")
    func item() throws {
        let body = try sealed(for: vault)
        let item = try PasskeyDecoder.item(from: record(body), vault: vault)
        #expect(item.relyingParty == "github.com")
        #expect(item.userName == "me@example.com")
        #expect(item.userHandle == userHandle)
        #expect(item.credentialID == registration.credentialID)
        #expect(item.encryptedPrivateKey == body.privateKey)
        #expect(try PasskeyDecoder.privateKey(of: item, vault: vault) == registration.privateKey)
    }

    @Test("A field's ciphertext doesn't open as another field")
    func fieldBinding() throws {
        let body = try sealed(for: vault)
        let swapped = PasskeyFieldsBody(
            relyingParty: body.userName, userName: body.relyingParty, userHandle: body.userHandle,
            credentialID: body.credentialID, privateKey: body.privateKey
        )
        #expect(throws: (any Error).self) { try PasskeyDecoder.item(from: record(swapped), vault: vault) }
    }

    @Test("Counts records sealed for another user as failures")
    func bulkFailures() async throws {
        let other = UnlockedVault(userID: "user-2", key: vault.key, proof: "proof")
        let decoded = await PasskeyDecoder.items(from: [record(try sealed(for: vault)), record(try sealed(for: other))], vault: vault)
        #expect(decoded.items.count == 1)
        #expect(decoded.failures == 1)
    }
}
