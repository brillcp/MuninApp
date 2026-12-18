import SwiftUI

/// A view that shows the passwords with a context menu and empty states.
///
/// On macOS, it's a sortable table, and Escape deselects the password to close
/// its detail. On iOS, it's a list whose rows open the password's detail.
struct VaultPasswordList: View {
    /// The gate that Edit and Delete go through, which asks to subscribe
    /// first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard
    /// The app's layout. In the compact layout, rows open their detail in a
    /// sheet instead of selecting it.
    @Environment(\.appLayout) private var appLayout

    /// The passwords, selection and sort order.
    @Bindable var viewModel: VaultViewModel
    /// The item to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: PasswordItem?
    /// The action that the context menu's Edit item performs.
    let onEdit: (PasswordItem) -> Void
    /// The action that opens a tapped password in a sheet, in the compact layout.
    var onOpen: (PasswordItem) -> Void = { _ in }

    var body: some View {
        rows
            .contextMenu(forSelectionType: PasswordItem.ID.self) { ids in
                if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                    Button("vault.copyUsername", systemImage: DesignKit.Icon.username) {
                        clipboard.copy(item.username)
                    }
                    .disabled(item.username.isEmpty)
                    .tint(.primary)
                    Button("vault.copyPassword", systemImage: DesignKit.Icon.copy) {
                        Task { await viewModel.copyPassword(item) }
                    }
                    .tint(.primary)
                    Button("global.edit", systemImage: DesignKit.Icon.edit) {
                        gate.perform { onEdit(item) }
                    }
                    .tint(.primary)
                    Divider()
                    Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive) {
                        gate.perform { pendingDeletion = item }
                    }
                    .tint(.red)
                }
            } primaryAction: { ids in
                open(ids)
            }
            .overlay {
                VaultEmptyState(
                    errorMessage: viewModel.items.isEmpty ? viewModel.errorMessage : nil,
                    isEmpty: viewModel.items.isEmpty,
                    hasLoaded: viewModel.hasLoaded,
                    searchText: viewModel.visibleItems.isEmpty ? viewModel.searchText : nil,
                    onRetry: { Task { await viewModel.refresh() } }
                )
                .padding(.leading, sidebarWidth)
            }
    }
}

private extension VaultPasswordList {
    /// The table or list.
    ///
    /// Rows animate when items are added, deleted, imported, or filtered.
    /// When sorted by title, rows are grouped into letter sections, with an
    /// A–Z index on iPhone. When sorted by date edited, the list is flat.
    @ViewBuilder
    var rows: some View {
        List(selection: $viewModel.selection) {
            if viewModel.sections.isEmpty {
                ForEach(viewModel.visibleItems, content: row)
            } else {
                ForEach(viewModel.sections) { section in
                    Section {
                        ForEach(section.items, content: row)
                    } header: {
                        Text(verbatim: section.letter)
                            .padding(.leading, sidebarWidth)
                    }
                    #if os(iOS)
                    .sectionIndexLabel(section.letter)
                    #endif
                }
            }
        }
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
        #if os(iOS)
        .listSectionIndexVisibility(appLayout == .compact ? .visible : .hidden)
        #else
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        .onExitCommand { viewModel.selection = nil }
        #endif
    }

    /// A row that selects its item, which opens the detail in a sheet in a
    /// compact layout and shows it in its column otherwise.
    @ViewBuilder
    func row(_ item: PasswordItem) -> some View {
        if opensInSheet {
            PasswordItemRow(item: item)
                .contentShape(.rect)
                .accessibilityIdentifier("vault.row")
        } else {
            NavigationLink(value: item.id) {
                PasswordItemRow(item: item)
                    .padding(.leading, sidebarWidth)
            }
            .accessibilityIdentifier("vault.row")
        }
    }

    /// Opens the tapped password: in a sheet in the compact layout, otherwise by
    /// selecting it.
    func open(_ ids: Set<PasswordItem.ID>) {
        guard let id = ids.first else { return }
        if opensInSheet, let item = viewModel.items.first(where: { $0.id == id }) {
            onOpen(item)
        } else {
            viewModel.selection = id
        }
    }

    /// A Boolean value that indicates whether rows open their detail in a
    /// sheet, in the compact layout.
    var opensInSheet: Bool {
        appLayout == .compact
    }
}
