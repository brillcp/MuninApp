import SwiftUI

/// A view that shows the passwords with a context menu and empty states.
///
/// On macOS, it's a sortable table, and Escape deselects the password to close
/// its detail. On iOS, it's a list whose rows open the password's detail.
struct VaultPasswordList: View {
    /// The subscription state. Edit and Delete are disabled while the vault
    /// is read-only.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    #if os(iOS)
    /// The horizontal size class. In a compact width, rows open their detail
    /// in a sheet instead of pushing it.
    @Environment(\.horizontalSizeClass) private var horizontalSizeClass
    #endif

    /// The passwords, selection and sort order.
    @Bindable var viewModel: VaultViewModel
    /// The item to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: PasswordItem?
    /// The action that the context menu's Edit item performs.
    let onEdit: (PasswordItem) -> Void
    /// The action that opens a tapped password in a sheet, in a compact width.
    var onOpen: (PasswordItem) -> Void = { _ in }

    var body: some View {
        rows
            .contextMenu(forSelectionType: PasswordItem.ID.self) { ids in
                if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                    Button("vault.copyUsername", systemImage: DesignKit.Icon.username) {
                        Pasteboard.copy(item.username)
                    }
                    .disabled(item.username.isEmpty)
                    .tint(.primary)
                    Button("vault.copyPassword", systemImage: DesignKit.Icon.copy) {
                        Task { await viewModel.copyPassword(item) }
                    }
                    .tint(.primary)
                    Button("global.edit", systemImage: DesignKit.Icon.edit) { onEdit(item) }
                        .disabled(subscriptions.isReadOnly)
                        .tint(.primary)
                    Divider()
                    Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive) { pendingDeletion = item }
                        .disabled(subscriptions.isReadOnly)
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
        .listSectionIndexVisibility(UIDevice.current.userInterfaceIdiom == .phone ? .visible : .hidden)
        #else
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        .onExitCommand { viewModel.selection = nil }
        #endif
    }

    /// A row that selects its item, which opens the detail in a sheet in a
    /// compact width and pushes or shows it otherwise.
    @ViewBuilder
    func row(_ item: PasswordItem) -> some View {
        if opensInSheet {
            PasswordItemRow(item: item)
                .contentShape(.rect)
        } else {
            NavigationLink(value: item.id) {
                PasswordItemRow(item: item)
                    .padding(.leading, sidebarWidth)
            }
        }
    }

    /// Opens the tapped password: in a sheet in a compact width, otherwise by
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
    /// sheet: on iOS in a compact width.
    var opensInSheet: Bool {
        #if os(iOS)
        horizontalSizeClass == .compact
        #else
        false
        #endif
    }
}
