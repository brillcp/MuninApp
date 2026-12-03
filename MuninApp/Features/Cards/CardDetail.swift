import SwiftUI

/// A view that shows a stored card's details and handles editing and
/// deleting it.
///
/// On iOS, Edit (⌘E) appears in the toolbar. On macOS, the panel has its own
/// Edit button in its header. Delete asks for confirmation first.
///
/// On iOS, the card's name and icon are the navigation title. On iPhone, the
/// view is presented in a sheet that opens at half height and can be pulled up
/// to full height, with a Close button, and closes itself once the card is
/// deleted.
struct CardDetail: View {
    /// The subscription state. While the vault is read-only, Edit shows the
    /// paywall and Delete is disabled.
    @Environment(SubscriptionManager.self) private var subscriptions
    /// The action that closes the view when the card is deleted.
    @Environment(\.dismiss) private var dismiss
    /// The card being edited, with every field decrypted.
    @State private var editing: CardsViewModel.EditDraft?
    /// The card awaiting delete confirmation.
    @State private var pendingDeletion: CardItem?
    /// A counter incremented by Edit to trigger a light haptic.
    @State private var hapticTaps = 0

    /// The card to show, or `nil` to show nothing.
    let item: CardItem?
    /// The view model that decrypts, copies, edits, and deletes the card.
    let viewModel: CardsViewModel
    /// A Boolean value that indicates whether the view is presented in a sheet,
    /// with its own navigation bar and Close button. It closes itself when the
    /// card is deleted.
    var isInSheet = false

    var body: some View {
        if isInSheet {
            NavigationStack { detail }
                .presentationDetents([.medium, .large])
                .presentationBackground(.background)
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            detail
        }
    }
}

private extension CardDetail {
    /// The inspector with its toolbar, edit sheet, and delete confirmation.
    var detail: some View {
        Group {
            if let item {
                CardInspector(item: item, decrypt: decrypt, onCopySensitive: viewModel.copySensitive, onDelete: confirmDeletion)
                    .id(item.id)
            }
        }
        #if os(iOS)
        .leadingNavigationTitle(title, onCancel: cancelAction) { titleIcon }
        .toolbar {
            ToolbarItem(placement: .primaryAction) {
                Button("global.edit", systemImage: DesignKit.Icon.edit, action: startEditing)
                    .disabled(item == nil)
                    .keyboardShortcut("e")
            }
        }
        .tint(.primary)
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
        #else
        .safeAreaInset(edge: .top, spacing: DesignKit.Spacing.Primitive.s0) {
            HStack {
                LockButton(systemImage: DesignKit.Icon.close, style: .clear, action: close)
                Spacer()
                LockButton(systemImage: DesignKit.Icon.edit, style: .clear, action: startEditing)
                    .keyboardShortcut("e")
            }
            .padding([.horizontal, .top], DesignKit.Spacing.Primitive.s12)
        }
        .frame(width: 340)
        .frame(maxHeight: .infinity)
        .glassPanel()
        .padding(DesignKit.Spacing.Primitive.s12)
        .transition(.opacity.combined(with: .offset(x: DesignKit.Spacing.Primitive.s40)))
        #endif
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
        .onChange(of: item == nil, itemRemoved)
    }
}

private extension CardDetail {
    #if os(iOS)
    /// The card's name, the navigation title.
    var title: Text {
        Text(verbatim: item?.name ?? "")
    }

    /// The card symbol, beside the title.
    @ViewBuilder
    var titleIcon: some View {
        if item != nil {
            Image(systemName: DesignKit.Icon.cards)
                .font(.title3)
                .foregroundStyle(.tint)
        }
    }

    /// The Close button's action in a sheet, or `nil` for no Close button.
    var cancelAction: (() -> Void)? {
        guard isInSheet else { return nil }
        return { dismiss() }
    }
    #endif

    /// Decrypts one of the card's fields for the inspector.
    func decrypt(_ ciphertext: String, field: CardField) throws -> String {
        try viewModel.decrypt(ciphertext, field: field)
    }

    #if os(macOS)
    /// Closes the panel by deselecting the card.
    func close() {
        viewModel.selection = nil
    }
    #endif

    /// Asks for confirmation before deleting the card.
    func confirmDeletion() {
        pendingDeletion = item
    }

    /// Decrypts every field and opens the editor, or shows the paywall while
    /// the vault is read-only.
    func startEditing() {
        hapticTaps += 1
        guard !subscriptions.isReadOnly else {
            subscriptions.isPaywallPresented = true
            return
        }
        guard let item else { return }
        editing = viewModel.editDraft(for: item)
    }

    /// Closes the sheet once the card is gone, when the view is in a sheet.
    func itemRemoved() {
        if isInSheet, item == nil { dismiss() }
    }
}
