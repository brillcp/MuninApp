import SwiftUI

/// Starts the import of items that another app, such as Apple Passwords,
/// sent through credential exchange, once the vault is unlocked.
///
/// The import goes through the gate, the same as an import from a file, and
/// ``ImportDialogs`` asks for confirmation.
struct CredentialExchangeImport: ViewModifier {
    /// The gate the import goes through.
    @Environment(ProAccessGate.self) private var gate
    /// The import that receives the items.
    @Environment(Importer.self) private var importer

    /// The token of the exchange that opened the app, cleared once handled.
    @Binding var pendingToken: UUID?
    /// The action that shows the password list when an exchange is handled.
    let onOpen: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: pendingToken, initial: true, open)
    }
}

extension View {
    /// Starts the import of items another app sent; see ``CredentialExchangeImport``.
    ///
    /// - Parameters:
    ///   - pendingToken: The token of the exchange, cleared once handled.
    ///   - onOpen: The action that shows the password list when an exchange is handled.
    func credentialExchangeImport(pendingToken: Binding<UUID?>, onOpen: @escaping () -> Void) -> some View {
        modifier(CredentialExchangeImport(pendingToken: pendingToken, onOpen: onOpen))
    }
}

private extension CredentialExchangeImport {
    /// Receives the pending exchange's items after the gate.
    func open() {
        guard let token = pendingToken else { return }
        pendingToken = nil
        onOpen()
        gate.perform {
            Task { await importer.prepare(exchange: token) }
        }
    }
}
