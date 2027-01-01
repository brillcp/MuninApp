import Foundation

/// Converts between the server's encrypted passkey records and the decrypted
/// passkeys the app works with.
///
/// Bulk decoding runs off the main actor.
nonisolated enum PasskeyDecoder {
    /// Decrypts every field of each passkey record except the private key, off
    /// the main actor.
    static func items(from records: [EncryptedPasskey], vault: UnlockedVault) async -> VaultDecoder.Decoded<PasskeyItem> {
        await Task.detached(priority: .userInitiated) {
            var items: [PasskeyItem] = []
            items.reserveCapacity(records.count)
            var failures = 0
            for record in records {
                if let item = try? Self.item(from: record, vault: vault) {
                    items.append(item)
                } else {
                    failures += 1
                }
            }
            return VaultDecoder.Decoded(items: items, failures: failures)
        }.value
    }

    /// Decrypts a passkey record's site, user name, user handle and credential identifier.
    static func item(from record: EncryptedPasskey, vault: UnlockedVault) throws -> PasskeyItem {
        PasskeyItem(
            id: record.id,
            relyingParty: String(decoding: try open(record.relyingParty, .relyingParty, vault: vault), as: UTF8.self),
            userName: String(decoding: try open(record.userName, .userName, vault: vault), as: UTF8.self),
            userHandle: try open(record.userHandle, .userHandle, vault: vault),
            credentialID: try open(record.credentialID, .credentialID, vault: vault),
            encryptedPrivateKey: record.privateKey,
            created: record.createdAt,
            lastUsed: record.updatedAt
        )
    }

    /// Encrypts a new passkey's fields separately, binding each ciphertext to its field.
    ///
    /// - Parameters:
    ///   - registration: The new passkey, from ``PasskeyAuthenticator/register(relyingPartyID:)``.
    ///   - relyingParty: The site's identifier.
    ///   - userName: The user name the site gave the passkey.
    ///   - userHandle: The site's identifier for the account.
    ///   - vault: The unlocked vault.
    /// - Returns: The request body with every field encrypted.
    static func seal(
        _ registration: PasskeyRegistration,
        relyingParty: String,
        userName: String,
        userHandle: Data,
        vault: UnlockedVault
    ) throws -> PasskeyFieldsBody {
        try seal(ImportedPasskey(
            relyingParty: relyingParty,
            userName: userName,
            userHandle: userHandle,
            credentialID: registration.credentialID,
            privateKey: registration.privateKey
        ), vault: vault)
    }

    /// Encrypts a passkey's fields separately, binding each ciphertext to its field.
    ///
    /// - Parameters:
    ///   - passkey: The passkey, such as one received from another app.
    ///   - vault: The unlocked vault.
    /// - Returns: The request body with every field encrypted.
    static func seal(_ passkey: ImportedPasskey, vault: UnlockedVault) throws -> PasskeyFieldsBody {
        func seal(_ value: Data, _ field: PasskeyField) throws -> String {
            try VaultCrypto.seal(value, passkeyField: field, key: vault.key, userID: vault.userID)
        }
        return PasskeyFieldsBody(
            relyingParty: try seal(Data(passkey.relyingParty.utf8), .relyingParty),
            userName: try seal(Data(passkey.userName.utf8), .userName),
            userHandle: try seal(passkey.userHandle, .userHandle),
            credentialID: try seal(passkey.credentialID, .credentialID),
            privateKey: try seal(passkey.privateKey, .privateKey)
        )
    }

    /// Decrypts a passkey's private key for a sign-in.
    static func privateKey(of item: PasskeyItem, vault: UnlockedVault) throws -> Data {
        try open(item.encryptedPrivateKey, .privateKey, vault: vault)
    }
}

nonisolated private extension PasskeyDecoder {
    /// Decrypts one field of a passkey.
    static func open(_ ciphertext: String, _ field: PasskeyField, vault: UnlockedVault) throws -> Data {
        try VaultCrypto.open(ciphertext, passkeyField: field, key: vault.key, userID: vault.userID)
    }
}
