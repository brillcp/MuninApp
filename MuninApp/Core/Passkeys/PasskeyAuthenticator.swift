import CryptoKit
import Foundation

/// A new passkey: its key pair and what the site receives when it's registered.
nonisolated struct PasskeyRegistration: Sendable {
    /// The credential's identifier, which the site stores and sends back at sign-in.
    let credentialID: Data
    /// The P-256 private key's raw representation, to be sealed into the vault.
    let privateKey: Data
    /// The CBOR attestation object with the public key, in the "none" format.
    let attestationObject: Data
}

/// What the site receives at sign-in.
nonisolated struct PasskeyAssertion: Sendable {
    /// The authenticator data that was signed.
    let authenticatorData: Data
    /// The DER-encoded ECDSA signature over the authenticator data and the client data hash.
    let signature: Data
}

/// Creates passkeys and signs in with them, as a WebAuthn authenticator.
///
/// Passkeys are ES256 (P-256) key pairs, synced with the vault, so the
/// authenticator data marks them as backup eligible and backed up. The sign
/// counter is always 0, as for every synced passkey. Registration uses the
/// "none" attestation, so nothing is signed with an attestation key.
nonisolated enum PasskeyAuthenticator {
    /// The identifier of Munin as a passkey provider, which sites can show
    /// next to the passkeys it made.
    static let aaguid = UUID(uuidString: "66071211-E653-4E5D-91DA-21B9A096B6C8")!

    /// The number of random bytes in a credential identifier.
    private static let credentialIDLength = 16

    /// Creates a passkey for a site.
    ///
    /// - Parameter relyingPartyID: The site's identifier, such as `github.com`.
    /// - Returns: The new passkey and its attestation object.
    static func register(relyingPartyID: String) -> PasskeyRegistration {
        let privateKey = P256.Signing.PrivateKey()
        let credentialID = randomBytes(count: credentialIDLength)
        let authenticatorData = authenticatorData(
            relyingPartyID: relyingPartyID,
            flags: [.userPresent, .userVerified, .backupEligible, .backedUp, .attestedCredentialData],
            attestedCredentialData: attestedCredentialData(credentialID: credentialID, publicKey: privateKey.publicKey)
        )
        let attestationObject = CBOR.map([
            (.text("fmt"), .text("none")),
            (.text("attStmt"), .map([])),
            (.text("authData"), .bytes(authenticatorData)),
        ])
        return PasskeyRegistration(
            credentialID: credentialID,
            privateKey: privateKey.rawRepresentation,
            attestationObject: attestationObject.encoded
        )
    }

    /// Signs in to a site with a passkey.
    ///
    /// - Parameters:
    ///   - relyingPartyID: The site's identifier, such as `github.com`.
    ///   - clientDataHash: The SHA-256 hash of the client data, from the request.
    ///   - privateKey: The passkey's private key, as ``PasskeyRegistration/privateKey`` stored it.
    /// - Returns: The authenticator data and its signature.
    static func assert(relyingPartyID: String, clientDataHash: Data, privateKey: Data) throws -> PasskeyAssertion {
        let key = try P256.Signing.PrivateKey(rawRepresentation: privateKey)
        let authenticatorData = authenticatorData(
            relyingPartyID: relyingPartyID,
            flags: [.userPresent, .userVerified, .backupEligible, .backedUp],
            attestedCredentialData: nil
        )
        let signature = try key.signature(for: authenticatorData + clientDataHash)
        return PasskeyAssertion(authenticatorData: authenticatorData, signature: signature.derRepresentation)
    }
}

nonisolated extension PasskeyAuthenticator {
    /// The flags byte of the authenticator data.
    nonisolated struct Flags: OptionSet {
        /// The user was present.
        static let userPresent = Flags(rawValue: 1 << 0)
        /// The user was verified, with Face ID, Touch ID or the master password.
        static let userVerified = Flags(rawValue: 1 << 2)
        /// The passkey can be synced to other devices.
        static let backupEligible = Flags(rawValue: 1 << 3)
        /// The passkey is synced to other devices.
        static let backedUp = Flags(rawValue: 1 << 4)
        /// The authenticator data includes the credential's identifier and public key.
        static let attestedCredentialData = Flags(rawValue: 1 << 6)

        let rawValue: UInt8
    }

    /// Returns the authenticator data: the site's ID hash, the flags, the sign
    /// counter (always 0), and at registration the attested credential data.
    ///
    /// - Parameters:
    ///   - relyingPartyID: The site's identifier.
    ///   - flags: The flags to set.
    ///   - attestedCredentialData: The credential's data at registration, `nil` at sign-in.
    /// - Returns: The authenticator data.
    static func authenticatorData(relyingPartyID: String, flags: Flags, attestedCredentialData: Data?) -> Data {
        var data = Data(SHA256.hash(data: Data(relyingPartyID.utf8)))
        data.append(flags.rawValue)
        data.append(contentsOf: [0, 0, 0, 0])
        if let attestedCredentialData { data.append(attestedCredentialData) }
        return data
    }

    /// Returns the attested credential data: the AAGUID, the credential's
    /// identifier with its length, and the public key as a COSE key.
    ///
    /// - Parameters:
    ///   - credentialID: The credential's identifier.
    ///   - publicKey: The credential's public key.
    /// - Returns: The attested credential data.
    static func attestedCredentialData(credentialID: Data, publicKey: P256.Signing.PublicKey) -> Data {
        var data = withUnsafeBytes(of: aaguid.uuid) { Data($0) }
        data.append(contentsOf: withUnsafeBytes(of: UInt16(credentialID.count).bigEndian, Array.init))
        data.append(credentialID)
        data.append(coseKey(publicKey).encoded)
        return data
    }

    /// Returns a public key as a COSE EC2 key for ES256 (RFC 9053).
    ///
    /// - Parameter publicKey: The public key.
    /// - Returns: The COSE key, with its entries in canonical order.
    static func coseKey(_ publicKey: P256.Signing.PublicKey) -> CBOR {
        let coordinates = publicKey.rawRepresentation
        return .map([
            (.integer(1), .integer(2)),
            (.integer(3), .integer(-7)),
            (.integer(-1), .integer(1)),
            (.integer(-2), .bytes(coordinates.prefix(32))),
            (.integer(-3), .bytes(coordinates.suffix(32))),
        ])
    }
}

nonisolated private extension PasskeyAuthenticator {
    /// Returns cryptographically random bytes.
    ///
    /// - Parameter count: The number of bytes.
    /// - Returns: The random bytes.
    static func randomBytes(count: Int) -> Data {
        var generator = SystemRandomNumberGenerator()
        return Data((0..<count).map { _ in UInt8.random(in: .min ... .max, using: &generator) })
    }
}
