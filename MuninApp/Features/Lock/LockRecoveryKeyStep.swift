import SwiftUI

/// A step that accepts the recovery key so the user can set a new master
/// password.
///
/// On success, ``VaultSession`` moves to master password setup. The step is
/// only reachable from the forgot-password action, so the field is focused on
/// appear.
struct LockRecoveryKeyStep: View {
    /// The vault session to unlock.
    @Environment(VaultSession.self) private var session
    /// The app's layout. On iOS, the Cancel button spans the panel's width.
    @Environment(\.appLayout) private var appLayout
    /// The recovery key the user entered.
    @State private var recoveryKey = ""
    /// A Boolean value that indicates whether the recovery key field has focus.
    @FocusState private var isFieldFocused: Bool

    /// The action that returns to the previous step.
    let onCancel: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s24) {
            Text("lock.recovery.message")
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
            TextField("lock.recovery.placeholder", text: $recoveryKey, axis: .vertical)
                .focused($isFieldFocused)
                .task { isFieldFocused = true }
                .textFieldStyle(.roundedBorder)
                .font(.body.monospaced())
                .autocorrectionDisabled()
                .textInput(.verbatim)
                .environment(\.colorScheme, .light)

            PrimaryButton("lock.recovery.continue") { session.unlock(recoveryKey: recoveryKey) }
                .disabled(recoveryKey.isEmpty)
            PrimaryButton("global.cancel", style: .tertiary, action: onCancel)
                .frame(maxWidth: appLayout == .mac ? nil : .infinity)
        }
    }
}
