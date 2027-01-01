import CryptoKit
import Foundation

/// Reads the items another app sends through credential exchange, in the
/// Credential Exchange Format (CXF).
///
/// Each item becomes a password, a 2FA account, a card, or a passkey. A note
/// on a login or card becomes its note. Items Munin can't store, such as Wi-Fi
/// networks, notes on their own, and passkeys that don't use P-256 keys, are
/// counted as skipped.
nonisolated enum CredentialExchangeParser {
    /// The items read from an export.
    struct Import: Sendable {
        /// The logins.
        var passwords: [PasswordFields] = []
        /// The 2FA accounts.
        var twoFactorAccounts: [OTPAccount] = []
        /// The payment cards.
        var cards: [CardFields] = []
        /// The passkeys.
        var passkeys: [ImportedPasskey] = []
        /// The number of items and credentials that Munin can't store.
        var skipped = 0
    }

    /// Reads an export encoded as CXF JSON.
    static func parse(_ data: Data) throws -> Import {
        let header = try JSONDecoder().decode(Header.self, from: data)
        var result = Import()
        for item in header.accounts.flatMap(\.items) {
            read(item, into: &result)
        }
        return result
    }
}

nonisolated private extension CredentialExchangeParser {
    /// The top level of an export.
    struct Header: Decodable {
        /// The exporter's accounts.
        let accounts: [Account]
    }

    /// One account of the exporter, holding its items.
    struct Account: Decodable {
        /// The account's items.
        let items: [Item]
    }

    /// An item, such as a login, with its credentials.
    struct Item: Decodable {
        /// The item's name.
        let title: String?
        /// Where the item is used.
        let scope: Scope?
        /// The item's credentials.
        let credentials: [Credential]
    }

    /// The websites an item is used on.
    struct Scope: Decodable {
        /// The websites.
        let urls: [String]?
    }

    /// A text value with its type.
    struct Field: Decodable {
        /// The value.
        let value: String
    }

    /// One credential of an item; which properties are set depends on ``type``.
    struct Credential: Decodable {
        /// The kind of credential, such as `basic-auth` or `passkey`.
        let type: String
        /// A login's username.
        let username: Field?
        /// A login's password.
        let password: Field?
        /// A 2FA secret in Base32.
        let secret: String?
        /// The seconds each 2FA code is valid.
        let period: Int?
        /// The digits in each 2FA code.
        let digits: Int?
        /// The 2FA hash function, such as `sha1`.
        let algorithm: String?
        /// The 2FA issuer.
        let issuer: String?
        /// The 2FA account name.
        let totpUsername: String?
        /// A passkey's credential identifier, in base64url.
        let credentialId: String?
        /// A passkey's site.
        let rpId: String?
        /// A passkey's user name.
        let passkeyUsername: String?
        /// A passkey's user handle, in base64url.
        let userHandle: String?
        /// A passkey's private key, as PKCS #8 in base64url.
        let key: String?
        /// A card number.
        let number: Field?
        /// A card's holder.
        let fullName: Field?
        /// A card's security code.
        let verificationNumber: Field?
        /// A card's expiry date, such as `2029-08`.
        let expiryDate: Field?
        /// A note's text.
        let content: Field?

        enum CodingKeys: String, CodingKey {
            case type, username, password, secret, period, digits, algorithm, issuer
            case credentialId, rpId, userHandle, key
            case number, fullName, verificationNumber, expiryDate, content
        }

        /// Decodes the properties for ``type``. The `username` of a TOTP or
        /// passkey is plain text; that of a login is a field.
        init(from decoder: any Decoder) throws {
            let container = try decoder.container(keyedBy: CodingKeys.self)
            type = try container.decode(String.self, forKey: .type)
            username = try type == "basic-auth" ? container.decodeIfPresent(Field.self, forKey: .username) : nil
            totpUsername = try type == "totp" ? container.decodeIfPresent(String.self, forKey: .username) : nil
            passkeyUsername = try type == "passkey" ? container.decodeIfPresent(String.self, forKey: .username) : nil
            password = try container.decodeIfPresent(Field.self, forKey: .password)
            secret = try container.decodeIfPresent(String.self, forKey: .secret)
            period = try container.decodeIfPresent(Int.self, forKey: .period)
            digits = try container.decodeIfPresent(Int.self, forKey: .digits)
            algorithm = try container.decodeIfPresent(String.self, forKey: .algorithm)
            issuer = try container.decodeIfPresent(String.self, forKey: .issuer)
            credentialId = try container.decodeIfPresent(String.self, forKey: .credentialId)
            rpId = try container.decodeIfPresent(String.self, forKey: .rpId)
            userHandle = try container.decodeIfPresent(String.self, forKey: .userHandle)
            key = try container.decodeIfPresent(String.self, forKey: .key)
            number = try container.decodeIfPresent(Field.self, forKey: .number)
            fullName = try container.decodeIfPresent(Field.self, forKey: .fullName)
            verificationNumber = try container.decodeIfPresent(Field.self, forKey: .verificationNumber)
            expiryDate = try container.decodeIfPresent(Field.self, forKey: .expiryDate)
            content = try container.decodeIfPresent(Field.self, forKey: .content)
        }
    }

    /// Adds an item's credentials to the result.
    static func read(_ item: Item, into result: inout Import) {
        let title = item.title ?? ""
        let url = item.scope?.urls?.first ?? ""
        let note = item.credentials.first { $0.type == "note" }?.content?.value ?? ""
        let login = item.credentials.first { $0.type == "basic-auth" }
        var stored = false
        if let login, let password = login.password?.value, !password.isEmpty {
            result.passwords.append(PasswordFields(
                name: title.isEmpty ? url : title,
                url: url,
                username: login.username?.value ?? "",
                password: password,
                note: note
            ))
            stored = true
        }
        for credential in item.credentials {
            switch credential.type {
            case "basic-auth", "note":
                continue
            case "totp":
                guard let account = account(credential, title: title, fallbackName: login?.username?.value) else {
                    result.skipped += 1
                    continue
                }
                result.twoFactorAccounts.append(account)
                stored = true
            case "passkey":
                guard let passkey = passkey(credential) else {
                    result.skipped += 1
                    continue
                }
                result.passkeys.append(passkey)
                stored = true
            case "credit-card":
                guard let number = credential.number?.value, !number.isEmpty else {
                    result.skipped += 1
                    continue
                }
                result.cards.append(CardFields(
                    name: title,
                    holder: credential.fullName?.value ?? "",
                    number: number,
                    expiry: expiry(credential.expiryDate?.value),
                    cvv: credential.verificationNumber?.value ?? "",
                    note: note
                ))
                stored = true
            default:
                result.skipped += 1
            }
        }
        if !stored, item.credentials.contains(where: { $0.type == "basic-auth" || $0.type == "note" }) {
            result.skipped += 1
        }
    }

    /// Returns a 2FA account, or `nil` if its secret can't be read.
    static func account(_ credential: Credential, title: String, fallbackName: String?) -> OTPAccount? {
        guard let text = credential.secret, let secret = Base32.decode(text), !secret.isEmpty else { return nil }
        var account = OTPAccount(issuer: credential.issuer ?? title, name: credential.totpUsername ?? fallbackName ?? "", secret: secret)
        if let digits = credential.digits { account.digits = digits }
        if let period = credential.period { account.period = period }
        switch credential.algorithm?.lowercased() {
        case "sha256": account.algorithm = .sha256
        case "sha512": account.algorithm = .sha512
        default: account.algorithm = .sha1
        }
        return account
    }

    /// Returns a passkey, or `nil` if a field is missing or its key isn't a P-256 key.
    static func passkey(_ credential: Credential) -> ImportedPasskey? {
        guard let relyingParty = credential.rpId,
              let credentialID = credential.credentialId.flatMap(base64URL),
              let userHandle = credential.userHandle.flatMap(base64URL),
              let keyData = credential.key.flatMap(base64URL),
              let key = try? P256.Signing.PrivateKey(derRepresentation: keyData) else { return nil }
        return ImportedPasskey(
            relyingParty: relyingParty,
            userName: credential.passkeyUsername ?? "",
            userHandle: userHandle,
            credentialID: credentialID,
            privateKey: key.rawRepresentation
        )
    }

    /// Converts a CXF expiry date such as `2029-08` to Munin's `08/29`.
    static func expiry(_ value: String?) -> String {
        guard let value else { return "" }
        let parts = value.split(separator: "-")
        guard parts.count >= 2, parts[0].count == 4 else { return value }
        return "\(parts[1])/\(parts[0].suffix(2))"
    }

    /// Decodes base64url, with or without padding, or standard base64.
    static func base64URL(_ text: String) -> Data? {
        var base64 = text.replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        return Data(base64Encoded: base64)
    }
}
