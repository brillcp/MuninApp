#if os(macOS)
import AppKit
import SwiftUI

/// The menu bar extra's content: a searchable list of passwords, 2FA codes, or
/// cards, one section at a time.
///
/// The search filters the section that's shown, and the menu reopens on the
/// section used last. While the vault is locked, the view shows only a locked state.
struct MenuBarContent: View {
    /// The vault session, which decides whether the vault is unlocked.
    @Environment(VaultSession.self) private var session
    /// The action that opens the main window.
    @Environment(\.openWindow) private var openWindow

    /// The section shown, kept between launches.
    @AppStorage("munin.menuBar.section") private var section = Section.vault
    /// The search text.
    @State private var query = ""

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s0) {
            MenuBarHeader()
            if session.state == .unlocked {
                Picker(selection: $section) {
                    ForEach(Section.allCases) { section in
                        Text(section.title).tag(section)
                    }
                } label: {
                    EmptyView()
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                .padding([.horizontal, .top], DesignKit.Spacing.Primitive.s12)
                TextField(section.searchPrompt, text: $query)
                    .textFieldStyle(.roundedBorder)
                    .padding(DesignKit.Spacing.Primitive.s12)
                Divider()
                switch section {
                case .vault: MenuBarPasswordList(query: query)
                case .codes: MenuBarCodeList(query: query)
                case .cards: MenuBarCardList(query: query)
                }
            } else {
                ContentUnavailableView("lock.title", systemImage: DesignKit.Icon.lock)
                    .frame(maxHeight: .infinity)
            }
            Divider()
            footer
        }
        .frame(width: 360, height: 580)
        .tint(.primary)
    }
}

private extension MenuBarContent {
    /// A section of the menu bar list.
    enum Section: String, CaseIterable, Identifiable {
        /// Passwords.
        case vault
        /// 2FA codes.
        case codes
        /// Cards.
        case cards

        /// The section itself, which is unique.
        var id: Self { self }

        /// The section's name, as in the main window's sidebar.
        var title: LocalizedStringKey {
            switch self {
            case .vault: "main.tab.vault"
            case .codes: "main.tab.codes"
            case .cards: "main.tab.cards"
            }
        }

        /// The search field's prompt for the section.
        var searchPrompt: LocalizedStringKey {
            switch self {
            case .vault: "vault.search.prompt"
            case .codes: "codes.search.prompt"
            case .cards: "cards.search.prompt"
            }
        }
    }

    /// The footer with Open, Lock (while unlocked), and Quit buttons.
    var footer: some View {
        HStack {
            Button("menuBar.open") {
                openWindow(id: MyApp.mainWindowID)
                NSApp.activate()
            }
            Spacer()
            if session.state == .unlocked {
                Button("lock.command", systemImage: DesignKit.Icon.lock, action: session.lock)
                    .labelStyle(.iconOnly)
                    .help(Text("lock.command"))
            }
            Button("menuBar.quit", systemImage: DesignKit.Icon.quit) { NSApp.terminate(nil) }
                .labelStyle(.iconOnly)
                .help(Text("menuBar.quit"))
        }
        .buttonStyle(.borderless)
        .padding(DesignKit.Spacing.Primitive.s12)
    }
}

#endif
