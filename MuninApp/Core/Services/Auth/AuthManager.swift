import AuthenticationServices
import Foundation
import Observation

/// An object that manages Sign in with Apple and the resulting session.
///
/// The user's ID and email are kept in a ``SessionStore``; the session tokens
/// are managed by ``AuthTokenProvider``. Views observe ``isSignedIn``.
@Observable
final class AuthManager: UserSession {
    /// The raw nonce of the sign-in in progress, sent with the identity token.
    private var currentNonce: String?
    /// The API used to delete the account.
    private let api: any AccountAPI
    /// The AutoFill keyboard suggestions, removed on sign-out.
    private let autoFill: any AutoFillSuggestions
    /// The store that keeps the user's ID and email between launches.
    private let store: any SessionStore

    /// A Boolean value that indicates whether a session exists.
    private(set) var isSignedIn: Bool
    /// The signed-in user's email, as provided by Sign in with Apple.
    private(set) var email: String?
    /// The signed-in user's ID, which scopes their data on the server.
    private(set) var userID: String?
    /// A Boolean value that indicates whether the Apple identity token is being exchanged for a session.
    private(set) var isSigningIn = false
    /// The most recent sign-in error.
    private(set) var signInError: String?

    /// The provider that supplies and refreshes access tokens for server requests.
    let tokenProvider: AuthTokenProvider

    /// Creates an authentication manager, restoring the stored session and user.
    ///
    /// - Parameters:
    ///   - tokenProvider: The provider that stores and refreshes session tokens.
    ///   - api: The API used to delete the account.
    ///   - autoFill: The AutoFill keyboard suggestions, removed on sign-out.
    ///   - store: The store that keeps the user's ID and email.
    init(
        tokenProvider: AuthTokenProvider = .shared,
        api: any AccountAPI,
        autoFill: any AutoFillSuggestions = SystemAutoFillSuggestions(),
        store: any SessionStore = KeychainSessionStore()
    ) {
        self.tokenProvider = tokenProvider
        self.api = api
        self.autoFill = autoFill
        self.store = store
        isSignedIn = tokenProvider.hasSession
        email = store.loadEmail()
        userID = store.loadUserID()
    }
}

extension AuthManager {
    /// Configures a Sign in with Apple request.
    ///
    /// Apple receives the SHA-256 hash of a fresh nonce; the server later
    /// receives the raw nonce to verify the identity token.
    ///
    /// - Parameter request: The request to configure.
    func prepare(_ request: ASAuthorizationAppleIDRequest) {
        let nonce = Nonce.random()
        currentNonce = nonce
        request.requestedScopes = [.email]
        request.nonce = Nonce.sha256(nonce)
        signInError = nil
    }

    /// Completes Sign in with Apple by exchanging the identity token for a
    /// session and storing the user.
    ///
    /// Canceling isn't treated as an error.
    ///
    /// - Parameter result: The result of the authorization request.
    func complete(_ result: Result<ASAuthorization, any Error>) async {
        switch result {
        case .failure(let error):
            if (error as? ASAuthorizationError)?.code == .canceled { return }
            signInError = error.localizedDescription

        case .success(let authorization):
            guard APIConfig.isAnonKeyConfigured else {
                signInError = Localized("signIn.error.missingAnonKey")
                return
            }
            guard let credential = authorization.credential as? ASAuthorizationAppleIDCredential,
                  let tokenData = credential.identityToken,
                  let idToken = String(data: tokenData, encoding: .utf8),
                  let nonce = currentNonce else {
                signInError = Localized("signIn.error.noIdentityToken")
                return
            }

            isSigningIn = true
            defer { isSigningIn = false }
            do {
                let session = try await tokenProvider.signInWithApple(idToken: idToken, nonce: nonce)
                setUser(id: session.user?.id, email: session.user?.email ?? credential.email)
                isSignedIn = true
                signInError = nil
            } catch {
                signInError = Localized("signIn.error.failed", error.localizedDescription)
            }
        }
    }

    /// Signs out, deleting the session tokens, the stored user, and the AutoFill suggestions.
    func signOut() {
        autoFill.removeAll()
        tokenProvider.reset()
        setUser(id: nil, email: nil)
        isSignedIn = false
    }

    #if DEBUG
    /// Signs in as ``TestUser`` without Sign in with Apple, for the
    /// `-testUser` launch argument.
    func signInAsTestUser() {
        setUser(id: TestUser.id, email: TestUser.email)
        isSignedIn = true
        signInError = nil
    }
    #endif

    /// Deletes the account and all its data, then signs out.
    ///
    /// Deleting the account also revokes the Apple tokens.
    ///
    /// - Parameters:
    ///   - appleAuthorizationCode: A fresh Sign in with Apple authorization code.
    ///   - proof: The master password proof from the unlocked vault.
    func deleteAccount(appleAuthorizationCode: String, proof: String?) async throws {
        try await api.deleteAccount(appleAuthorizationCode: appleAuthorizationCode, proof: proof)
        signOut()
    }
}

private extension AuthManager {
    /// Stores the user's ID and email in memory and in the store; `nil` deletes them.
    func setUser(id: String?, email: String?) {
        userID = id
        self.email = email
        store.saveUser(id: id, email: email)
    }
}
