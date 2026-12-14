import Foundation
@testable import MuninApp
import Testing

@Suite("Auth manager")
struct AuthManagerTests {
    /// Returns a manager over a store that holds a signed-in session.
    private func makeSignedIn() -> (AuthManager, FakeSessionStore, FakeAutoFillSuggestions) {
        let store = FakeSessionStore(userID: "user-1", email: "a@example.com", refresh: "refresh-token")
        let autoFill = FakeAutoFillSuggestions()
        let auth = AuthManager(tokenProvider: AuthTokenProvider(store: store), api: FakeMuninAPI(), autoFill: autoFill, store: store)
        return (auth, store, autoFill)
    }

    @Test("Restores the stored session and user")
    func restores() {
        let (auth, _, _) = makeSignedIn()

        #expect(auth.isSignedIn)
        #expect(auth.userID == "user-1")
        #expect(auth.email == "a@example.com")
    }

    @Test("Starts signed out without a stored session")
    func signedOut() {
        let store = FakeSessionStore()
        let auth = AuthManager(tokenProvider: AuthTokenProvider(store: store), api: FakeMuninAPI(), autoFill: FakeAutoFillSuggestions(), store: store)

        #expect(!auth.isSignedIn)
        #expect(auth.userID == nil)
    }

    @Test("Signing out deletes the tokens, the user, and the AutoFill suggestions")
    func signOut() {
        let (auth, store, autoFill) = makeSignedIn()

        auth.signOut()

        #expect(!auth.isSignedIn)
        #expect(auth.userID == nil)
        #expect(store.loadRefreshToken() == nil)
        #expect(store.loadUserID() == nil)
        #expect(store.loadEmail() == nil)
        #expect(autoFill.removeAllCount == 1)
    }

    @Test("Deleting the account signs out")
    func deleteAccount() async throws {
        let (auth, store, _) = makeSignedIn()

        try await auth.deleteAccount(appleAuthorizationCode: "code", proof: "proof")

        #expect(!auth.isSignedIn)
        #expect(store.loadUserID() == nil)
    }
}
