import SwiftUI

/// A view that shows a password item's details and handles editing and
/// deleting it.
///
/// On iOS, Edit (⌘E) appears in the toolbar. On macOS, the panel has its own
/// Edit button in its header. Delete asks for confirmation first.
///
/// On iOS, the item's name and icon are the navigation title. On iPhone, the
/// view is presented in a sheet that opens at half height and can be pulled up
/// to full height, with a Close button, and closes itself once the item is
/// deleted.
struct PasswordDetail: View {
    /// The subscription state. While the vault is read-only, Edit shows the
    /// paywall and Delete is disabled.
    @Environment(SubscriptionManager.self) private var subscriptions
    @Environment(\.dismiss) private var dismiss
    /// The item being edited, with its password and note decrypted.
    @State private var editing: VaultViewModel.EditDraft?
    /// The item awaiting delete confirmation.
    @State private var pendingDeletion: PasswordItem?
    /// A counter incremented by Edit to trigger a light haptic.
    @State private var hapticTaps = 0

    /// The item to show, or `nil` to show nothing.
    let item: PasswordItem?
    /// The view model that decrypts, copies, edits, and deletes the item.
    let viewModel: VaultViewModel
    /// A Boolean value that indicates whether the view is presented in a sheet,
    /// with its own navigation bar and Close button. It closes itself when the
    /// item is deleted.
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

private extension PasswordDetail {
    /// The inspector with its toolbar, edit sheet, and delete confirmation.
    var detail: some View {
        Group {
            if let item {
                PasswordInspector(item: item, decrypt: decrypt, onCopyPassword: copyPassword, onDelete: confirmDeletion)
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
            PasswordEditorView(fields: draft.fields, isEditing: true) { fields in
                try viewModel.update(draft.item, with: fields)
            }
        }
        .confirmationDialog("vault.delete.title", item: $pendingDeletion, titleVisibility: .visible) { item in
            Button(LocalizedKey("vault.delete.button", item.name), role: .destructive) {
                viewModel.delete(item)
            }
        } message: { item in
            Text(LocalizedKey("vault.delete.message", item.name))
        }
        .onChange(of: item == nil, itemRemoved)
    }

    #if os(iOS)
    /// The item's name, the navigation title.
    var title: Text {
        Text(verbatim: item?.name ?? "")
    }

    /// The item's website icon, beside the title.
    @ViewBuilder
    var titleIcon: some View {
        if let item {
            WebsiteIcon(url: item.url, size: DesignKit.Spacing.Primitive.s32)
        }
    }

    /// The Close button's action in a sheet, or `nil` for no Close button.
    var cancelAction: (() -> Void)? {
        guard isInSheet else { return nil }
        return { dismiss() }
    }
    #endif

    /// Decrypts one of the item's fields for the inspector.
    func decrypt(_ ciphertext: String, field: PasswordField) throws -> String {
        try viewModel.decrypt(ciphertext, field: field)
    }

    /// Copies the password and updates the item's modification date.
    func copyPassword() {
        guard let item else { return }
        Task { await viewModel.copyPassword(item) }
    }

    #if os(macOS)
    /// Closes the panel by deselecting the item.
    func close() {
        viewModel.selection = nil
    }
    #endif

    /// Asks for confirmation before deleting the item.
    func confirmDeletion() {
        pendingDeletion = item
    }

    /// Decrypts the password and note, and opens the editor, or shows the
    /// paywall while the vault is read-only.
    func startEditing() {
        hapticTaps += 1
        guard !subscriptions.isReadOnly else {
            subscriptions.isPaywallPresented = true
            return
        }
        guard let item else { return }
        editing = viewModel.editDraft(for: item)
    }

    /// Closes the sheet once the item is gone, when the view is in a sheet.
    func itemRemoved() {
        if isInSheet, item == nil { dismiss() }
    }
}
