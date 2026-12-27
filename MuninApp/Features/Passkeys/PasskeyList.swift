import SwiftUI

/// A view that shows the passkeys with a context menu and empty states.
///
/// On macOS, Escape deselects the passkey to close its detail. On iOS, rows
/// open the detail in a sheet in the compact layout, and in the detail column
/// otherwise.
struct PasskeyList: View {
    /// The gate that Delete goes through, which asks to subscribe first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The app's layout. In the compact layout, rows open their detail in a
    /// sheet instead of selecting it.
    @Environment(\.appLayout) private var appLayout

    /// The passkeys, selection, and search text.
    @Bindable var viewModel: PasskeysViewModel
    /// The passkey to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: PasskeyItem?
    /// The action that opens a tapped passkey in a sheet, in the compact layout.
    var onOpen: (PasskeyItem) -> Void = { _ in }

    var body: some View {
        List(selection: $viewModel.selection) {
            ForEach(viewModel.visibleItems, content: row)
        }
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
        .contextMenu(forSelectionType: PasskeyItem.ID.self) { ids in
            if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive) {
                    gate.perform { pendingDeletion = item }
                }
                .tint(.red)
            }
        } primaryAction: { ids in
            open(ids)
        }
        .overlay {
            PasskeysEmptyState(
                errorMessage: viewModel.items.isEmpty ? viewModel.errorMessage : nil,
                isEmpty: viewModel.items.isEmpty,
                hasLoaded: viewModel.hasLoaded,
                searchText: viewModel.visibleItems.isEmpty ? viewModel.searchText : nil,
                onRetry: { Task { await viewModel.refresh() } }
            )
            .padding(.leading, sidebarWidth)
        }
        #if os(macOS)
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        .onExitCommand { viewModel.selection = nil }
        #endif
    }
}

private extension PasskeyList {
    /// A row that selects its passkey, which opens the detail in a sheet in a
    /// compact layout and shows it in its column otherwise.
    @ViewBuilder
    func row(_ item: PasskeyItem) -> some View {
        if opensInSheet {
            PasskeyRow(item: item)
                .contentShape(.rect)
        } else {
            NavigationLink(value: item.id) {
                PasskeyRow(item: item)
                    .padding(.leading, sidebarWidth)
            }
        }
    }

    /// Opens the tapped passkey: in a sheet in the compact layout, otherwise
    /// by selecting it.
    func open(_ ids: Set<PasskeyItem.ID>) {
        guard let id = ids.first else { return }
        if opensInSheet, let item = viewModel.items.first(where: { $0.id == id }) {
            onOpen(item)
        } else {
            viewModel.selection = id
        }
    }

    /// A Boolean value that indicates whether rows open their detail in a
    /// sheet, in the compact layout.
    var opensInSheet: Bool {
        appLayout == .compact
    }
}
