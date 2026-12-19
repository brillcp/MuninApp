#if os(macOS)
import SwiftUI

/// A row in the menu bar's card list showing a card's name, last digits, and
/// copy buttons.
struct MenuBarCardRow: View {
    /// The card to show.
    let item: CardItem
    /// The field just copied from this row, if any.
    let copiedField: CardField?
    /// The action that copies the card number.
    let onCopyNumber: () -> Void
    /// The action that copies the security code.
    let onCopyCVV: () -> Void

    var body: some View {
        HStack(spacing: DesignKit.Spacing.Primitive.s12) {
            CardRow(name: item.name, lastDigits: item.lastDigits)
            Spacer()
            if copiedField != nil {
                Text("global.copied")
                    .font(.caption)
                    .foregroundStyle(.accent)
            }
            Button("cards.copyNumber", systemImage: DesignKit.Icon.cardNumber, action: onCopyNumber)
                .help(Text("cards.copyNumber"))
            Button("cards.copyCVV", systemImage: DesignKit.Icon.securityCode, action: onCopyCVV)
                .help(Text("cards.copyCVV"))
        }
        .labelStyle(.iconOnly)
        .buttonStyle(.borderless)
    }
}

#endif
