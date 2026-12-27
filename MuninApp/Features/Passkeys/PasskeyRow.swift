import SwiftUI

/// A row that shows a passkey's site icon, site, and user name.
struct PasskeyRow: View {
    /// The passkey to display.
    let item: PasskeyItem

    var body: some View {
        HStack(spacing: DesignKit.Row.spacing) {
            WebsiteIcon(url: item.relyingParty)
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s2) {
                Text(item.relyingParty)
                    .fontWeight(.semibold)
                if !item.userName.isEmpty {
                    Text(item.userName)
                        .foregroundStyle(.secondary)
                }
            }
            .font(DesignKit.Row.font)
        }
        .padding(.vertical, DesignKit.Row.verticalPadding)
    }
}
