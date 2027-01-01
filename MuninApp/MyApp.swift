import SwiftUI

/// The app's entry point.
///
/// On macOS, the app provides a main window, a Settings window, and a menu bar
/// extra. On iOS, it provides a single window group.
///
/// This is the composition root: it creates the API client and every shared
/// model once, passes each its dependencies, and puts the models in the
/// environment of all scenes.
@main struct MyApp: App {
    #if os(macOS)
    /// The app delegate, which receives credential exchanges on macOS.
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var appDelegate
    #endif
    @State private var auth: AuthManager
    @State private var session: VaultSession
    /// The password list, shared by the main window and the Mac menu bar.
    @State private var passwordsModel: PasswordsViewModel
    /// The 2FA accounts, shared by the 2FA tab and imports.
    @State private var twoFactorModel: TwoFactorViewModel
    /// The stored cards.
    @State private var cardsModel: CardsViewModel
    /// The passkeys.
    @State private var passkeysModel: PasskeysViewModel
    /// The import from a CSV file or another app, into all of the above.
    @State private var importer: Importer
    /// The App Store subscription, shared by the main window and Settings.
    @State private var subscriptions: SubscriptionManager
    /// The gate for actions that need an account and a subscription.
    @State private var gate: ProAccessGate
    /// The model behind Settings.
    @State private var settingsModel: SettingsViewModel
    /// The AutoFill extension's status, shared by the main window and Settings.
    @State private var autoFill = AutoFillSetup()
    /// The App Store update check, run once at launch.
    @State private var updateChecker = AppUpdateChecker()
    /// When to ask for an App Store rating, counted from copies.
    @State private var reviewPrompt: ReviewPrompt
    /// The clipboard every copy goes through, counting uses for the rating prompt.
    private let clipboard: any Clipboard

    /// Creates the shared models and, on macOS, applies the AppKit color
    /// overrides for table selection and accent.
    ///
    /// In Debug builds, the `-testUser` launch argument starts the app as a
    /// first launch with ``TestUser`` and an in-memory server; see ``TestUser``.
    /// With `-demoVault` too, it starts signed in with the demo vault used for
    /// App Store screenshots; see ``DemoVault``.
    init() {
        let api = Self.makeAPI()
        let autoFillSuggestions = AutoFillIdentityStore()
        let auth = AuthManager(tokenProvider: .shared, api: api, autoFill: autoFillSuggestions)
        Self.startDemoVault(auth: auth)
        let session = VaultSession(api: api, user: auth, biometricsAvailable: Self.biometricsAvailable)
        let subscriptions = SubscriptionManager(api: api, user: auth)
        let reviewPrompt = ReviewPrompt()
        let clipboard = ReviewCountingClipboard(base: SystemClipboard(), reviewPrompt: reviewPrompt)
        _reviewPrompt = State(initialValue: reviewPrompt)
        self.clipboard = clipboard
        _auth = State(initialValue: auth)
        _session = State(initialValue: session)
        let passwordsModel = PasswordsViewModel(session: session, api: api, user: auth, autoFill: autoFillSuggestions, clipboard: clipboard)
        let twoFactorModel = TwoFactorViewModel(session: session, api: api, user: auth)
        let cardsModel = CardsViewModel(session: session, api: api, user: auth, clipboard: clipboard)
        let passkeysModel = PasskeysViewModel(session: session, api: api, user: auth, autoFill: autoFillSuggestions)
        _passwordsModel = State(initialValue: passwordsModel)
        _twoFactorModel = State(initialValue: twoFactorModel)
        _cardsModel = State(initialValue: cardsModel)
        _passkeysModel = State(initialValue: passkeysModel)
        _importer = State(initialValue: Importer(models: Importer.Models(
            passwords: passwordsModel,
            twoFactor: twoFactorModel,
            cards: cardsModel,
            passkeys: passkeysModel
        )))
        _subscriptions = State(initialValue: subscriptions)
        _gate = State(initialValue: ProAccessGate(user: auth, session: session, subscriptions: subscriptions))
        _settingsModel = State(initialValue: SettingsViewModel(api: api, auth: auth, session: session, subscriptions: subscriptions))
        #if os(macOS)
        TableSelectionStyle.apply(color: NSColor(resource: .wood))
        AccentColorOverride.apply(color: NSColor(resource: .accent))
        #endif
    }

    var body: some Scene {
        #if os(macOS)
        Window("main.window.title", id: Self.mainWindowID) {
            root.frame(minWidth: 900, minHeight: 600)
        }
        .defaultSize(width: 1100, height: 860)
        .windowResizability(.contentMinSize)
        .commands {
            LockCommands(session: session)
            FindCommands()
            SectionCommands()
        }

        Settings {
            SettingsView()
                .environment(auth)
                .environment(session)
                .environment(subscriptions)
                .environment(settingsModel)
                .environment(autoFill)
                .tint(.accent)
                .scrollEdgeEffectStyle(.soft, for: .top)
        }

        MenuBarExtra("main.window.title", image: DesignKit.Asset.menuBarIcon) {
            MenuBarContent()
                .environment(\.clipboard, clipboard)
                .environment(auth)
                .environment(session)
                .environment(passwordsModel)
                .environment(twoFactorModel)
                .environment(cardsModel)
                .tint(.accent)
                .scrollEdgeEffectStyle(.soft, for: .top)
        }
        .menuBarExtraStyle(.window)
        #else
        WindowGroup {
            root
        }
        .commands {
            LockCommands(session: session)
            FindCommands()
        }
        #endif
    }

    /// The identifier of the main window on macOS, used by the menu bar's Open button.
    static let mainWindowID = "main"

    /// The root view with the shared models in its environment.
    ///
    /// The app's tint and the soft top scroll edge are set once here; views
    /// override the tint only where they need a different color, such as the
    /// countdown gauge.
    private var root: some View {
        ContentView()
            .requestsReview()
            .environment(auth)
            .environment(session)
            .environment(passwordsModel)
            .environment(\.unlockPrefetcher, passwordsModel)
            .environment(\.vaultLock, session)
            .environment(twoFactorModel)
            .environment(cardsModel)
            .environment(passkeysModel)
            .environment(importer)
            .environment(subscriptions)
            .environment(gate)
            .environment(settingsModel)
            .environment(autoFill)
            .environment(updateChecker)
            .environment(reviewPrompt)
            .environment(\.clipboard, clipboard)
            .tint(.accent)
            .scrollEdgeEffectStyle(.soft, for: .top)
    }
}

private extension MyApp {
    /// Returns the live Munin API, or in Debug builds with `-testUser`, the
    /// in-memory one, after clearing what earlier runs left on the device.
    static func makeAPI() -> any MuninAPI {
        #if DEBUG
        if TestUser.isEnabled {
            TestUser.resetDevice()
            return TestMuninAPI(demo: DemoVault.mode)
        }
        #endif
        return MuninService(tokenProvider: .shared)
    }

    /// Whether Face ID or Touch ID counts as available: in Debug builds with
    /// the demo vault, always, so the lock screen offers it in screenshots;
    /// otherwise `nil`, so the device decides.
    static var biometricsAvailable: Bool? {
        #if DEBUG
        DemoVault.mode == nil ? nil : true
        #else
        nil
        #endif
    }

    /// Signs in as the test user for the demo vault, in Debug builds with
    /// `-demoVault`; see ``DemoVault``.
    static func startDemoVault(auth: AuthManager) {
        #if DEBUG
        DemoVault.start(auth: auth)
        #endif
    }
}
