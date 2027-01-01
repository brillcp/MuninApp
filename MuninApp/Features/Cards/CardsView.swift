import SwiftUI

/// A view that shows the card list and the selected card's detail, and
/// handles creating, editing, and deleting cards.
struct CardsView: View {
    /// The gate that New Card goes through, which asks to sign in or
    /// subscribe first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// A Boolean value that indicates whether the New Card sheet is presented.
    @State private var isCreating = false
    /// The card being edited, with every field decrypted for the editor.
    @State private var editing: CardsViewModel.EditDraft?
    /// The card awaiting delete confirmation.
    @State private var pendingDeletion: CardItem?
    /// A counter that toolbar buttons increment to play a light haptic.
    @State private var hapticTaps = 0

    /// The cards and their selection.
    @Bindable var viewModel: CardsViewModel

    var body: some View {
        ListDetailContainer(selectedItem: viewModel.selectedItem, currentItem: item(withID:)) { openSheet in
            CardList(
                viewModel: viewModel,
                pendingDeletion: $pendingDeletion,
                onEdit: startEditing,
                onOpen: openSheet,
                onCreate: startCreating
            )
        } detail: { item, isInSheet in
            CardDetail(item: item, viewModel: viewModel, isInSheet: isInSheet)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
        .task(viewModel.refresh)
        .sheet(isPresented: $isCreating) {
            CardEditorView { fields in
                try viewModel.create(fields)
            }
        }
        .sheet(item: $editing) { draft in
            CardEditorView(fields: draft.fields, isEditing: true) { fields in
                try viewModel.update(draft.item, with: fields)
            }
        }
        .confirmationDialog("cards.delete.title", item: $pendingDeletion, titleVisibility: .visible) { item in
            Button(LocalizedKey("vault.delete.button", item.name), role: .destructive) {
                viewModel.delete(item)
            }
        } message: { item in
            Text(LocalizedKey("vault.delete.message", item.name))
        }
    }
}

private extension CardsView {
    /// Returns the card with an identifier, or `nil` once it's deleted.
    func item(withID id: CardItem.ID) -> CardItem? {
        viewModel.items.first { $0.id == id }
    }

    /// Opens the New Card sheet, after the gate.
    func startCreating() {
        hapticTaps += 1
        gate.perform { isCreating = true }
    }

    /// Decrypts every field of the card and opens the editor with them.
    func startEditing(_ item: CardItem) {
        editing = viewModel.editDraft(for: item)
    }
}
