import SwiftUI

/// The AutoFill extension's interface for choosing a password, passkey or 2FA code.
///
/// The user unlocks with Face ID, Touch ID, or the master password, then picks
/// an item. The site's passkeys and suggestions for the site come first; the
/// rest are searchable. When a site asks for a new passkey, it's created right
/// after unlocking.
struct AutoFillView: View {
    /// The app's accent color, defined in code because the extension has no asset catalog.
    private static let accent = Color(red: 0x38 / 255, green: 0x86 / 255, blue: 0x59 / 255)

    /// The model that holds the request's state, data, and actions.
    @Bindable var model: AutoFillModel

    var body: some View {
        NavigationStack {
            content
                .navigationTitle("autofill.title")
                #if os(iOS)
                .navigationBarTitleDisplayMode(.inline)
                #endif
                .toolbar {
                    ToolbarItem(placement: .cancellationAction) {
                        Button(role: .cancel, action: model.cancel)
                            .tint(.primary)
                    }
                }
        }
        .tint(Self.accent)
        .task(model.unlockWithBiometrics)
        .scrollEdgeEffectStyle(.soft, for: .top)
    }
}

private extension AutoFillView {
    /// The content for the current state: the unlock prompt, a progress indicator, the list, or an error.
    @ViewBuilder
    var content: some View {
        switch model.state {
        case .locked:
            unlockPrompt
        case .working:
            spinner
        case .ready:
            switch model.mode {
            case .passwords, .passwordsAndPasskeys: passwordList
            case .oneTimeCodes: codeList
            case .passkeyRegistration: spinner
            }
        case .unavailable(let message):
            ContentUnavailableView {
                Label("autofill.unavailable", systemImage: DesignKit.Icon.locked)
            } description: {
                Text(message)
            }
        }
    }

    /// A progress indicator while unlocking, loading or creating a passkey.
    var spinner: some View {
        AccentSpinner(size: DesignKit.Spacing.Primitive.s24, color: Self.accent)
            .frame(maxWidth: .infinity, maxHeight: .infinity)
    }

    /// The unlock prompt: the master password, and Face ID or Touch ID when
    /// this device has a biometric copy of the key.
    var unlockPrompt: some View {
        ContentUnavailableView {
            Label("autofill.locked", systemImage: DesignKit.Icon.locked)
        } description: {
            if let message = model.errorMessage {
                Text(message)
            }
        } actions: {
            VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                SecureField("lock.masterPassword.placeholder", text: $model.masterPassword)
                    .textContentType(.password)
                    .textFieldStyle(.roundedBorder)
                    .onSubmit(unlockWithMasterPassword)
                Button("lock.unlock", action: unlockWithMasterPassword)
                    .buttonStyle(.glassProminent)
                    .disabled(model.masterPassword.isEmpty)
                if model.offersBiometrics {
                    Button(Self.usesFaceID ? "settings.biometrics.face" : "settings.biometrics.touch",
                           systemImage: Self.usesFaceID ? DesignKit.Icon.faceID : DesignKit.Icon.touchID,
                           action: unlockWithBiometrics)
                        .buttonStyle(.glass)
                }
            }
            .frame(maxWidth: 320)
        }
    }

    /// The password list, with the site's passkeys and suggestions for the site first.
    var passwordList: some View {
        List {
            if model.searchText.isEmpty, !model.passkeys.isEmpty {
                Section("autofill.passkeys") {
                    ForEach(model.passkeys) { item in
                        AutoFillPasskeyRow(item: item) { choose(item) }
                    }
                }
            }
            if model.searchText.isEmpty, !model.suggestedPasswords.isEmpty {
                Section("autofill.suggested") {
                    ForEach(model.suggestedPasswords) { item in
                        AutoFillPasswordRow(item: item) { model.choose(item) }
                    }
                }
            }
            Section("autofill.allPasswords") {
                ForEach(model.allPasswords) { item in
                    AutoFillPasswordRow(item: item) { model.choose(item) }
                }
            }
        }
        .searchable(text: $model.searchText, prompt: "autofill.search")
        .overlay {
            if model.allPasswords.isEmpty {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
    }

    /// The 2FA code list, with suggestions for the site first.
    var codeList: some View {
        TimelineView(.periodic(from: .now, by: 1)) { context in
            List {
                if model.searchText.isEmpty, !model.suggestedCodes.isEmpty {
                    Section("autofill.suggested") {
                        ForEach(model.suggestedCodes) { item in
                            AutoFillCodeRow(account: item.account, date: context.date) { model.choose(item) }
                        }
                    }
                }
                Section("autofill.allCodes") {
                    ForEach(model.allCodes) { item in
                        AutoFillCodeRow(account: item.account, date: context.date) { model.choose(item) }
                    }
                }
            }
        }
        .searchable(text: $model.searchText, prompt: "autofill.search")
        .overlay {
            if model.allCodes.isEmpty {
                ContentUnavailableView.search(text: model.searchText)
            }
        }
    }

    /// A Boolean value that indicates whether this device uses Face ID rather than Touch ID.
    static var usesFaceID: Bool { Biometry.current().usesFaceID }

    /// Signs in with the chosen passkey.
    func choose(_ item: PasskeyItem) {
        Task { await model.choose(item) }
    }

    /// Retries Face ID or Touch ID.
    func unlockWithBiometrics() {
        Task { await model.unlockWithBiometrics() }
    }

    /// Unlocks with the typed master password.
    func unlockWithMasterPassword() {
        Task { await model.unlockWithMasterPassword() }
    }
}
