import SwiftUI

/// The confirmation before an import, and its result, for imports from a CSV
/// file and from another app; see ``Importer``.
///
/// A CSV import reminds the user to delete the file afterward, since it holds
/// passwords in plain text. An import from another app never writes a file.
struct ImportDialogs: ViewModifier {
    /// The import in progress.
    @Environment(Importer.self) private var importer

    func body(content: Content) -> some View {
        @Bindable var importer = importer
        content
            .confirmationDialog(title, item: $importer.plan, titleVisibility: .visible) { plan in
                Button(buttonTitle(for: plan)) { run(plan) }
                    .disabled(plan.isEmpty)
            } message: { plan in
                Text(message(for: plan))
            }
            .alert("import.title", item: $importer.message) { _ in
                Button("global.done") {}
            } message: { message in
                Text(message)
            }
    }
}

extension View {
    /// Presents the confirmation before an import, and its result; see ``ImportDialogs``.
    func importDialogs() -> some View {
        modifier(ImportDialogs())
    }
}

private extension ImportDialogs {
    /// The confirmation's title, which depends on where the items come from.
    var title: LocalizedStringKey {
        importer.plan?.source == .otherApp ? "exchange.confirm.title" : "import.confirm.title"
    }

    /// The confirm button's title.
    func buttonTitle(for plan: Importer.Plan) -> LocalizedStringKey {
        plan.source == .file && plan.twoFactorAccounts.isEmpty
            ? LocalizedKey("import.confirm.button", plan.passwords.count)
            : "import.confirm.buttonAll"
    }

    /// The confirmation's message: what will be added and skipped.
    func message(for plan: Importer.Plan) -> LocalizedStringKey {
        switch plan.source {
        case .file where plan.twoFactorAccounts.isEmpty:
            LocalizedKey("import.confirm.message", plan.passwords.count, plan.duplicatePasswordCount)
        case .file:
            LocalizedKey("import.confirm.messageWithCodes", plan.passwords.count, plan.twoFactorAccounts.count, plan.duplicatePasswordCount)
        case .otherApp:
            LocalizedKey(
                "exchange.confirm.message",
                plan.passwords.count,
                plan.twoFactorAccounts.count,
                plan.cards.count,
                plan.passkeys.count,
                plan.skippedCount
            )
        }
    }

    /// Imports the confirmed plan.
    func run(_ plan: Importer.Plan) {
        Task { await importer.run(plan) }
    }
}
