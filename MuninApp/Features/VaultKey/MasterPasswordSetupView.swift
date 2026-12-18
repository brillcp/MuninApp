import SwiftUI

/// A view for choosing a master password, during first setup or after unlocking with the recovery key.
///
/// The password must meet ``MasterPasswordPolicy``, whose requirements are
/// listed below the fields: grey until met, then green with a filled
/// checkmark. Once the password meets them, the list also shows whether the
/// confirmation matches. The password field has focus when the view appears,
/// and the list's rows and any error animate in and out. Save sits at the
/// bottom, full width.
struct MasterPasswordSetupView: View {
    /// The vault session that sets the master password.
    @Environment(VaultSession.self) private var session

    /// The new master password.
    @State private var password = ""
    /// The confirmation of the new master password.
    @State private var confirmation = ""
    /// A Boolean value that indicates whether the password field has focus.
    @FocusState private var isPasswordFocused: Bool

    var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
                Text(session.isResettingMasterPassword ? "masterPassword.reset.title" : "masterPassword.create.title")
                    .font(.title2.weight(.semibold))
                Text("masterPassword.create.message")
                    .foregroundStyle(.secondary)

                VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                    SecureField("masterPassword.field", text: $password)
                        .textInput(.newPassword)
                        .focused($isPasswordFocused)
                        .accessibilityIdentifier("masterPassword.field")
                    SecureField("masterPassword.confirm", text: $confirmation)
                        .textInput(.newPassword)
                        .onSubmit(save)
                        .accessibilityIdentifier("masterPassword.confirm")
                }
                .textFieldStyle(.roundedBorder)

                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s8) {
                    ForEach(MasterPasswordPolicy.Requirement.allCases) { requirement in
                        RequirementRow(title: requirement.title, isMet: requirement.isMet(by: password))
                    }
                    if MasterPasswordPolicy.accepts(password) {
                        RequirementRow(title: "masterPassword.rule.match", isMet: passwordsMatch)
                            .transition(.opacity.combined(with: .move(edge: .top)))
                    }
                }

                if let error = session.errorMessage {
                    Text(error)
                        .font(.footnote)
                        .foregroundStyle(.red)
                }
            }
            .frame(maxWidth: 420)
            .padding(DesignKit.Spacing.Primitive.s32)
            .frame(maxWidth: .infinity)
            .animation(DesignKit.Motion.quickBouncy, value: MasterPasswordPolicy.accepts(password))
            .animation(DesignKit.Motion.quickBouncy, value: session.errorMessage)
        }
        .scrollDismissesKeyboard(.interactively)
        .accessibilityIdentifier("masterPassword.form")
        .onAppear(perform: focusPassword)
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                PrimaryButton("global.save", isLoading: session.isWorking, action: save)
                    .disabled(!isValid || session.isWorking)
                if session.isResettingMasterPassword {
                    PrimaryButton("global.cancel", style: .tertiary, action: session.cancelReset)
                }
            }
            .buttonSizing(.flexible)
            .frame(maxWidth: 420)
            .padding(DesignKit.Spacing.Primitive.s24)
        }
    }
}

private extension MasterPasswordSetupView {
    /// A Boolean value that indicates whether the password meets
    /// ``MasterPasswordPolicy`` and matches its confirmation.
    var isValid: Bool {
        MasterPasswordPolicy.accepts(password) && passwordsMatch
    }

    /// A Boolean value that indicates whether the confirmation is filled in
    /// and matches the password.
    var passwordsMatch: Bool {
        !confirmation.isEmpty && password == confirmation
    }

    /// Focuses the password field.
    func focusPassword() {
        isPasswordFocused = true
    }

    /// Sets the master password and unlocks the vault.
    func save() {
        guard isValid else { return }
        Task { await session.setMasterPassword(password) }
    }
}

/// A master password requirement in the list below the fields: grey with an
/// empty checkmark until it's met, then green with a filled one.
private struct RequirementRow: View {
    /// The requirement, such as "At least 10 characters".
    let title: LocalizedStringKey
    /// A Boolean value that indicates whether the password meets the requirement.
    let isMet: Bool

    var body: some View {
        Label {
            Text(title)
        } icon: {
            Image(systemName: isMet ? DesignKit.Icon.requirementMet : DesignKit.Icon.requirementUnmet)
                .contentTransition(.symbolEffect(.replace))
        }
        .font(.footnote)
        .foregroundStyle(isMet ? AnyShapeStyle(.green) : AnyShapeStyle(.secondary))
        .animation(DesignKit.Motion.quickBouncy, value: isMet)
        .labelIconToTitleSpacing(DesignKit.Spacing.Primitive.s4)
    }
}
