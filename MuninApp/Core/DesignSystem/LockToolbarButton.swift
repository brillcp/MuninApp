import SwiftUI

/// A toolbar button that locks the vault, like ⌘L, with a light haptic.
struct LockToolbarButton: View {
    /// A counter incremented on every tap to trigger the haptic.
    @State private var taps = 0

    /// The object that locks the vault.
    let vaultLock: any VaultLocking

    var body: some View {
        Button("lock.command", systemImage: DesignKit.Icon.lock, action: lock)
            .sensoryFeedback(.impact(weight: .light), trigger: taps)
    }
}

private extension LockToolbarButton {
    /// Locks the vault and triggers the haptic.
    func lock() {
        taps += 1
        vaultLock.lock()
    }
}
