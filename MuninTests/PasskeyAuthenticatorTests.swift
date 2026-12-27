import CryptoKit
import Foundation
@testable import MuninApp
import Testing

@Suite("PasskeyAuthenticator")
struct PasskeyAuthenticatorTests {
    /// The site the passkeys are made for.
    private let relyingPartyID = "example.com"
    /// The CBOR header of the attestation object up to the authenticator data's byte string:
    /// `{"fmt": "none", "attStmt": {}, "authData": h'…'}` with 148 bytes of authenticator data.
    private let attestationHeader = "a3" + "63666d74" + "646e6f6e65" + "6761747453746d74" + "a0" + "686175746844617461" + "5894"

    @Test("Registration returns a 'none' attestation object with the credential and its public key")
    func registration() throws {
        let registration = PasskeyAuthenticator.register(relyingPartyID: relyingPartyID)
        let object = registration.attestationObject
        #expect(object.prefix(30).hexString == attestationHeader)

        let authenticatorData = object.dropFirst(30)
        #expect(authenticatorData.count == 148)
        #expect(authenticatorData.prefix(32) == Data(SHA256.hash(data: Data(relyingPartyID.utf8))))
        #expect(authenticatorData.byte(at: 32) == 0x5d)
        #expect(authenticatorData.bytes(33, 4) == Data([0, 0, 0, 0]))
        #expect(authenticatorData.bytes(37, 16) == withUnsafeBytes(of: PasskeyAuthenticator.aaguid.uuid) { Data($0) })
        #expect(authenticatorData.bytes(53, 2) == Data([0, 16]))
        #expect(authenticatorData.bytes(55, 16) == registration.credentialID)

        let publicKey = try P256.Signing.PrivateKey(rawRepresentation: registration.privateKey).publicKey.rawRepresentation
        let coseKey = authenticatorData.bytes(71, 77)
        #expect(coseKey.prefix(10).hexString == "a5010203262001215820")
        #expect(coseKey.bytes(10, 32) == publicKey.prefix(32))
        #expect(coseKey.bytes(42, 3).hexString == "225820")
        #expect(coseKey.bytes(45, 32) == publicKey.suffix(32))
    }

    @Test("Each passkey gets its own key and credential identifier")
    func uniqueCredentials() {
        let first = PasskeyAuthenticator.register(relyingPartyID: relyingPartyID)
        let second = PasskeyAuthenticator.register(relyingPartyID: relyingPartyID)
        #expect(first.credentialID != second.credentialID)
        #expect(first.privateKey != second.privateKey)
    }

    @Test("A sign-in signature verifies with the passkey's public key")
    func assertion() throws {
        let registration = PasskeyAuthenticator.register(relyingPartyID: relyingPartyID)
        let clientDataHash = Data(SHA256.hash(data: Data("client data".utf8)))
        let assertion = try PasskeyAuthenticator.assert(
            relyingPartyID: relyingPartyID, clientDataHash: clientDataHash, privateKey: registration.privateKey
        )

        #expect(assertion.authenticatorData.count == 37)
        #expect(assertion.authenticatorData.prefix(32) == Data(SHA256.hash(data: Data(relyingPartyID.utf8))))
        #expect(assertion.authenticatorData.byte(at: 32) == 0x1d)
        #expect(assertion.authenticatorData.bytes(33, 4) == Data([0, 0, 0, 0]))

        let publicKey = try P256.Signing.PrivateKey(rawRepresentation: registration.privateKey).publicKey
        let signature = try P256.Signing.ECDSASignature(derRepresentation: assertion.signature)
        #expect(publicKey.isValidSignature(signature, for: assertion.authenticatorData + clientDataHash))
    }

    @Test("Signing in with an invalid private key throws")
    func invalidKey() {
        #expect(throws: (any Error).self) {
            try PasskeyAuthenticator.assert(relyingPartyID: relyingPartyID, clientDataHash: Data(count: 32), privateKey: Data([1, 2, 3]))
        }
    }
}

private extension Data {
    /// Returns the byte at an offset from the start, whatever the slice's indices.
    func byte(at offset: Int) -> UInt8 {
        self[startIndex + offset]
    }

    /// Returns a range of bytes at an offset from the start, as their own data.
    func bytes(_ offset: Int, _ count: Int) -> Data {
        Data(self[(startIndex + offset)..<(startIndex + offset + count)])
    }
}
