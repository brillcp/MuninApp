#if os(macOS)
import AppKit
import AuthenticationServices

/// The macOS app delegate, which receives credential exchanges from other
/// apps, such as Apple Passwords.
final class AppDelegate: NSObject, NSApplicationDelegate {
    /// Accepts credential exchange activities.
    func application(_ application: NSApplication, willContinueUserActivityWithType userActivityType: String) -> Bool {
        userActivityType == ASCredentialExchangeActivity
    }

    /// Keeps the token of a credential exchange until the vault unlocks.
    func application(
        _ application: NSApplication,
        continue userActivity: NSUserActivity,
        restorationHandler: @escaping ([any NSUserActivityRestoring]) -> Void
    ) -> Bool {
        guard userActivity.activityType == ASCredentialExchangeActivity else { return false }
        CredentialExchangeInbox.shared.receive(userActivity)
        return true
    }
}
#endif
