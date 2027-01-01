import AuthenticationServices
import Playgrounds
import SwiftUI

/// The app's root view, which shows either the lock screen or the app.
///
/// A single lock screen covers every step from sign-in through unlock, so its
/// card can animate between steps. On first launch, ``WelcomeView`` opens over
/// it. A new user who creates a vault there uses the app before signing in,
/// and signs in when an action needs it, through ``ProAccessGate``. Signing
/// out returns to the lock screen.
///
/// This view also prepares the session for the signed-in user, applies
/// auto-lock, and clears decrypted data on lock and sign-out. The password
/// list outlives the main view, because the macOS menu bar uses it too, so it
/// must be cleared explicitly. The switch between the lock screen and the
/// content animates.
struct ContentView: View {
    /// The sign-in state, which decides whether the lock screen shows.
    @Environment(AuthManager.self) private var auth
    /// The vault session, which is prepared after sign-in and decides whether
    /// the vault is locked.
    @Environment(VaultSession.self) private var session
    /// The passwords model, cleared when the vault locks.
    @Environment(PasswordsViewModel.self) private var passwordsModel
    /// The 2FA model, cleared when the vault locks.
    @Environment(TwoFactorViewModel.self) private var twoFactorModel
    /// The cards model, cleared when the vault locks.
    @Environment(CardsViewModel.self) private var cardsModel
    /// The passkeys model, cleared when the vault locks.
    @Environment(PasskeysViewModel.self) private var passkeysModel
    /// The import, whose read items are forgotten when the vault locks.
    @Environment(Importer.self) private var importer
    /// The subscription state, stopped when the vault locks.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The app's AutoFill status, refreshed whenever the app becomes active.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The App Store update check, which presents the update alert.
    @Environment(AppUpdateChecker.self) private var updateChecker
    /// The gate for actions that need an account, closed when the vault locks.
    @Environment(ProAccessGate.self) private var gate
    /// The action that opens the App Store page of a new version.
    @Environment(\.openURL) private var openURL
    /// The scene phase, which triggers the refreshes when the app becomes active.
    @Environment(\.scenePhase) private var scenePhase
    /// A two-factor setup link that opened the app, held until the vault unlocks.
    ///
    /// The app handles `otpauth` and `otpauth-migration` links, for example
    /// when chosen under "Set Up Codes In" in the system settings.
    @State private var pendingCodeLink: URL?
    /// The pending credential exchange from another app, such as Apple Passwords.
    @State private var exchangeInbox = CredentialExchangeInbox.shared
    /// A Boolean value that indicates whether the welcome sheet is presented.
    @State private var isWelcomePresented = false
    /// A Boolean value that indicates whether the welcome sheet was closed
    /// once, so it doesn't open again.
    @AppStorage("munin.welcome.seen") private var hasSeenWelcome = false

    var body: some View {
        @Bindable var updateChecker = updateChecker
        ZStack {
            Group {
                if showsLockScreen {
                    LockView()
                } else {
                    VaultContent(pendingCodeLink: $pendingCodeLink, pendingImportToken: $exchangeInbox.token)
                }
            }
            .transition(.opacity.combined(with: .scale(1.1)))
        }
        .animation(DesignKit.Motion.slowSmooth, value: showsLockScreen)
        .sheet(isPresented: $isWelcomePresented, onDismiss: welcomeDismissed) {
            WelcomeView()
        }
        .onAppear(perform: presentWelcomeIfNeeded)
        .resolvesAppLayout()
        .task(id: auth.userID, prepare)
        .onOpenURL(perform: handleURL)
        .onContinueUserActivity(ASCredentialExchangeActivity, perform: exchangeInbox.receive)
        .task(updateChecker.check)
        .alert("update.title", isPresented: $updateChecker.isAlertPresented) {
            Button("update.now", action: openStore)
            Button("update.snooze", action: updateChecker.snooze)
            Button("update.later", role: .cancel, action: updateChecker.remindLater)
        } message: {
            Text("update.message")
        }
        .onChange(of: scenePhase, initial: true, becameActive)
        .autoLock(session)
        .onChange(of: session.state) { _, state in
            if state != .unlocked { clearOnLock() }
        }
    }
}

private extension ContentView {
    /// Holds a two-factor setup link until the vault unlocks, when the two-factor screen offers to add it.
    func handleURL(_ url: URL) {
        guard let scheme = url.scheme?.lowercased(), scheme == "otpauth" || scheme == "otpauth-migration" else { return }
        pendingCodeLink = url
    }

    /// Opens the new version's App Store page.
    func openStore() {
        guard let url = updateChecker.storeURL else { return }
        openURL(url)
    }

    /// Refreshes the AutoFill status and the Face ID or Touch ID capability,
    /// which can change in the system settings while the app is in the background.
    func becameActive() {
        guard scenePhase == .active else { return }
        session.refreshBiometry()
        Task { await autoFill.refresh() }
    }

    /// Determines the vault's state for the signed-in user.
    func prepare() async {
        await session.prepare()
    }

    /// Opens the welcome sheet on first launch, before sign-in.
    func presentWelcomeIfNeeded() {
        isWelcomePresented = !hasSeenWelcome && !auth.isSignedIn && !session.hasPendingVault
    }

    /// Remembers that the welcome sheet was closed, and forgets the recovery
    /// key it showed.
    func welcomeDismissed() {
        hasSeenWelcome = true
        session.pendingRecoveryKey = nil
    }

    /// Clears the decrypted passwords, 2FA accounts, cards, passkeys, pending import, and subscription
    /// state on lock or sign-out, and closes the gate.
    ///
    /// Animations are disabled so the list's rows don't animate away during the lock transition.
    func clearOnLock() {
        var transaction = Transaction()
        transaction.disablesAnimations = true
        withTransaction(transaction) {
            passwordsModel.clear()
            twoFactorModel.clear()
            cardsModel.clear()
            passkeysModel.clear()
            importer.clear()
            subscriptions.stop()
            gate.cancel()
        }
    }

    /// A Boolean value that indicates whether the lock screen is shown.
    ///
    /// This is `true` while signed out, locked, checking the vault's state, or
    /// after the vault fails to open, in which case the lock screen shows an alert.
    ///
    /// A vault created before sign-in is the exception: the app shows before
    /// sign-in and while the vault is saved after it. Only a failure to save
    /// it shows the lock screen, with its alert.
    var showsLockScreen: Bool {
        if session.hasPendingVault { return session.failureMessage != nil }
        return !auth.isSignedIn || session.state == .locked || session.state == .checking || session.failureMessage != nil
    }
}
