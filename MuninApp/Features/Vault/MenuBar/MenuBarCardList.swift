#if os(macOS)
import SwiftUI

/// The menu bar's cards, sorted by name, each with Copy Card Number and Copy
/// Security Code buttons.
///
/// A copied number or security code is cleared from the clipboard after a minute.
struct MenuBarCardList: View {
    /// The view model that provides and copies the cards.
    @Environment(CardsViewModel.self) private var cardsModel

    /// The most recently copied field, used to show a brief Copied label.
    @State private var copied: CopiedField?

    /// The search text that filters the cards.
    let query: String

    var body: some View {
        List(filteredItems) { item in
            MenuBarCardRow(
                item: item,
                copiedField: copied?.id == item.id ? copied?.field : nil,
                onCopyNumber: { copy(.number, of: item) },
                onCopyCVV: { copy(.cvv, of: item) }
            )
            .listRowSeparatorTint(.secondary)
        }
        .listStyle(.sidebar)
        .overlay {
            if !cardsModel.hasLoaded {
                AccentSpinner(size: DesignKit.Spacing.Primitive.s24)
            } else if filteredItems.isEmpty {
                ContentUnavailableView.search(text: query)
            }
        }
        .task(loadIfNeeded)
    }
}

private extension MenuBarCardList {
    /// A field copied from a specific row.
    struct CopiedField: Equatable {
        /// The identifier of the row's card.
        let id: CardItem.ID
        /// The field that was copied.
        let field: CardField
    }

    /// The cards whose name or cardholder matches the search, sorted by name.
    var filteredItems: [CardItem] {
        let trimmed = query.trimmingCharacters(in: .whitespaces)
        let matching = trimmed.isEmpty ? cardsModel.items : cardsModel.items.filter {
            $0.name.localizedCaseInsensitiveContains(trimmed)
                || $0.holder.localizedCaseInsensitiveContains(trimmed)
        }
        return matching.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Loads the cards the first time the list appears after unlocking.
    func loadIfNeeded() async {
        guard !cardsModel.hasLoaded else { return }
        await cardsModel.refresh()
    }

    /// Decrypts and copies a card's number or security code, and shows Copied on its row.
    ///
    /// The value is cleared from the clipboard after a minute.
    func copy(_ field: CardField, of item: CardItem) {
        cardsModel.copySensitive(field == .number ? item.encryptedNumber : item.encryptedCVV, field: field)
        let copiedField = CopiedField(id: item.id, field: field)
        copied = copiedField
        Task {
            try? await Task.sleep(for: DesignKit.Motion.copiedFeedback)
            if copied == copiedField { copied = nil }
        }
    }
}

#endif
