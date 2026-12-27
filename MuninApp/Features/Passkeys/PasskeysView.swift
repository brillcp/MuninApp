import SwiftUI

/// A view that shows the passkey list and the selected passkey's detail, and
/// handles deleting passkeys.
struct PasskeysView: View {
    /// The app's layout. In the compact layout, the detail opens in a sheet
    /// instead of a column.
    @Environment(\.appLayout) private var appLayout
    /// The passkey awaiting delete confirmation.
    @State private var pendingDeletion: PasskeyItem?
    /// A Boolean value that indicates whether the search field has focus on macOS.
    @FocusState private var isSearchFocused: Bool
    /// The trigger that lets ⌘F focus the search field on macOS.
    @State private var searchFocusRequest = SearchFocusRequest()
    /// A Boolean value that indicates whether the detail panel is visible on
    /// macOS. It follows the selection one update later; see `columns`.
    @State private var isDetailVisible = false
    /// The passkey shown in the detail panel on macOS. It persists after
    /// deselection so the panel animates out with its content.
    @State private var panelItem: PasskeyItem?
    /// The passkey open in a sheet in the compact layout, such as on iPhone.
    @State private var sheetItem: PasskeyItem?

    /// The passkeys and their selection.
    @Bindable var viewModel: PasskeysViewModel

    var body: some View {
        columns
            .task(viewModel.refresh)
            .passkeyDeleteConfirmation(item: $pendingDeletion, perform: viewModel.delete)
    }
}

private extension PasskeysView {
    /// The list and the detail.
    ///
    /// On macOS, the detail floats over the list's trailing edge as a glass
    /// panel, as in ``CardsView``. On iOS, the detail opens in a sheet in the
    /// compact layout and in a `NavigationSplitView` column in the regular
    /// layout.
    @ViewBuilder
    var columns: some View {
        #if os(macOS)
        NavigationStack {
            listColumn
                .overlay(alignment: .trailing) {
                    if isDetailVisible {
                        PasskeyDetail(item: panelItem, viewModel: viewModel)
                    }
                }
                .onChange(of: viewModel.selectedItem) { _, newItem in
                    if let newItem { panelItem = newItem }
                    isDetailVisible = newItem != nil
                }
                .animation(DesignKit.Motion.quickBouncy, value: isDetailVisible)
        }
        #else
        if opensInSheet {
            NavigationStack {
                listColumn
            }
            .sheet(item: $sheetItem) { item in
                PasskeyDetail(item: viewModel.items.first { $0.id == item.id }, viewModel: viewModel, isInSheet: true)
            }
        } else {
            NavigationSplitView {
                listColumn
            } detail: {
                PasskeyDetail(item: viewModel.selectedItem, viewModel: viewModel)
            }
        }
        #endif
    }

    /// Opens a passkey in the sheet, in the compact layout.
    func openSheet(_ item: PasskeyItem) {
        sheetItem = item
    }

    /// A Boolean value that indicates whether the detail opens in a sheet, in
    /// the compact layout. Otherwise it shows in its own column.
    var opensInSheet: Bool {
        appLayout == .compact
    }

    /// The list's navigation chrome: the title, the subscription banners,
    /// and on macOS, the search field.
    var listColumn: some View {
        PasskeyList(viewModel: viewModel, pendingDeletion: $pendingDeletion, onOpen: openSheet)
            .leadingNavigationTitle("passkeys.title", subtitle: Text(LocalizedKey("vault.subtitle", viewModel.items.count)), showsLockButton: true)
            .safeAreaInset(edge: .bottom) {
                SubscriptionBanners()
            }
            .searchable(text: $viewModel.searchText, placement: .list, prompt: "passkeys.search.prompt")
            #if os(macOS)
            .searchFocused($isSearchFocused)
            .focusedSceneValue(\.searchFocusRequest, searchFocusRequest)
            .onChange(of: searchFocusRequest.count, focusSearch)
            #endif
    }

    #if os(macOS)
    /// Focuses the search field, for ⌘F.
    func focusSearch() {
        isSearchFocused = true
    }
    #endif
}

extension View {
    /// Asks for confirmation before deleting a passkey, noting that the site
    /// keeps it registered until it's removed there.
    ///
    /// - Parameters:
    ///   - item: The passkey awaiting confirmation, or `nil` for none.
    ///   - perform: The action that deletes the passkey.
    func passkeyDeleteConfirmation(item: Binding<PasskeyItem?>, perform: @escaping (PasskeyItem) -> Void) -> some View {
        confirmationDialog("passkeys.delete.title", item: item, titleVisibility: .visible) { item in
            Button(LocalizedKey("vault.delete.button", item.relyingParty), role: .destructive) {
                perform(item)
            }
        } message: { item in
            Text(LocalizedKey("passkeys.delete.message", item.relyingParty))
        }
    }
}
