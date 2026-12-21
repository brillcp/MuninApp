#if os(macOS)
import AppKit
import SwiftUI

/// The menu bar panel while the vault is locked.
///
/// Unlocks with Touch ID when this Mac offers biometric unlock; otherwise the
/// button opens the main window, where the master password is entered.
struct MenuBarLockedState: View {
    /// The vault session to unlock.
    @Environment(VaultSession.self) private var session
    /// The action that opens the main window.
    @Environment(\.openWindow) private var openWindow

    var body: some View {
        ContentUnavailableView {
            Label("lock.title", systemImage: DesignKit.Icon.lock)
        } description: {
            if let message = session.errorMessage {
                Text(message)
            }
        } actions: {
            if session.offersBiometricUnlock {
                PrimaryButton(
                    session.usesFaceID ? "settings.biometrics.face" : "settings.biometrics.touch",
                    systemImage: session.usesFaceID ? DesignKit.Icon.faceID : DesignKit.Icon.touchID,
                    isLoading: session.isWorking,
                    action: unlockWithBiometrics
                )
            } else {
                PrimaryButton("lock.unlock", action: openMainWindow)
            }
        }
        .frame(maxHeight: .infinity)
    }
}

private extension MenuBarLockedState {
    /// Unlocks with Touch ID or Face ID.
    func unlockWithBiometrics() {
        Task { await session.unlockWithBiometrics() }
    }

    /// Opens the main window, where the vault is unlocked with the master password.
    func openMainWindow() {
        openWindow(id: MyApp.mainWindowID)
        NSApp.activate()
    }
}

#endif
