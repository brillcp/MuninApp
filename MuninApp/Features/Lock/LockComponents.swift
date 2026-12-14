import AuthenticationServices
import SwiftUI

// Components shared by the lock screen layouts.

/// A view that shows the app's icon, name, and tagline on the lock screen.
struct LockLogo: View {
    var body: some View {
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s16) {
            AppIcon(size: DesignKit.Spacing.Primitive.s64)
            Text("main.window.title")
                .font(.title2.weight(.semibold))
                .foregroundStyle(.primary)
            Text("subscription.message")
                .font(.title3)
                .foregroundStyle(.secondary)
        }
    }
}

/// The steps the lock screen's card can show.
///
/// Each step has its own view. ``LockPanel`` switches between them.
enum LockStep: Hashable {
    /// Sign in with Apple, shown while signed out.
    case signIn
    /// Unlock with Face ID or Touch ID.
    case biometrics
    /// Unlock with the master password.
    case masterPassword
    /// Reset a forgotten master password with the recovery key.
    case recoveryKey

    /// The card's title for this step.
    var title: LocalizedStringKey? {
        switch self {
        case .signIn:         "lock.step.signIn"
        case .biometrics:     "lock.title"
        case .masterPassword: "lock.step.masterPassword"
        case .recoveryKey:    "lock.step.recoveryKey"
        }
    }
}

/// A view that shows the lock screen's card: the title, the current step, and
/// any error.
///
/// Step changes animate, including the size of the glass card on iPhone. When
/// the vault can't be opened, for example because the server is unreachable,
/// an alert offers to try again or sign out. The card is disabled while work
/// is in progress. After Sign in with Apple, biometric unlock starts
/// automatically once the vault is ready.
///
/// While a step unlocks, the card can show a spinner to the right of the
/// step's buttons, marked with ``SwiftUI/View/lockSpinner(isShown:)``. It's
/// drawn over the card, so it keeps the accent color while the card is disabled.
struct LockPanel: View {
    /// The sign-in state, which decides the first step and provides the email
    /// shown on the switch account button.
    @Environment(AuthManager.self) private var auth
    /// The vault session that the steps unlock.
    @Environment(VaultSession.self) private var session
    /// The object that downloads the password list while unlocking.
    @Environment(\.unlockPrefetcher) private var prefetcher
    /// The app's layout. On iOS, the account button and the error span the
    /// panel's width.
    @Environment(\.appLayout) private var appLayout
    /// The step the user chose, or `nil` to show the default step.
    @State private var chosenStep: LockStep?
    /// A Boolean value that indicates whether to start biometric unlock once the
    /// vault is ready, set after Sign in with Apple.
    @State private var unlocksAfterSignIn = false

    /// A Boolean value that indicates whether the panel sits on a padded glass
    /// card, as on iPhone.
    let isOnGlass: Bool

    /// Creates the panel.
    ///
    /// - Parameter isOnGlass: Whether the panel sits on a padded glass card,
    ///   as on iPhone.
    init(isOnGlass: Bool = false) {
        self.isOnGlass = isOnGlass
    }

    var body: some View {
        @Bindable var session = session
        VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s32) {
            if let title = step.title {
                Text(title).font(.title2.weight(.semibold))
            }

            stepView.transition(.blurReplace)

            if auth.isSignedIn {
                if step == .biometrics || step == .masterPassword, let email = auth.email {
                    PrimaryButton(LocalizedKey("lock.switchAccount", email), style: .tertiary, action: switchAccount)
                        .lineLimit(1)
                        .truncationMode(.middle)
                        .buttonSizing(appLayout == .mac ? .automatic : .fitted)
                        .frame(maxWidth: appLayout == .mac ? nil : .infinity)
                }
            }

            if let errorMessage {
                Text(errorMessage)
                    .font(.footnote)
                    .foregroundStyle(.red)
                    .frame(maxWidth: appLayout == .mac ? nil : .infinity)
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .modifier(LockPanelGlass(isEnabled: isOnGlass))
        .disabled(isWorking)
        .overlayPreferenceValue(LockSpinnerAnchorKey.self, unlockSpinner)
        .animation(DesignKit.Motion.bouncy, value: step)
        .animation(DesignKit.Motion.bouncy, value: errorMessage)
        .onChange(of: auth.userID) { chosenStep = nil }
        .onChange(of: auth.isSigningIn) { wasSigningIn, isSigningIn in
            guard wasSigningIn, !isSigningIn, auth.isSignedIn, auth.signInError == nil else { return }
            chosenStep = nil
            unlocksAfterSignIn = true
            startUnlockIfReady()
        }
        .onChange(of: session.state) { startUnlockIfReady() }
        .alert("errors.openVault.title", item: $session.failureMessage) { _ in
            Button("global.tryAgain") { Task { await session.prepare() } }
            Button("account.signOut", role: .destructive, action: auth.signOut)
        } message: { message in
            Text(message)
        }
    }
}

private extension LockPanel {
    /// The spinner to the right of the buttons that a step marked with
    /// ``SwiftUI/View/lockSpinner(isShown:)``, if any.
    func unlockSpinner(_ anchor: Anchor<CGRect>?) -> some View {
        GeometryReader { proxy in
            if let anchor {
                let buttons = proxy[anchor]
                AccentSpinner(size: DesignKit.Spacing.Primitive.s16)
                    .position(
                        x: buttons.maxX + DesignKit.Spacing.Primitive.s12 + DesignKit.Spacing.Primitive.s8,
                        y: buttons.midY
                    )
            }
        }
        .allowsHitTesting(false)
    }

