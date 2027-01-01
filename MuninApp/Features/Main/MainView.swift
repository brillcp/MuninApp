import SwiftUI

/// The root view of the unlocked app, with a sidebar on macOS and iPad and a
/// tab bar on iPhone.
///
/// The main section holds the passwords, 2FA, cards, and passkeys tabs, each with its own
/// search field. On iOS, Settings is a tab too; on macOS, the sidebar is a
/// fixed ``MainSidebar``, and Settings is a separate window opened from the
/// user's initials at its bottom.
struct MainView: View {
    /// The vault session, used to load the subscription once the vault unlocks
    /// and to hold the AutoFill guide while a new recovery key is shown.
    @Environment(VaultSession.self) private var session
    /// The passwords model shared by the password list and the macOS menu bar.
    @Environment(PasswordsViewModel.self) private var passwordsModel
    /// The subscription state, loaded once the vault unlocks.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The gate for actions that need an account and a subscription, which
    /// presents its sheet here.
    @Environment(ProAccessGate.self) private var gate
    /// The AutoFill setup state, used to present the setup guide.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The 2FA model, shown in the 2FA tab.
    @Environment(TwoFactorViewModel.self) private var twoFactorModel
    /// The cards model, shown in the cards tab.
    @Environment(CardsViewModel.self) private var cardsModel
    /// The passkeys model, shown in the passkeys tab and loaded at unlock.
    @Environment(PasskeysViewModel.self) private var passkeysModel

    /// The selected section, which ⌘1 to ⌘4 also change on macOS.
    @State private var selection: Section = .passwords
    /// A Boolean value that indicates whether a 2FA setup link's confirmation
    /// is showing, so the AutoFill guide waits for it.
    @State private var isConfirmingCodeLink = false

    /// A 2FA setup link that opened the app, cleared once handled.
    @Binding var pendingCodeLink: URL?
    /// The token of a credential exchange that opened the app, cleared once handled.
    @Binding var pendingImportToken: UUID?

    var body: some View {
        @Bindable var subscriptions = subscriptions
        @Bindable var autoFill = autoFill
        @Bindable var gate = gate
        sections
            .task(id: session.state == .unlocked, startSubscriptions)
            .task(id: session.state == .unlocked, loadPasskeys)
            .sheet(isPresented: $subscriptions.isPaywallPresented) {
                PaywallView()
            }
            .sheet(isPresented: $gate.isPresented, onDismiss: gate.sheetDismissed) {
                ProGateView()
            }
            .onChange(of: gate.hasAccess, gate.accessChanged)
            .sheet(isPresented: $autoFill.isGuidePresented) {
                AutoFillSetupView()
            }
            .onChange(of: canPresentAutoFillGuide, initial: true, presentAutoFillGuide)
            .saveFailureAlerts()
            .importDialogs()
            .credentialExchangeImport(pendingToken: $pendingImportToken, onOpen: showPasswords)
            .twoFactorLinkImport(pendingLink: $pendingCodeLink, isConfirming: $isConfirmingCodeLink, onOpen: showTwoFactor)
            #if os(iOS)
            .scrollIndicators(.never)
            #else
            .focusedSceneValue(\.mainSection, $selection)
            #endif
    }
}

extension MainView {
    /// The app's top-level tabs.
    enum Section: Hashable {
        /// The passwords.
        case passwords
        /// The 2FA accounts.
        case twoFactor
        /// The stored cards.
        case cards
        /// The passkeys.
        case passkeys
        /// Settings, on iOS.
        case settings
    }
}

private extension MainView {
    /// The sections and the way to switch between them.
    ///
    /// On macOS, a fixed ``MainSidebar`` floats on the leading edge and the
    /// selected section fills the window behind it, like the password panel.
    /// The lists inset their content by ``EnvironmentValues/sidebarWidth``.
    /// On iOS, it's a tab view that shows a sidebar on iPad and a tab bar on
    /// iPhone.
    @ViewBuilder
    var sections: some View {
        #if os(macOS)
        selectedSection
            .environment(\.sidebarWidth, MainSidebar.occupiedWidth)
            .overlay(alignment: .leading) {
                MainSidebar(selection: $selection)
            }
        #else
        TabView(selection: $selection) {
            TabSection("main.section.munin") {
                Tab(value: Section.passwords) {
                    PasswordsView(viewModel: passwordsModel)
                } label: {
                    SidebarTabLabel(title: "main.tab.passwords", systemImage: DesignKit.Icon.passwords, isSelected: selection == .passwords)
                        .accessibilityIdentifier("section.passwords")
                }
                Tab(value: Section.twoFactor) {
                    TwoFactorView(viewModel: twoFactorModel)
                } label: {
                    SidebarTabLabel(title: "main.tab.codes", systemImage: DesignKit.Icon.twoFactor, isSelected: selection == .twoFactor)
                        .accessibilityIdentifier("section.twoFactor")
                }
                Tab(value: Section.passkeys) {
                    PasskeysView(viewModel: passkeysModel)
                } label: {
                    SidebarTabLabel(title: "main.tab.passkeys", systemImage: DesignKit.Icon.passkeys, isSelected: selection == .passkeys)
                        .accessibilityIdentifier("section.passkeys")
                }
                Tab(value: Section.cards) {
                    CardsView(viewModel: cardsModel)
                } label: {
                    SidebarTabLabel(title: "main.tab.cards", systemImage: DesignKit.Icon.cards, isSelected: selection == .cards)
                        .accessibilityIdentifier("section.cards")
                }
            }
            Tab("settings.title", systemImage: DesignKit.Icon.settings, value: Section.settings) {
                NavigationStack {
                    SettingsView()
                        .leadingNavigationTitle("settings.title")
                }
            }
        }
        .tabViewStyle(.sidebarAdaptable)
        #endif
    }

    #if os(macOS)
    /// The selected section's view.
    @ViewBuilder
    var selectedSection: some View {
        switch selection {
        case .twoFactor:
            TwoFactorView(viewModel: twoFactorModel)
        case .cards:
            CardsView(viewModel: cardsModel)
        case .passkeys:
            PasskeysView(viewModel: passkeysModel)
        default:
            PasswordsView(viewModel: passwordsModel)
        }
    }
    #endif

    /// Starts loading the subscription once the vault is unlocked, including
    /// after a vault created before sign-in is saved.
    func startSubscriptions() async {
        guard session.state == .unlocked else { return }
        await subscriptions.start()
    }

    /// Loads the passkeys once the vault is unlocked, so their AutoFill
    /// suggestions are kept with the passwords' before the Passkeys tab opens.
    func loadPasskeys() async {
        guard session.state == .unlocked else { return }
        await passkeysModel.refresh()
    }

    /// A Boolean value that indicates whether the AutoFill guide can open by
    /// itself: AutoFill's status is known, the subscription has loaded, and
    /// no other sheet is showing or about to, such as the paywall, a new
    /// recovery key, or a sheet that an action opens after the gate.
    var canPresentAutoFillGuide: Bool {
        autoFill.isEnabled != nil
            && subscriptions.status != nil
            && !subscriptions.isPaywallPresented
            && !gate.hasOpened
            && session.newRecoveryKey == nil
            && !isConfirmingCodeLink
    }

    /// Opens the AutoFill setup guide once, the first time it can.
    func presentAutoFillGuide() {
        guard canPresentAutoFillGuide else { return }
        autoFill.presentGuideIfNeeded()
    }

    /// Shows the password list.
    func showPasswords() {
        selection = .passwords
    }

    /// Shows the 2FA list.
    func showTwoFactor() {
        selection = .twoFactor
    }
}
