#if os(macOS)
import SwiftUI

/// The menu bar's 2FA codes, in the order the 2FA section shows them.
///
/// Each row shows the current code and its countdown, and clicking it copies the code.
struct MenuBarCodeList: View {
    /// The view model that provides the accounts.
    @Environment(TwoFactorViewModel.self) private var codesModel

    /// The clock shared by every row.
    @State private var clock = TwoFactorClock()

    /// The search text that filters the accounts.
    let query: String

    var body: some View {
        List(filteredItems) { item in
            TwoFactorRow(account: item.account, clock: clock)
                .listRowSeparatorTint(.secondary)
        }
        .listStyle(.sidebar)
        .overlay {
            if !codesModel.hasLoaded {
                AccentSpinner(size: DesignKit.Spacing.Primitive.s24)
            } else if filteredItems.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .task(clock.run)
        .task(loadIfNeeded)
    }
}

private extension MenuBarCodeList {
    /// The accounts whose issuer or account name matches the search, or every
    /// account while the search is empty.
    var filteredItems: [VaultItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        guard !trimmed.isEmpty else { return codesModel.items }
        return codesModel.items.filter {
            $0.account.title.localizedCaseInsensitiveContains(trimmed)
                || ($0.account.subtitle?.localizedCaseInsensitiveContains(trimmed) ?? false)
        }
    }

    /// Loads the accounts the first time the list appears after unlocking.
    func loadIfNeeded() async {
        guard !codesModel.hasLoaded else { return }
        await codesModel.refresh()
    }
}

#endif
