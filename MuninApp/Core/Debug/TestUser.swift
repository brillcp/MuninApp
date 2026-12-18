#if DEBUG
import Foundation

/// A test user for trying onboarding, the gate, and the paywall in the
/// simulator, where Sign in with Apple isn't available.
///
/// The `-testUser` launch argument, off by default in the scheme, turns it
/// on in Debug builds:
/// - The app starts as a first launch: signed out, with no vault on the
///   device, and with the welcome sheet.
/// - Sign in with Apple becomes a button that signs in as this user.
/// - The server is replaced by ``TestMuninAPI``, held in memory, so nothing
///   reaches the real server and everything is gone after quitting.
enum TestUser {
    /// A Boolean value that indicates whether the `-testUser` launch argument is set.
    static let isEnabled = ProcessInfo.processInfo.arguments.contains("-testUser")
    /// The user's ID: a UUID, so purchases can carry it as their app account token.
    static let id = "00000000-0000-4000-8000-000000000001"
    /// The user's email, the same as in the demo vault used for App Store
    /// screenshots, since the lock screen shows it.
    static let email = "alex.morgan@example.com"

    /// Clears what earlier runs left on this device, so the app starts as a
    /// first launch: every Keychain item, such as the session, a vault created
    /// before sign-in, and biometric copies of vault keys, and the welcome
    /// sheet's flag.
    static func resetDevice() {
        AuthTokenProvider.shared.reset()
        KeychainService.deleteAll()
        UserDefaults.standard.removeObject(forKey: "munin.welcome.seen")
    }
}
#endif
