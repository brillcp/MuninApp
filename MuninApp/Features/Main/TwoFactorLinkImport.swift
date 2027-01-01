import SwiftUI

/// Adds the accounts from a 2FA setup link that opened the app, such as one
/// chosen under "Set Up Codes In" in the system settings.
///
/// It asks for confirmation after the gate, when the user can't make changes
/// yet, and explains why a link couldn't be read or added.
struct TwoFactorLinkImport: ViewModifier {
    /// The gate the confirmation goes through.
    @Environment(ProAccessGate.self) private var gate
    /// The 2FA accounts the link's accounts are added to.
    @Environment(TwoFactorViewModel.self) private var twoFactorModel
    /// Accounts from the link, awaiting confirmation.
    @State private var linkedAccounts: LinkedAccounts?
    /// The reason the link couldn't be added, shown in an alert.
    @State private var linkError: String?

    /// The link that opened the app, cleared once handled.
    @Binding var pendingLink: URL?
    /// A Boolean value that indicates whether the confirmation is showing, so
    /// other sheets can wait for it.
    @Binding var isConfirming: Bool
    /// The action that shows the 2FA list when a link is handled.
    let onOpen: () -> Void

    func body(content: Content) -> some View {
        content
            .onChange(of: pendingLink, initial: true, open)
            .onChange(of: linkedAccounts != nil) { _, isShowing in isConfirming = isShowing }
            .confirmationDialog("codes.link.title", item: $linkedAccounts, titleVisibility: .visible) { linked in
                Button("codes.link.add") { add(linked.accounts) }
            } message: { linked in
                Text(LocalizedKey("codes.link.message", linked.accounts.map(\.title).joined(separator: ", ")))
            }
            .alert("codes.link.failed", item: $linkError) { _ in
                Button("global.done") {}
            } message: { message in
                Text(message)
            }
    }
}

extension View {
    /// Adds the accounts from a 2FA setup link that opened the app; see ``TwoFactorLinkImport``.
    ///
    /// - Parameters:
    ///   - pendingLink: The link that opened the app, cleared once handled.
    ///   - isConfirming: Set while the confirmation is showing.
    ///   - onOpen: The action that shows the 2FA list when a link is handled.
    func twoFactorLinkImport(pendingLink: Binding<URL?>, isConfirming: Binding<Bool>, onOpen: @escaping () -> Void) -> some View {
        modifier(TwoFactorLinkImport(pendingLink: pendingLink, isConfirming: isConfirming, onOpen: onOpen))
    }
}

private extension TwoFactorLinkImport {
    /// Handles a pending link by showing the 2FA list and asking to add its
    /// accounts, after the gate.
    func open() {
        guard let url = pendingLink else { return }
        pendingLink = nil
        onOpen()
        gate.perform { confirm(url) }
    }

    /// Asks to add the accounts in a link, or explains why it can't be read.
    func confirm(_ url: URL) {
        do {
            linkedAccounts = LinkedAccounts(accounts: try OTPAuthParser.parse(url.absoluteString))
        } catch {
            linkError = error.localizedDescription
        }
    }

    /// Adds the confirmed accounts, skipping any that already exist.
    func add(_ accounts: [OTPAccount]) {
        Task {
            if !twoFactorModel.hasLoaded { await twoFactorModel.refresh() }
            do {
                try await twoFactorModel.add(accounts)
            } catch {
                linkError = error.muninDescription
            }
        }
    }
}

/// Accounts from a 2FA setup link, presented as a dialog item.
private struct LinkedAccounts: Identifiable {
    /// A unique identifier, so each link presents a new dialog.
    let id = UUID()
    /// The accounts in the link.
    let accounts: [OTPAccount]
}
