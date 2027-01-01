import SwiftUI

/// A view that shows the cards with a context menu and empty states, and the
/// list's navigation chrome: the title, the New Card button, the subscription
/// banners, and the search field, which ⌘F focuses on macOS.
///
/// On macOS, Escape deselects the card to close its detail. On iOS, rows open
/// the detail in a sheet in the compact layout, and in the detail column
/// otherwise.
struct CardList: View {
    /// The gate that Edit and Delete go through, which asks to subscribe
    /// first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The app's layout. In the compact layout, rows open their detail in a
    /// sheet instead of selecting it.
    @Environment(\.appLayout) private var appLayout
    /// A Boolean value that indicates whether the search field has focus on macOS.
    @FocusState private var isSearchFocused: Bool
    /// The trigger that lets ⌘F focus the search field on macOS.
    @State private var searchFocusRequest = SearchFocusRequest()

    /// The cards, selection, and search text.
    @Bindable var viewModel: CardsViewModel
    /// The card to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: CardItem?
    /// The action that the context menu's Edit item performs.
    let onEdit: (CardItem) -> Void
    /// The action that opens a tapped card in a sheet, in the compact layout.
    let onOpen: (CardItem) -> Void
    /// The action that the New Card button (⌘N) performs.
    let onCreate: () -> Void

    var body: some View {
        List(selection: $viewModel.selection) {
            ForEach(viewModel.visibleItems) { item in
                SelectableRow(id: item.id) {
                    CardRow(name: item.name, lastDigits: item.lastDigits)
                }
            }
        }
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
        .contextMenu(forSelectionType: CardItem.ID.self) { ids in
            if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                Button("cards.copyNumber", systemImage: DesignKit.Icon.copy) {
                    viewModel.copySensitive(item.encryptedNumber, field: .number)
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
        .leadingNavigationTitle("cards.title", subtitle: Text(LocalizedKey("vault.subtitle", viewModel.items.count)), showsLockButton: true)
        .toolbar {
            #if os(macOS)
            ToolbarItem(placement: .primaryAction) {
                CardCreateButton(action: onCreate)
            }
            #else
            ToolbarItem(placement: .confirmationAction) {
                CardCreateButton(action: onCreate)
            }
            #endif
        }
        .safeAreaInset(edge: .bottom) {
            SubscriptionBanners()
        }
        .searchable(text: $viewModel.searchText, placement: .list, prompt: "cards.search.prompt")
        #if os(macOS)
        .searchFocused($isSearchFocused)
        .focusedSceneValue(\.searchFocusRequest, searchFocusRequest)
        .onChange(of: searchFocusRequest.count, focusSearch)
        #endif
    }
}

private extension CardList {
    #if os(macOS)
    /// Focuses the search field, for ⌘F.
    func focusSearch() {
        isSearchFocused = true
    }
    #endif

    /// Opens the tapped card: in a sheet in the compact layout, otherwise by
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
    /// sheet, in the compact layout.
    var opensInSheet: Bool {
        appLayout == .compact
    }
}

/// A button that opens the New Card sheet (⌘N).
private struct CardCreateButton: View {
    /// The action that opens the sheet.
    let action: () -> Void

    var body: some View {
        Button("cards.createItem", systemImage: DesignKit.Icon.createCard, action: action)
            .buttonStyle(.glassProminent)
            .keyboardShortcut("n")
    }
}
