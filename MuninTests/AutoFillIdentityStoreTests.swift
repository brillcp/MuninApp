import Foundation
@testable import MuninApp
import Testing

@Suite("AutoFillIdentityStore")
struct AutoFillIdentityStoreTests {
    let system = FakeCredentialIdentityStore()
    let password = PasswordItem(
        id: UUID(), name: "GitHub", url: "github.com", username: "me",
        encryptedPassword: "", encryptedNote: "", lastUpdated: .now
    )
    let passkey = PasskeyItem(
        id: UUID(), relyingParty: "example.com", userName: "ada", userHandle: Data([1]),
        credentialID: Data([2]), encryptedPrivateKey: "", created: .now, lastUsed: .now
    )

    @Test("Only adds suggestions until both kinds have loaded")
    func addsBeforeBothLoad() async {
        let store = AutoFillIdentityStore(store: system)
        store.replaceAll(with: [password])
        await store.settle()
        #expect(system.changes == [.save([password.id.uuidString])])
    }

    @Test("Replaces everything with passwords and passkeys once both have loaded")
    func replacesWithBoth() async {
        let store = AutoFillIdentityStore(store: system)
        store.replaceAll(with: [password])
        store.replaceAll(with: [passkey])
        await store.settle()
        #expect(system.changes.last == .replace([password.id.uuidString, passkey.id.uuidString].sorted()))
    }

    @Test("A deleted passkey stays out of later replaces")
    func removedPasskeyStaysOut() async {
        let store = AutoFillIdentityStore(store: system)
        store.replaceAll(with: [password])
        store.replaceAll(with: [passkey])
        store.remove([passkey])
        store.replaceAll(with: [password])
        await store.settle()
        #expect(system.changes.suffix(2) == [.remove([passkey.id.uuidString]), .replace([password.id.uuidString])])
    }

    @Test("Sign-out clears everything, so the next load only adds again")
    func removeAllForgets() async {
        let store = AutoFillIdentityStore(store: system)
        store.replaceAll(with: [password])
        store.replaceAll(with: [passkey])
        store.removeAll()
        store.replaceAll(with: [password])
        await store.settle()
        #expect(system.changes.suffix(2) == [.removeAll, .save([password.id.uuidString])])
    }

    @Test("Changes nothing while the app isn't an enabled provider, except removing everything")
    func disabledProvider() async {
        system.isProviderEnabled = false
        let store = AutoFillIdentityStore(store: system)
        store.replaceAll(with: [password])
        store.removeAll()
        await store.settle()
        #expect(system.changes == [.removeAll])
    }
}
