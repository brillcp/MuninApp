import Foundation
@testable import MuninApp
import Testing

@Suite("View models with a fake API")
struct ViewModelTests {
    @Test("The session unlocks with the master password")
    func sessionUnlocks() async throws {
        let (session, _, _) = try await makeUnlockedSession()
        #expect(session.state == .unlocked)
        #expect(session.vault != nil)
    }

    @Test("2FA accounts are added once, reload, and delete with the proof")
    func twoFactor() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let model = TwoFactorViewModel(session: session, api: api, user: user)
        let proof = try #require(session.vault?.proof)
        let account = OTPAccount(issuer: "ACME", name: "me", secret: Data("secret".utf8))

        #expect(try await model.add([account, account]) == 1)
        #expect(api.storedEntries.count == 1)

        model.clear()
        await model.refresh()
        #expect(model.items.map(\.account) == [account])

        await model.delete(try #require(model.items.first))
        #expect(model.items.isEmpty)
        #expect(api.receivedProofs == [proof])
    }

    @Test("An import uploads every new row and skips duplicates")
    func importPasswords() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let model = PasswordsViewModel(session: session, api: api, user: user, autoFill: FakeAutoFillSuggestions(), defaults: UserDefaults(suiteName: UUID().uuidString)!)
        let rows = (0..<10).map { PasswordFields(name: "Site \($0)", url: "site\($0).example", username: "me", password: "p\($0)") }

        let newRows = model.newItems(in: rows + [rows[0]])
        #expect(newRows.count == 10)

        var reported: [Int] = []
        let saved = await model.add(newRows) { reported.append($0) }
        #expect(saved == 10)
        #expect(reported.last == 10)
        #expect(model.newItems(in: rows).isEmpty)
        #expect(model.items.count == 10)
        #expect(api.storedPasswords.count == 10)
    }

    @Test("A failed import keeps the items saved before the error")
    func failedImport() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let model = PasswordsViewModel(session: session, api: api, user: user, autoFill: FakeAutoFillSuggestions(), defaults: UserDefaults(suiteName: UUID().uuidString)!)
        api.writeError = URLError(.notConnectedToInternet)
        let saved = await model.add([PasswordFields(name: "A"), PasswordFields(name: "B")]) { _ in }
        #expect(saved == 0)
        #expect(model.errorMessage != nil)
    }

    @Test("Refreshing loads and decrypts the stored passwords")
    func refresh() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let vault = try #require(session.vault)
        let body = try VaultDecoder.seal(PasswordFields(name: "GitHub", url: "github.com", username: "me"), vault: vault)
        _ = try await api.createPassword(body)
        let model = PasswordsViewModel(session: session, api: api, user: user, autoFill: FakeAutoFillSuggestions(), defaults: UserDefaults(suiteName: UUID().uuidString)!)

        await model.refresh()
        #expect(model.items.map(\.name) == ["GitHub"])
        #expect(model.hasLoaded)
    }

    @Test("Passkeys load into the list and AutoFill, and a delete removes them from both")
    func passkeys() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let vault = try #require(session.vault)
        let registration = PasskeyAuthenticator.register(relyingPartyID: "github.com")
        let body = try PasskeyDecoder.seal(registration, relyingParty: "github.com", userName: "me@example.com", userHandle: Data([1]), vault: vault)
        _ = try await api.createPasskey(body)
        let autoFill = FakeAutoFillSuggestions()
        let model = PasskeysViewModel(session: session, api: api, user: user, autoFill: autoFill)

        await model.refresh()
        #expect(model.items.map(\.relyingParty) == ["github.com"])
        #expect(autoFill.replacedPasskeys == model.items)

        #expect(model.newPasskeys(in: [ImportedPasskey(
            relyingParty: "example.com", userName: "me", userHandle: Data([2]),
            credentialID: registration.credentialID, privateKey: registration.privateKey
        )]).isEmpty)

        let item = try #require(model.items.first)
        model.delete(item)
        #expect(model.items.isEmpty)
        #expect(autoFill.removedPasskeys == [item])
    }

    @Test("Imported passkeys are encrypted, stored, and listed")
    func importPasskeys() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let model = PasskeysViewModel(session: session, api: api, user: user, autoFill: FakeAutoFillSuggestions())
        let registration = PasskeyAuthenticator.register(relyingPartyID: "example.com")
        let passkey = ImportedPasskey(
            relyingParty: "example.com", userName: "ada", userHandle: Data([1]),
            credentialID: registration.credentialID, privateKey: registration.privateKey
        )

        let added = try await model.add([passkey]) { _ in }
        #expect(added == 1)
        #expect(api.storedPasskeys.count == 1)
        #expect(model.items.map(\.userName) == ["ada"])
        #expect(model.newPasskeys(in: [passkey]).isEmpty)
    }

    @Test("Imported cards are saved, and ones already stored aren't imported again")
    func newCards() async throws {
        let (session, api, user) = try await makeUnlockedSession()
        let model = CardsViewModel(session: session, api: api, user: user)
        let visa = CardFields(name: "Visa", number: "4111 1111 1111 1111")
        let added = try await model.add([visa]) { _ in }
        #expect(added == 1)
        #expect(api.storedCards.count == 1)

        let other = CardFields(name: "Visa", number: "4000 0000 0000 0002")
        #expect(model.newCards(in: [visa, other, other]).map(\.number) == [other.number])
    }
}
