import SwiftUI

/// The welcome sheet shown on first launch, before sign-in.
///
/// It shows the app icon and what Munin does. Get Started creates the vault on
/// this device: the user chooses a master password, then saves the recovery
/// key, and the sheet closes into the app. I Already Have a Vault closes the
/// sheet, so the lock screen behind it offers Sign in with Apple. The sheet
/// can't be swiped away.
struct WelcomeView: View {
    /// The vault session, which creates the vault and provides its recovery key.
    @Environment(VaultSession.self) private var session
    /// The action that closes the sheet.
    @Environment(\.dismiss) private var dismiss
    /// A Boolean value that indicates whether the master password step is shown.
    @State private var isCreatingVault = false

    var body: some View {
        Group {
            if let recoveryKey = session.pendingRecoveryKey {
                RecoveryKeyView(recoveryKey: recoveryKey.key)
            } else {
                NavigationStack {
                    intro
                        .navigationDestination(isPresented: $isCreatingVault) {
                            MasterPasswordSetupView()
                        }
                }
                .frameOnMac(minWidth: 460, minHeight: 600)
            }
        }
        .interactiveDismissDisabled()
    }
}

private extension WelcomeView {
    /// The app icon, the features, and the two buttons.
    var intro: some View {
        ScrollView {
            VStack(spacing: DesignKit.Spacing.Primitive.s40) {
                VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                    AppIcon(size: 96)
                    Text("welcome.title")
                        .font(.largeTitle.weight(.bold))
                        .multilineTextAlignment(.center)
                }
                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s24) {
                    WelcomeFeature(systemImage: DesignKit.Icon.passwords, title: "welcome.passwords.title", subtitle: "welcome.passwords.subtitle")
                    WelcomeFeature(systemImage: DesignKit.Icon.twoFactor, title: "welcome.codes.title", subtitle: "welcome.codes.subtitle")
                    WelcomeFeature(systemImage: DesignKit.Icon.cards, title: "welcome.cards.title", subtitle: "welcome.cards.subtitle")
                    WelcomeFeature(systemImage: DesignKit.Icon.locked, title: "welcome.encrypted.title", subtitle: "welcome.encrypted.subtitle")
                }
            }
            .frame(maxWidth: 460)
            .padding(.horizontal, DesignKit.Spacing.Primitive.s32)
            .padding(.top, DesignKit.Spacing.Primitive.s48)
            .frame(maxWidth: .infinity)
        }
        .safeAreaBar(edge: .bottom) {
            VStack(spacing: DesignKit.Spacing.Primitive.s12) {
                PrimaryButton("welcome.getStarted", action: startCreatingVault)
                    .accessibilityIdentifier("welcome.getStarted")
                PrimaryButton("welcome.haveVault", style: .tertiary, action: dismiss.callAsFunction)
            }
            .buttonSizing(.flexible)
            .frame(maxWidth: 460)
            .padding(DesignKit.Spacing.Primitive.s24)
        }
    }

    /// Shows the master password step.
    func startCreatingVault() {
        isCreatingVault = true
    }
}

/// A row on the welcome sheet: a feature's icon, title, and subtitle.
private struct WelcomeFeature: View {
    /// The SF Symbol name.
    let systemImage: String
    /// The feature's name.
    let title: LocalizedStringKey
    /// What the feature does.
    let subtitle: LocalizedStringKey

    var body: some View {
        HStack(alignment: .top, spacing: DesignKit.Spacing.Primitive.s16) {
            Image(systemName: systemImage)
                .font(.title)
                .foregroundStyle(.tint)
                .frame(width: DesignKit.Spacing.Primitive.s44)
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s2) {
                Text(title)
                    .font(.headline)
                Text(subtitle)
                    .foregroundStyle(.secondary)
            }
        }
    }
}
