import SwiftUI

/// A step that unlocks with the master password, with options to use
/// biometrics or the recovery key.
///
/// On macOS, iPhone, and iPad in a narrow window, Forgot Password is an icon
/// beside the field. In a wide iPad window, it's a text button at the
/// trailing end of the button row.
///
/// While unlocking, a spinner replaces the Unlock button's title on iOS, and
/// sits to the right of the buttons on macOS.
struct LockMasterPasswordStep: View {
    /// The app's layout, which decides where Forgot Password and the spinner
    /// sit.
    @Environment(\.appLayout) private var appLayout
    /// A Boolean value that indicates whether the step is enabled; the lock
    /// panel disables it while it works, such as while the vault is checked at
    /// launch.
    @Environment(\.isEnabled) private var isEnabled
    /// The vault session to unlock.
    @Environment(VaultSession.self) private var session
    /// The object that downloads the password list while unlocking.
    @Environment(\.unlockPrefetcher) private var prefetcher
    /// The entered master password, cleared on submit.
    @State private var password = ""
    /// A Boolean value that indicates whether the password field has focus.
    @FocusState private var isFieldFocused: Bool

    /// The action that switches to biometric unlock, or `nil` to hide the button.
    let onUseBiometrics: (() -> Void)?
    /// The action that switches to the recovery key step.
    let onForgotPassword: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s24) {
            HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                SecureField("lock.masterPassword.placeholder", text: $password)
                    .focused($isFieldFocused)
                    .task(id: isEnabled, focusField)
                    .textFieldStyle(.roundedBorder)
                    .textInput(.password)
                    .onSubmit(unlock)
                    .environment(\.colorScheme, .light)
                    .accessibilityIdentifier("lock.masterPassword")

                if usesForgotPasswordIcon {
                    PrimaryButton(systemImage: DesignKit.Icon.forgotPassword, style: .clear, action: onForgotPassword)
                        .accessibilityLabel(Text("lock.forgotMasterPassword"))
                }
            }

            HStack {
                HStack {
                    PrimaryButton("lock.unlock", isLoading: showsButtonSpinner, action: unlock)
                        .disabled(password.isEmpty)

                    if let onUseBiometrics {
                        PrimaryButton(
                            systemImage: session.usesFaceID ? DesignKit.Icon.faceID : DesignKit.Icon.touchID,
                            style: .secondary,
                            action: onUseBiometrics
                        )
                        .buttonSizing(.fitted)
                    }
                }
                .lockSpinner(isShown: isUnlocking && !showsButtonSpinner)

                if !usesForgotPasswordIcon {
                    Spacer()
                    PrimaryButton("lock.forgotMasterPassword", style: .tertiary, action: onForgotPassword)
                }
            }
            .animation(DesignKit.Motion.linear, value: isUnlocking)
        }
    }
}

private extension LockMasterPasswordStep {
    /// A Boolean value that indicates whether Forgot Password is an icon
    /// beside the field: on macOS, iPhone, and iPad in a narrow window.
    var usesForgotPasswordIcon: Bool {
        appLayout != .regular
    }

    /// Focuses the field when the step appears, and again once it's enabled.
    func focusField() {
        guard isEnabled else { return }
        isFieldFocused = true
    }

    /// A Boolean value that indicates whether an unlock or vault check is in progress.
    var isUnlocking: Bool {
        session.isWorking || session.state == .checking
    }

    /// A Boolean value that indicates whether the Unlock button shows its own
    /// spinner: on iOS while unlocking. On macOS, the spinner sits to the
    /// right of the buttons instead.
    var showsButtonSpinner: Bool {
        isUnlocking && appLayout != .mac
    }

    /// Clears the field and unlocks with the entered password.
    func unlock() {
        guard !password.isEmpty else { return }
        let entered = password
        password = ""
        Task { await session.unlock(masterPassword: entered, prefetchingInto: prefetcher) }
    }
}
