import SwiftUI

/// A list of two-factor codes.
///
/// Each row has a context menu to copy the code or delete the account. Rows
/// animate when accounts are added, deleted, or filtered by the search.
struct TwoFactorList: View {
    /// The gate that Delete goes through, which asks to subscribe first
    /// when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard

    /// The view model that provides the accounts.
    let viewModel: TwoFactorViewModel
    /// The clock shared by every row.
    let clock: TwoFactorClock
    /// The account awaiting delete confirmation, set by a row's Delete action.
    @Binding var pendingDeletion: VaultItem?

    var body: some View {
        List {
            ForEach(viewModel.visibleItems) { item in
                TwoFactorRow(account: item.account, clock: clock)
                    .padding(.leading, sidebarWidth)
                    .accessibilityIdentifier("codes.row")
                    .contextMenu {
                        Button("codes.copyCode", systemImage: DesignKit.Icon.copy) { clipboard.copy(item.account.code(at: .now)) }
                            .tint(.primary)
                        Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive) {
                            gate.perform { pendingDeletion = item }
                        }
                        .tint(.red)
                    }
            }
            if viewModel.undecryptableCount > 0 {
                Section {
                    undecryptableLabel
                        .padding(.leading, sidebarWidth)
                }
            }
        }
        #if os(macOS)
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        #endif
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
    }
}

private extension TwoFactorList {
    /// A label with the number of entries that couldn't be decrypted with the
    /// current vault key.
    var undecryptableLabel: some View {
        Label(LocalizedKey("codes.undecryptable", viewModel.undecryptableCount), systemImage: DesignKit.Icon.undecryptable)
            .font(.footnote)
            .foregroundStyle(.secondary)
    }
}
