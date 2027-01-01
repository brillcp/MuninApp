import SwiftUI

/// A view that shows the app behind the lock screen: master password setup
/// when the signed-in user needs one, and otherwise the main view.
///
/// The main view shows while the vault is unlocked, and also before sign-in,
/// when a vault created on this device waits to be saved. It keeps its place
/// while that vault is saved after sign-in, so a sheet open over it, such as
/// the gate's, stays open.
struct VaultContent: View {
    /// The vault session, whose state decides what shows.
    @Environment(VaultSession.self) private var session

    /// A pending two-factor setup link, passed to the main view.
    @Binding var pendingCodeLink: URL?
    /// The token of a pending credential exchange, passed to the main view.
    @Binding var pendingImportToken: UUID?

    var body: some View {
        @Bindable var session = session
        if session.state == .needsMasterPassword {
            MasterPasswordSetupView()
        } else {
            MainView(pendingCodeLink: $pendingCodeLink, pendingImportToken: $pendingImportToken)
                .sheet(item: $session.newRecoveryKey) { item in
                    RecoveryKeyView(recoveryKey: item.key)
                }
        }
    }
}
