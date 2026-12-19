import Foundation

/// The server addresses and public keys the app uses.
///
/// The values come from the build settings in `Config/Base.xcconfig` and reach
/// the app through the `Info.plist` keys `MuninAPIHost`, `SupabaseHost`, and `SupabasePublishableKey`.
/// They're constants, so any actor can read them, such as ``AuthTokenProvider``.
nonisolated enum APIConfig {
    /// The base URL of the Munin API.
    ///
    /// A local server, such as `localhost:8080` in Debug builds, is reached
    /// over plain HTTP; every other host over HTTPS.
    static let apiBaseURL: URL = {
        let host = infoValue("MuninAPIHost")
        let scheme = host.hasPrefix("localhost") ? "http" : "https"
        return URL(string: "\(scheme)://\(host)/v1")!
    }()
    /// The URL of the authentication project.
    static let authProjectURL = "https://\(infoValue("SupabaseHost"))"
    /// The base URL for authentication, used to exchange Apple identity tokens
    /// and refresh sessions.
    static let authBaseURL = URL(string: "\(authProjectURL)/auth/v1")!
    /// The authentication project's publishable key.
    ///
    /// This key is public by design: it identifies the project and grants no
    /// access by itself.
    static let anonKey = infoValue("SupabasePublishableKey")

    /// A Boolean value that indicates whether ``anonKey`` holds a real key
    /// rather than an empty value or a placeholder.
    static var isAnonKeyConfigured: Bool { !anonKey.isEmpty && !anonKey.hasPrefix("PASTE_") }
}

nonisolated private extension APIConfig {
    /// Returns the string for an `Info.plist` key, or an empty string if the key is missing.
    static func infoValue(_ key: String) -> String {
        Bundle.main.object(forInfoDictionaryKey: key) as? String ?? ""
    }
}
