#if os(macOS)
import SwiftUI

/// The menu bar's passwords, most recently used first, each with Copy Username
/// and Copy Password buttons.
///
/// A copied password is cleared from the clipboard after a minute.
struct MenuBarPasswordList: View {
    /// The vault model that provides and copies the passwords.
    @Environment(VaultViewModel.self) private var vaultModel
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard

    /// The items to show, sorted and filtered.
    ///
    /// Updated when the query or items change instead of on every render.
    @State private var filteredItems: [PasswordItem] = []
    /// The most recently copied field, used to show a brief Copied label.
    @State private var copied: CopiedField?

    /// The search text that filters the passwords.
    let query: String

    var body: some View {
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
        .onChange(of: query, initial: true, updateFilteredItems)
        .onChange(of: vaultModel.items, updateFilteredItems)
        .task(loadIfNeeded)
    }
}

private extension MenuBarPasswordList {
    /// A field copied from a specific row.
    struct CopiedField: Equatable {
        /// The identifier of the row's item.
        let id: PasswordItem.ID
        /// The field that was copied.
        let field: MenuBarPasswordRow.Field
    }

    /// Loads the passwords the first time the list appears after unlocking.
    func loadIfNeeded() async {
        guard !vaultModel.hasLoaded else { return }
        await vaultModel.refresh()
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
