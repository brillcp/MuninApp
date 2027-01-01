import SwiftUI

/// A view that shows the passkey list and the selected passkey's detail, and
/// handles deleting passkeys.
struct PasskeysView: View {
    /// The passkey awaiting delete confirmation.
    @State private var pendingDeletion: PasskeyItem?

    /// The passkeys and their selection.
    @Bindable var viewModel: PasskeysViewModel

    var body: some View {
        ListDetailContainer(selectedItem: viewModel.selectedItem, currentItem: item(withID:)) { openSheet in
            PasskeyList(viewModel: viewModel, pendingDeletion: $pendingDeletion, onOpen: openSheet)
        } detail: { item, isInSheet in
            PasskeyDetail(item: item, viewModel: viewModel, isInSheet: isInSheet)
        }
        .task(viewModel.refresh)
        .passkeyDeleteConfirmation(item: $pendingDeletion, perform: viewModel.delete)
    }
}

private extension PasskeysView {
    /// Returns the passkey with an identifier, or `nil` once it's deleted.
    func item(withID id: PasskeyItem.ID) -> PasskeyItem? {
        viewModel.items.first { $0.id == id }
    }
}
