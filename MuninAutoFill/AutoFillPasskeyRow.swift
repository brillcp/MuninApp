import SwiftUI

/// A row that shows a passkey's site icon, user name, and site.
struct AutoFillPasskeyRow: View {
    /// The passkey to show.
    let item: PasskeyItem
    /// The action that signs in with the passkey.
    let onChoose: () -> Void

    var body: some View {
        Button(action: onChoose) {
            HStack(spacing: DesignKit.Spacing.Primitive.s12) {
                WebsiteIcon(url: item.relyingParty, size: DesignKit.Spacing.Primitive.s32)
                VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s2) {
                    Text(item.userName)
                    Text(item.relyingParty)
                        #if os(iOS)
                        .font(.subheadline)
                        #endif
                        .foregroundStyle(.secondary)
                }
                Spacer()
            }
            .contentShape(.rect)
        }
        .buttonStyle(.plain)
    }
}
