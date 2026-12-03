import SwiftUI

/// A view that shows the cards with a context menu and empty states.
///
/// On macOS, Escape deselects the card to close its detail. On iOS, rows push
/// the detail column.
struct CardList: View {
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

    /// The cards, selection, and search text.
    @Bindable var viewModel: CardsViewModel
    /// The card to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: CardItem?
    /// The action that the context menu's Edit item performs.
    let onEdit: (CardItem) -> Void
    /// The action that opens a tapped card in a sheet, in a compact width.
    var onOpen: (CardItem) -> Void = { _ in }

    var body: some View {
        List(selection: $viewModel.selection) {
            ForEach(viewModel.visibleItems, content: row)
        }
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
        .contextMenu(forSelectionType: CardItem.ID.self) { ids in
            if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                Button("cards.copyNumber", systemImage: DesignKit.Icon.copy) {
                    viewModel.copySensitive(item.encryptedNumber, field: .number)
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
            CardsEmptyState(
                errorMessage: viewModel.items.isEmpty ? viewModel.errorMessage : nil,
                isEmpty: viewModel.items.isEmpty,
                hasLoaded: viewModel.hasLoaded,
                searchText: viewModel.visibleItems.isEmpty ? viewModel.searchText : nil,
                onRetry: { Task { await viewModel.refresh() } }
            )
            .padding(.leading, sidebarWidth)
        }
        #if os(macOS)
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        .onExitCommand { viewModel.selection = nil }
        #endif
    }
}

private extension CardList {
    /// A row that selects its card, which opens the detail in a sheet in a
    /// compact width and pushes or shows it otherwise.
    @ViewBuilder
    func row(_ item: CardItem) -> some View {
        if opensInSheet {
            CardRow(name: item.name, lastDigits: item.lastDigits)
                .contentShape(.rect)
        } else {
            NavigationLink(value: item.id) {
                CardRow(name: item.name, lastDigits: item.lastDigits)
                    .padding(.leading, sidebarWidth)
            }
        }
    }

    /// Opens the tapped card: in a sheet in a compact width, otherwise by
    /// selecting it.
    func open(_ ids: Set<CardItem.ID>) {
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
