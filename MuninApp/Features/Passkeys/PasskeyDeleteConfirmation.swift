import SwiftUI

/// A confirmation before deleting a passkey, noting that the site keeps it
/// registered until it's removed there.
struct PasskeyDeleteConfirmation: ViewModifier {
    /// The passkey awaiting confirmation, or `nil` for none.
    @Binding var item: PasskeyItem?
    /// The action that deletes the passkey.
    let onDelete: (PasskeyItem) -> Void

    func body(content: Content) -> some View {
        content
            .confirmationDialog("passkeys.delete.title", item: $item, titleVisibility: .visible) { item in
                Button(LocalizedKey("vault.delete.button", item.relyingParty), role: .destructive) {
                    onDelete(item)
                }
            } message: { item in
                Text(LocalizedKey("passkeys.delete.message", item.relyingParty))
            }
    }
}

extension View {
    /// Asks for confirmation before deleting a passkey; see ``PasskeyDeleteConfirmation``.
    ///
    /// - Parameters:
    ///   - item: The passkey awaiting confirmation, or `nil` for none.
    ///   - perform: The action that deletes the passkey.
    func passkeyDeleteConfirmation(item: Binding<PasskeyItem?>, perform: @escaping (PasskeyItem) -> Void) -> some View {
        modifier(PasskeyDeleteConfirmation(item: item, onDelete: perform))
    }
}