    /// Goes to Sign in with Apple, to sign in with another Apple Account.
    ///
    /// The button shows the current email, truncated in the middle when it's
    /// long, and is centered on iOS.
    func switchAccount() {
        go(to: .signIn)
    }

    /// The step to show.
    ///
    /// Sign-in while signed out; otherwise the user's choice, then biometrics
    /// when available, then the master password.
    var step: LockStep {
        guard auth.isSignedIn else { return .signIn }
        if let chosenStep { return chosenStep }
        return session.offersBiometricUnlock ? .biometrics : .masterPassword
    }

    /// The current step's view.
    @ViewBuilder
    var stepView: some View {
        switch step {
        case .signIn:
            LockSignInStep(onCancel: auth.isSignedIn ? { go(to: nil) } : nil)
        case .biometrics:
            LockBiometricsStep { go(to: .masterPassword) }
        case .masterPassword:
            LockMasterPasswordStep(
                onUseBiometrics: session.offersBiometricUnlock ? { go(to: .biometrics) } : nil,
                onForgotPassword: { go(to: .recoveryKey) }
            )
        case .recoveryKey:
            LockRecoveryKeyStep { go(to: .masterPassword) }
        }
    }

    /// A Boolean value that indicates whether sign-in, unlock, or the vault check
    /// after sign-in is in progress.
    var isWorking: Bool {
        auth.isSigningIn || session.isWorking || (auth.isSignedIn && session.state == .checking)
    }

    /// The sign-in error on the sign-in step; otherwise, the session's error.
    var errorMessage: String? {
        step == .signIn ? auth.signInError : session.errorMessage
    }

    /// Starts biometric unlock after sign-in, once the vault is locked and ready.
    func startUnlockIfReady() {
        guard unlocksAfterSignIn, session.state == .locked else { return }
        unlocksAfterSignIn = false
        if session.offersBiometricUnlock {
            Task { await session.unlockWithBiometrics(prefetchingInto: prefetcher) }
        }
    }

    /// Shows the given step and clears any error.
    ///
    /// - Parameter step: The step to show, or `nil` for the default step.
    func go(to step: LockStep?) {
        session.clearError()
        chosenStep = step
    }
}

/// Pads the lock panel and places it on a glass card, when enabled.
///
/// The card resizes with the same animation as the step.
extension View {
    /// Shows the lock panel's spinner to the right of this view while
    /// `isShown` is `true`.
    ///
    /// - Parameter isShown: Whether the spinner shows.
    func lockSpinner(isShown: Bool) -> some View {
        anchorPreference(key: LockSpinnerAnchorKey.self, value: .bounds) { isShown ? $0 : nil }
    }
}

/// The bounds of the view that ``LockPanel`` shows its spinner beside, if any.
nonisolated private struct LockSpinnerAnchorKey: PreferenceKey {
    /// No anchor, until a view reports one.
    static var defaultValue: Anchor<CGRect>? { nil }

    /// Keeps the first anchor reported.
    static func reduce(value: inout Anchor<CGRect>?, nextValue: () -> Anchor<CGRect>?) {
        value = value ?? nextValue()
    }
}

/// A modifier that draws the lock panel on a glass card, or leaves it bare.
///
/// The content keeps one identity either way: the padding and the glass
/// change, not the view's structure.
private struct LockPanelGlass: ViewModifier {
    /// A Boolean value that indicates whether to draw the card.
    let isEnabled: Bool

    func body(content: Content) -> some View {
        content
            .padding(.all, isEnabled ? nil : 0)
            .glassEffect(isEnabled ? .regular : .identity, in: .rect(cornerRadius: DesignKit.Spacing.Primitive.s24))
    }
}

/// A view that shows the app's version on the lock screen.
struct LockVersionLabel: View {
    var body: some View {
        Text(LocalizedKey("lock.version", Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String ?? ""))
            .font(.footnote)
            .foregroundStyle(.primary)
    }
}
