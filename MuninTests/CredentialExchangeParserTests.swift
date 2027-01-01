import CryptoKit
import Foundation
@testable import MuninApp
import Testing

@Suite("CredentialExchangeParser")
struct CredentialExchangeParserTests {
    let key = P256.Signing.PrivateKey()

    /// Returns data in base64url without padding.
    private func base64URL(_ data: Data) -> String {
        data.base64EncodedString()
            .replacingOccurrences(of: "+", with: "-")
            .replacingOccurrences(of: "/", with: "_")
            .replacingOccurrences(of: "=", with: "")
    }

    /// An export with a login, its 2FA secret and note, a card, a passkey, and a Wi-Fi network.
    private var export: Data {
        let json = """
        {
          "version": { "major": 1, "minor": 0 },
          "exporterRpId": "apple.com",
          "exporterDisplayName": "Passwords",
          "timestamp": 1767225600,
          "accounts": [{
            "id": "QUJD",
            "username": "",
            "email": "me@example.com",
            "collections": [],
            "items": [
              {
                "id": "MQ",
                "title": "GitHub",
                "scope": { "urls": ["https://github.com"], "androidApps": [] },
                "credentials": [
                  { "type": "basic-auth", "username": { "fieldType": "string", "value": "me" }, "password": { "fieldType": "concealed-string", "value": "hunter2" } },
                  { "type": "totp", "secret": "JBSWY3DPEHPK3PXP", "period": 30, "digits": 6, "algorithm": "sha1", "username": "me", "issuer": "GitHub" },
                  { "type": "note", "content": { "fieldType": "string", "value": "Work account" } }
                ]
              },
              {
                "id": "Mg",
                "title": "Visa",
                "credentials": [
                  { "type": "credit-card", "number": { "fieldType": "string", "value": "4111 1111 1111 1111" }, "fullName": { "fieldType": "string", "value": "Ada" }, "verificationNumber": { "fieldType": "concealed-string", "value": "123" }, "expiryDate": { "fieldType": "year-month", "value": "2029-08" } }
                ]
              },
              {
                "id": "Mw",
                "title": "example.com",
                "credentials": [
                  { "type": "passkey", "credentialId": "\(base64URL(Data([1, 2, 3])))", "rpId": "example.com", "username": "ada", "userDisplayName": "Ada", "userHandle": "\(base64URL(Data([9, 9])))", "key": "\(base64URL(key.derRepresentation))" }
                ]
              },
              {
                "id": "NA",
                "title": "Home",
                "credentials": [{ "type": "wifi", "ssid": { "fieldType": "string", "value": "Home" } }]
              }
            ]
          }]
        }
        """
        return Data(json.utf8)
    }

    @Test("Reads a login with its 2FA secret and note")
    func login() throws {
        let result = try CredentialExchangeParser.parse(export)
        let password = try #require(result.passwords.first)
        #expect(result.passwords.count == 1)
        #expect(password.name == "GitHub")
        #expect(password.url == "https://github.com")
        #expect(password.username == "me")
        #expect(password.password == "hunter2")
        #expect(password.note == "Work account")
        let account = try #require(result.twoFactorAccounts.first)
        #expect(account.issuer == "GitHub")
        #expect(account.name == "me")
        #expect(account.secret == Base32.decode("JBSWY3DPEHPK3PXP"))
    }

    @Test("Reads a card and converts its expiry date")
    func card() throws {
        let card = try #require(try CredentialExchangeParser.parse(export).cards.first)
        #expect(card.name == "Visa")
        #expect(card.holder == "Ada")
        #expect(card.number == "4111 1111 1111 1111")
        #expect(card.expiry == "08/29")
        #expect(card.cvv == "123")
    }

    @Test("Reads a passkey and keeps its private key")
    func passkey() throws {
        let passkey = try #require(try CredentialExchangeParser.parse(export).passkeys.first)
        #expect(passkey.relyingParty == "example.com")
        #expect(passkey.userName == "ada")
        #expect(passkey.credentialID == Data([1, 2, 3]))
        #expect(passkey.userHandle == Data([9, 9]))
        #expect(passkey.privateKey == key.rawRepresentation)
    }

    @Test("Counts items Munin can't store as skipped")
    func skipped() throws {
        #expect(try CredentialExchangeParser.parse(export).skipped == 1)
    }
}
