import SwiftUI

/// A view that shows the passkey list and the selected passkey's detail, and
/// handles deleting passkeys.
struct PasskeysView: View {
    /// The passkey awaiting delete confirmation.
    @State private var pendingDeletion: PasskeyItem?
    /// A Boolean value that indicates whether the search field has focus on macOS.
    @FocusState private var isSearchFocused: Bool
    /// The trigger that lets ⌘F focus the search field on macOS.
    @State private var searchFocusRequest = SearchFocusRequest()

    /// The passkeys and their selection.
    @Bindable var viewModel: PasskeysViewModel

    var body: some View {
        columns
            .task(viewModel.refresh)
            .passkeyDeleteConfirmation(item: $pendingDeletion, perform: viewModel.delete)
    }
}

private extension PasskeysView {
    /// The list and the selected passkey's detail; see ``ListDetailContainer``.
    var columns: some View {
        ListDetailContainer(selectedItem: viewModel.selectedItem, currentItem: item(withID:), list: listColumn(openSheet:)) { item, isInSheet in
            PasskeyDetail(item: item, viewModel: viewModel, isInSheet: isInSheet)
        }
    }

    /// Returns the passkey with an identifier, or `nil` once it's deleted.
    func item(withID id: PasskeyItem.ID) -> PasskeyItem? {
        viewModel.items.first { $0.id == id }
    }

    /// The list's navigation chrome: the title, the subscription banners,
    /// and on macOS, the search field.
    func listColumn(openSheet: @escaping (PasskeyItem) -> Void) -> some View {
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
