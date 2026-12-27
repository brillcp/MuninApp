import SwiftUI

/// A view that shows a passkey's details and handles deleting it.
///
/// Delete asks for confirmation first. On iOS, the passkey's site and icon
/// are the navigation title. On iPhone, the view is presented in a sheet that
/// opens at half height and can be pulled up to full height, with a Close
/// button, and closes itself once the passkey is deleted. On macOS, the panel
/// has its own Close button in its header.
struct PasskeyDetail: View {
    /// The gate that Delete goes through, which asks to subscribe first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The action that closes the view when the passkey is deleted.
    @Environment(\.dismiss) private var dismiss
    /// The passkey awaiting delete confirmation.
    @State private var pendingDeletion: PasskeyItem?

    /// The passkey to show, or `nil` to show nothing.
    let item: PasskeyItem?
    /// The view model that deletes the passkey.
    let viewModel: PasskeysViewModel
    /// A Boolean value that indicates whether the view is presented in a sheet,
    /// with its own navigation bar and Close button. It closes itself when the
    /// passkey is deleted.
    var isInSheet = false

    var body: some View {
        if isInSheet {
            NavigationStack { detail }
                .presentationDetents([.medium, .large])
                .presentationBackground(.background)
                .scrollEdgeEffectStyle(.soft, for: .top)
        } else {
            detail
        }
    }
}

private extension PasskeyDetail {
    /// The inspector with its toolbar and delete confirmation.
    var detail: some View {
        Group {
            if let item {
                PasskeyInspector(item: item, onDelete: confirmDeletion)
                    .id(item.id)
            }
        }
        #if os(iOS)
        .leadingNavigationTitle(title, onCancel: cancelAction) { titleIcon }
        .tint(.primary)
        #else
        .safeAreaInset(edge: .top, spacing: DesignKit.Spacing.Primitive.s0) {
            HStack {
                PrimaryButton(systemImage: DesignKit.Icon.close, style: .clear, action: close)
                Spacer()
            }
            .padding([.horizontal, .top], DesignKit.Spacing.Primitive.s12)
        }
        .frame(width: 340)
        .frame(maxHeight: .infinity)
        .glassPanel()
        .padding(DesignKit.Spacing.Primitive.s12)
        .transition(.opacity.combined(with: .offset(x: DesignKit.Spacing.Primitive.s40)))
        #endif
        .passkeyDeleteConfirmation(item: $pendingDeletion, perform: viewModel.delete)
        .onChange(of: item == nil, itemRemoved)
    }
}

private extension PasskeyDetail {
    #if os(iOS)
    /// The passkey's site, the navigation title.
    var title: Text {
        Text(verbatim: item?.relyingParty ?? "")
    }

    /// The site's icon, beside the title.
    @ViewBuilder
    var titleIcon: some View {
        if let item {
            WebsiteIcon(url: item.relyingParty, size: DesignKit.Spacing.Primitive.s32)
        }
    }

    /// The Close button's action in a sheet, or `nil` for no Close button.
    var cancelAction: (() -> Void)? {
        guard isInSheet else { return nil }
        return { dismiss() }
    }
    #endif

    #if os(macOS)
    /// Closes the panel by deselecting the passkey.
    func close() {
        viewModel.selection = nil
    }
    #endif

    /// Asks for confirmation before deleting the passkey, after the gate.
    func confirmDeletion() {
        gate.perform { pendingDeletion = item }
    }

    /// Closes the sheet once the passkey is gone, when the view is in a sheet.
    func itemRemoved() {
        if isInSheet, item == nil { dismiss() }
    }
}
