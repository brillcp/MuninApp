import SwiftUI

/// An action that locks the vault.
///
/// The main view provides it in the environment while the vault is unlocked,
/// so ``LockToolbarButton`` and navigation titles can lock without knowing
/// about the vault session.
struct LockAction {
    /// The action that locks the vault.
    let lock: () -> Void

    /// Locks the vault.
    func callAsFunction() {
        lock()
    }
}

extension EnvironmentValues {
    /// The action that locks the vault, or `nil` while there's nothing to lock,
    /// such as before sign-in.
    @Entry var lockAction: LockAction?
}

/// A toolbar button that locks the vault, like ⌘L, with a light haptic.
struct LockToolbarButton: View {
    /// A counter incremented on every tap to trigger the haptic.
    @State private var taps = 0

    /// The action that locks the vault.
    let lockAction: LockAction

    var body: some View {
        Button("lock.command", systemImage: DesignKit.Icon.lock, action: lock)
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

private extension LockToolbarButton {
    /// Locks the vault and triggers the haptic.
    func lock() {
        taps += 1
        lockAction()
    }
}
