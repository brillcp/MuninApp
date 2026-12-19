#if os(macOS)
import AppKit
import SwiftUI

/// The menu bar extra's content: a searchable list of passwords, most recently
/// used first.
///
/// Each row has Copy Username and Copy Password buttons. A copied password is
/// cleared from the clipboard after a minute. While the vault is locked, the
/// view shows only a locked state.
struct MenuBarContent: View {
    /// The vault session, which decides whether the vault is unlocked.
    @Environment(VaultSession.self) private var session
    /// The vault model that provides and copies the passwords.
    @Environment(VaultViewModel.self) private var vaultModel
    /// The action that opens the main window.
    @Environment(\.openWindow) private var openWindow
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard

    /// The search text.
    @State private var query = ""
    /// The items to show, sorted and filtered.
    ///
    /// Updated when the query or items change instead of on every render.
    @State private var filteredItems: [PasswordItem] = []
    /// The most recently copied field, used to show a brief Copied label.
    @State private var copied: CopiedField?

    var body: some View {
        VStack(spacing: DesignKit.Spacing.Primitive.s0) {
            if session.state == .unlocked {
                TextField("vault.search.prompt", text: $query)
                    .textFieldStyle(.roundedBorder)
                    .padding(DesignKit.Spacing.Primitive.s12)
                Divider()
                passwordList
            } else {
                ContentUnavailableView("lock.title", systemImage: DesignKit.Icon.lock)
                    .frame(maxHeight: .infinity)
            }
            Divider()
            footer
        }
        .frame(width: 320, height: 420)
        .tint(.primary)
        .onChange(of: query, initial: true) { updateFilteredItems() }
        .onChange(of: vaultModel.items) { updateFilteredItems() }
        .task(id: session.state) {
            if session.state == .unlocked, !vaultModel.hasLoaded {
                await vaultModel.refresh()
            }
        }
    }
}

private extension MenuBarContent {
    /// A field copied from a specific row.
    struct CopiedField: Equatable {
        /// The identifier of the row's item.
        let id: PasswordItem.ID
        /// The field that was copied.
        let field: MenuBarPasswordRow.Field
    }

    /// The filtered passwords, with a spinner while loading and an empty state
    /// when nothing matches.
    var passwordList: some View {
        List(filteredItems) { item in
            MenuBarPasswordRow(
                item: item,
                copiedField: copied?.id == item.id ? copied?.field : nil,
                onCopyUsername: { copyUsername(item) },
                onCopyPassword: { copyPassword(item) }
            )
            .listRowSeparatorTint(.secondary)
        }
        .listStyle(.sidebar)
        .overlay {
            if !vaultModel.hasLoaded {
                AccentSpinner(size: DesignKit.Spacing.Primitive.s24)
            } else if filteredItems.isEmpty {
                ContentUnavailableView.search(text: query)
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

    /// Sorts the vault's items by when they were last used, most recent first,
    /// filters them by name, username, or URL, and stores the result in `filteredItems`.
    ///
    /// An item counts as used when it's edited or its password is copied. Items
    /// used at the same time are sorted by name.
    func updateFilteredItems() {
        let sorted = vaultModel.items.sorted {
            $0.lastUpdated != $1.lastUpdated
                ? $0.lastUpdated > $1.lastUpdated
                : $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending
        }
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else {
            filteredItems = sorted
            return
        }
        filteredItems = sorted.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.username.localizedCaseInsensitiveContains(trimmed)
                || $0.url.localizedCaseInsensitiveContains(trimmed)
        }
    }

    /// Copies the item's username and shows Copied on its row.
    func copyUsername(_ item: PasswordItem) {
        clipboard.copy(item.username)
        showCopied(CopiedField(id: item.id, field: .username))
    }

    /// Decrypts and copies the item's password, and shows Copied on its row.
    ///
    /// The password is cleared from the clipboard after a minute.
    func copyPassword(_ item: PasswordItem) {
        Task { await vaultModel.copyPassword(item) }
        showCopied(CopiedField(id: item.id, field: .password))
    }

    /// Shows the Copied label for a field, then hides it after a moment unless
    /// another field is copied first.
    func showCopied(_ field: CopiedField) {
        copied = field
        Task {
            try? await Task.sleep(for: DesignKit.Motion.copiedFeedback)
            if copied == field { copied = nil }
        }
    }
}

#endif
