import CryptoKit
import Foundation
@testable import MuninApp
import Testing

@Suite("Importer")
struct ImporterTests {
    let passwords = FakePasswords()
    let codes = FakeTwoFactorAccounts()
    let cards = FakeCards()
    let passkeys = FakePasskeys()
    let key = P256.Signing.PrivateKey()

    /// Returns an importer that receives the given export from another app.
    private func importer(receiving export: Data = Data()) -> Importer {
        Importer(
            models: Importer.Models(passwords: passwords, twoFactor: codes, cards: cards, passkeys: passkeys),
            receive: { _ in export }
        )
    }

    /// An export with two logins, a 2FA secret, a card, a passkey, and a Wi-Fi network.
    private var export: Data {
        let keyText = key.derRepresentation.base64EncodedString()
        return Data("""
        {"version":{"major":1,"minor":0},"exporterRpId":"apple.com","exporterDisplayName":"Passwords","timestamp":0,
         "accounts":[{"id":"QQ","username":"","email":"","items":[
          {"id":"MQ","title":"GitHub","credentials":[
            {"type":"basic-auth","username":{"fieldType":"string","value":"me"},"password":{"fieldType":"concealed-string","value":"a"}},
            {"type":"totp","secret":"JBSWY3DPEHPK3PXP","issuer":"GitHub","username":"me"}]},
          {"id":"Mg","title":"GitLab","credentials":[
            {"type":"basic-auth","username":{"fieldType":"string","value":"me"},"password":{"fieldType":"concealed-string","value":"b"}}]},
          {"id":"Mw","title":"Visa","credentials":[
            {"type":"credit-card","number":{"fieldType":"string","value":"4111"}}]},
          {"id":"NA","title":"example.com","credentials":[
            {"type":"passkey","credentialId":"AQ","rpId":"example.com","username":"ada","userHandle":"Ag","key":"\(keyText)"}]},
          {"id":"NQ","title":"Home","credentials":[{"type":"wifi"}]}]}]}
        """.utf8)
    }

    @Test("Plans only new items, counting stored and unsupported ones as skipped")
    func plan() async throws {
        passwords.stored = [PasswordFields(name: "GitLab")]
        let importer = importer(receiving: export)

        await importer.prepare(exchange: UUID())
        let plan = try #require(importer.plan)
        #expect(plan.source == .otherApp)
        #expect(plan.passwords.map(\.name) == ["GitHub"])
        #expect(plan.twoFactorAccounts.count == 1)
        #expect(plan.cards.count == 1)
        #expect(plan.passkeys.count == 1)
        #expect(plan.duplicatePasswordCount == 1)
        #expect(plan.skippedCount == 2)
        #expect(passwords.hasLoaded && codes.hasLoaded && cards.hasLoaded && passkeys.hasLoaded)
    }

    @Test("Adds every kind of item and reports the result")
    func run() async throws {
        let importer = importer(receiving: export)
        await importer.prepare(exchange: UUID())

        await importer.run(try #require(importer.plan))
        #expect(passwords.stored.count == 2)
        #expect(codes.stored.count == 1)
        #expect(cards.stored.count == 1)
        #expect(passkeys.stored.map(\.privateKey) == [key.rawRepresentation])
        #expect(importer.message != nil)
        #expect(importer.progress == nil)
    }

    @Test("A failure is reported, and the other kinds are still added")
    func failure() async throws {
        passkeys.addError = URLError(.notConnectedToInternet)
        let importer = importer(receiving: export)
        await importer.prepare(exchange: UUID())

        await importer.run(try #require(importer.plan))
        #expect(passwords.stored.count == 2)
        #expect(cards.stored.count == 1)
        let message = try #require(importer.message)
        #expect(message.contains(URLError(.notConnectedToInternet).muninDescription))
    }

    @Test("An export that can't be read shows an error and no plan")
    func unreadable() async {
        let importer = importer(receiving: Data("not json".utf8))
        await importer.prepare(exchange: UUID())
        #expect(importer.plan == nil)
        #expect(importer.message != nil)
    }

    @Test("A CSV file is planned as a file import, without loading cards or passkeys")
    func file() async throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("\(UUID().uuidString).csv")
        try Data("name,url,username,password\nGitHub,github.com,me,a\n".utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url) }
        let importer = importer()

        await importer.prepare(fileAt: url)
        let plan = try #require(importer.plan)
        #expect(plan.source == .file)
        #expect(plan.passwords.map(\.name) == ["GitHub"])
        #expect(!cards.hasLoaded && !passkeys.hasLoaded)
    }

    @Test("Clearing forgets the plan and the result")
    func clear() async {
        let importer = importer(receiving: export)
        await importer.prepare(exchange: UUID())
        importer.clear()
        #expect(importer.plan == nil)
        #expect(importer.message == nil)
    }
}
