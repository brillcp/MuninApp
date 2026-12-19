import Foundation
import Networking
import Synchronization

/// An object that holds the Sign in with Apple session and supplies its
/// access token as the bearer token for API requests.
///
/// Access tokens are short-lived. Call ``ensureFresh()`` before a request to
/// exchange a missing, expired, or nearly expired token for a new pair using
/// the stored refresh token. Tokens persist in a ``SessionStore``, the
/// Keychain by default.
///
/// The network services read ``token`` from their own actors, so the class is
/// `nonisolated` and `Sendable`, as `TokenProvidable` requires: the tokens and
/// the in-flight refresh are kept behind locks, and every other property is a
/// constant.
nonisolated final class AuthTokenProvider: TokenProvidable {
    /// The session's tokens.
    nonisolated fileprivate struct Tokens {
        /// The current access token (JWT).
        var access: String?
        /// The refresh token, which gets a new access token when it expires.
        var refresh: String?
        /// The date the access token expires.
        var expiresAt: Date?
    }

    /// The shared instance.
    static let shared = AuthTokenProvider()

    /// The tokens, behind a lock so any actor can read them.
    private let tokens: Mutex<Tokens>
    /// The store that keeps the tokens between launches.
    private let store: any SessionStore

    /// The interval before expiration at which the token refreshes, so an
    /// in-flight request doesn't race the expiration.
    private let refreshLeeway: TimeInterval = 30

    /// The in-flight refresh, shared by concurrent callers, behind a lock.
    ///
    /// The auth server rotates the refresh token on every exchange, so
    /// parallel refreshes would invalidate each other.
    private let inflightRefresh = Mutex<Task<Void, Error>?>(nil)

    /// The service that sends requests to the auth server.
    private let authService: Network.Service

    /// Creates a provider with the session saved in a store.
    ///
    /// - Parameter store: The store that keeps the tokens between launches.
    init(store: any SessionStore = KeychainSessionStore()) {
        self.store = store
        tokens = Mutex(Self.storedTokens(in: store))

        let server = ServerConfig(
            baseURL: APIConfig.authBaseURL,
            additionalHeaders: ["apikey": APIConfig.anonKey],
            tokenProvider: nil
        )
        authService = Network.Service(server: server, logger: nil)
    }
}

nonisolated extension AuthTokenProvider {
    /// The current access token, or `.missing` when signed out.
    var token: Result<String, TokenProvidableError> {
        guard let access = tokens.withLock({ $0.access }) else { return .failure(.missing) }
        return .success(access)
    }

    /// A Boolean value that indicates whether a refresh token is stored.
    var hasSession: Bool { tokens.withLock { $0.refresh != nil } }

    /// Replaces the cached access token (`TokenProvidable` requirement).
    func setToken(_ token: String) {
        tokens.withLock { $0.access = token }
    }

    /// Clears the session from memory and the store.
    func reset() {
        tokens.withLock { $0 = Tokens() }
        store.deleteTokens()
    }

    // MARK: - Session

    /// Exchanges an Apple identity token for a session and stores it.
    ///
    /// - Parameters:
    ///   - idToken: The identity token from Sign in with Apple.
    ///   - nonce: The raw nonce whose hash was sent with the request.
    /// - Returns: The new session.
    func signInWithApple(idToken: String, nonce: String) async throws -> AuthSession {
        let session: AuthSession = try await authService.request(
            AppleIDTokenRequest(idToken: idToken, nonce: nonce)
        )
        setSession(session)
        return session
    }

    /// Refreshes the access token if it's missing, expired, or about to expire.
    ///
    /// The app and the AutoFill extension share the session through the
    /// store. Because the auth server rotates the refresh token, this
    /// method rereads the store first, in case the other process already
    /// refreshed; using a stale refresh token would end the session.
    func ensureFresh() async throws {
        if isFresh { return }
        reloadFromStore()
        if isFresh { return }
        try await refreshShared()
    }
}

nonisolated private extension AuthTokenProvider {
    /// A Boolean value that indicates whether the cached access token remains
    /// valid for longer than `refreshLeeway`.
    var isFresh: Bool {
        let current = tokens.withLock { $0 }
        guard current.access != nil, let expiresAt = current.expiresAt else { return false }
        return expiresAt.timeIntervalSinceNow > refreshLeeway
    }

    /// Loads a session that the app or the AutoFill extension saved.
    func reloadFromStore() {
        let stored = Self.storedTokens(in: store)
        tokens.withLock { $0 = stored }
    }

    /// Returns the tokens saved in a store.
    static func storedTokens(in store: any SessionStore) -> Tokens {
        let access = store.loadAccessToken()
        return Tokens(access: access, refresh: store.loadRefreshToken(), expiresAt: access.flatMap(expiry(of:)))
    }

    /// Returns the expiration date from a token's `exp` claim.
    ///
    /// This method doesn't verify the token; the server does.
    static func expiry(of token: String) -> Date? {
        let parts = token.split(separator: ".")
        guard parts.count == 3 else { return nil }
        var base64 = parts[1].replacingOccurrences(of: "-", with: "+").replacingOccurrences(of: "_", with: "/")
        base64 += String(repeating: "=", count: (4 - base64.count % 4) % 4)
        struct Claims: Decodable { let exp: TimeInterval }
        guard let data = Data(base64Encoded: base64),
              let claims = try? JSONDecoder().decode(Claims.self, from: data) else { return nil }
        return Date(timeIntervalSince1970: claims.exp)
    }

    /// Caches a new session and saves its tokens to the store.
    func setSession(_ session: AuthSession) {
        let expiresAt = Self.expiry(of: session.accessToken)
            ?? Date().addingTimeInterval(TimeInterval(session.expiresIn))
        tokens.withLock {
            $0 = Tokens(access: session.accessToken, refresh: session.refreshToken, expiresAt: expiresAt)
        }
        store.saveTokens(access: session.accessToken, refresh: session.refreshToken)
    }

    /// Coalesces concurrent refresh attempts into a single task.
    func refreshShared() async throws {
        let task = inflightRefresh.withLock { current in
            if let current { return current }
            let task = Task { try await refreshTokenIfPossible() }
            current = task
            return task
        }
        defer { inflightRefresh.withLock { if $0 == task { $0 = nil } } }
        try await task.value
    }

    /// Exchanges the refresh token for a new session.
    ///
    /// If the auth server rejects the refresh token, the session is reset and
    /// `TokenProvidableError.missing` is thrown, which signs the user out.
    func refreshTokenIfPossible() async throws {
        guard let refreshToken = tokens.withLock({ $0.refresh }) else {
            throw TokenProvidableError.missing
        }
        do {
            let session: AuthSession = try await authService.request(
                RefreshTokenRequest(refreshToken: refreshToken)
            )
            setSession(session)
        } catch {
            if error.invalidatesAuthSession {
                reset()
                throw TokenProvidableError.missing
            }
            throw error
        }
    }
}
