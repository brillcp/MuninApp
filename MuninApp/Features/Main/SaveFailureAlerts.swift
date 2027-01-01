import SwiftUI

/// Explains why a create, edit, or delete of a password, card, or passkey
/// couldn't be saved to the server. The change, already shown, is reverted.
struct SaveFailureAlerts: ViewModifier {
    /// The passwords model.
    @Environment(PasswordsViewModel.self) private var passwordsModel
    /// The cards model.
    @Environment(CardsViewModel.self) private var cardsModel
    /// The passkeys model.
    @Environment(PasskeysViewModel.self) private var passkeysModel

    func body(content: Content) -> some View {
        @Bindable var passwordsModel = passwordsModel
        @Bindable var cardsModel = cardsModel
        @Bindable var passkeysModel = passkeysModel
        content
            .alert("vault.saveFailed.title", item: $passwordsModel.failureMessage) { _ in
                Button("global.done") {}
            } message: { message in
                Text(message)
            }
            .alert("vault.saveFailed.title", item: $cardsModel.failureMessage) { _ in
                Button("global.done") {}
            } message: { message in
                Text(message)
            }
            .alert("vault.saveFailed.title", item: $passkeysModel.failureMessage) { _ in
                Button("global.done") {}
            } message: { message in
                Text(message)
            }
    }
}

extension View {
    /// Explains why a change couldn't be saved; see ``SaveFailureAlerts``.
    func saveFailureAlerts() -> some View {
        modifier(SaveFailureAlerts())
    }
}
