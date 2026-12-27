import SwiftUI

/// A view that shows a passkey's site, user name, and dates.
///
/// Tapping the user name copies it. On macOS, the site's icon and name head
/// the form; on iOS, they're in the navigation title.
struct PasskeyInspector: View {
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard
    /// A counter that triggers a light haptic when incremented.
    @State private var hapticTaps = 0
    /// A Boolean value that indicates whether the user name was just copied,
    /// which briefly shows a “Copied” label.
    @State private var isUserNameCopied = false

    /// The passkey to display.
    let item: PasskeyItem
    /// Requests deletion of the passkey, typically after confirmation.
    let onDelete: () -> Void

    var body: some View {
        Form {
            #if os(macOS)
            Section {
                VStack(spacing: DesignKit.Spacing.Primitive.s16) {
                    WebsiteIcon(url: item.relyingParty, size: DesignKit.Spacing.Primitive.s72)
                    Text(item.relyingParty)
                        .font(.title2.weight(.semibold))
                        .multilineTextAlignment(.leading)
                        .textSelection(.enabled)
                }
                .frame(maxWidth: .infinity)
                .listRowBackground(Color.clear)
                .padding(.vertical, DesignKit.Spacing.Primitive.s8)
            }
            #endif

            Section {
                DetailRow(label: "password.field.username", isCopied: isUserNameCopied) {
                    Text(item.userName)
                } actions: {
                    Button("global.copy", systemImage: DesignKit.Icon.copy, action: copyUserName)
                }
                .onTapGesture(perform: copyUserName)
            }

            Section {
                LabeledContent("passkeys.field.created") {
                    Text(item.created, format: .dateTime)
                }
                LabeledContent("passkeys.field.lastUsed") {
                    Text(item.lastUsed, format: .dateTime)
                }
            }

            Section {
                Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive, action: delete)
                    .foregroundStyle(.red)
                    .tint(.red)
            }
        }
        .frame(maxHeight: .infinity)
        .formStyle(.grouped)
        .scrollContentBackground(.hidden)
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
        #if os(iOS)
        .background(Color(uiColor: .systemGroupedBackground).ignoresSafeArea())
        .tint(.accent)
        #endif
    }
}

private extension PasskeyInspector {
    /// Copies the user name and briefly shows “Copied” on its row.
    func copyUserName() {
        clipboard.copy(item.userName)
        hapticTaps += 1
        withAnimation(DesignKit.Motion.linear) { isUserNameCopied = true }
        Task {
            try? await Task.sleep(for: DesignKit.Motion.copiedFeedback)
            withAnimation(DesignKit.Motion.linear) { isUserNameCopied = false }
        }
    }

    /// Requests deletion with a light haptic.
    func delete() {
        hapticTaps += 1
        onDelete()
    }
}
