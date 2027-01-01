import SwiftUI

/// A view that shows the passwords with a context menu and empty states, and
/// the list's navigation chrome: the title, the toolbar, the subscription and
/// AutoFill banners, the search field, and on macOS, the CSV drop target.
///
/// On macOS, Escape deselects the password to close its detail, and the search
/// field gains focus the first time the list appears after launch; ⌘F focuses
/// it again. On iOS, rows open the password's detail.
struct PasswordList: View {
    /// The gate that Edit and Delete go through, which asks to subscribe
    /// first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The width the macOS sidebar covers, which the rows start after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The clipboard that copy actions use.
    @Environment(\.clipboard) private var clipboard
    /// The app's layout. In the compact layout, rows open their detail in a
    /// sheet instead of selecting it.
    @Environment(\.appLayout) private var appLayout
    /// The AutoFill status, which shows a banner while AutoFill is off.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The import that reads a dropped CSV file, and whether one is running.
    @Environment(Importer.self) private var importer
    /// A Boolean value that indicates whether the search field has focus on macOS.
    @FocusState private var isSearchFocused: Bool
    /// The trigger that lets ⌘F focus the search field on macOS.
    @State private var searchFocusRequest = SearchFocusRequest()

    /// The passwords, selection, search text, and sort order.
    @Bindable var viewModel: PasswordsViewModel
    /// The item to delete, set by the context menu to request confirmation.
    @Binding var pendingDeletion: PasswordItem?
    /// The action that the context menu's Edit item performs.
    let onEdit: (PasswordItem) -> Void
    /// The action that opens a tapped password in a sheet, in the compact layout.
    let onOpen: (PasswordItem) -> Void
    /// The action that the toolbar's Create button performs.
    let onCreate: () -> Void
    /// The action that the toolbar's Import button performs.
    let onImport: () -> Void

    /// The list, whose rows animate when items are added, deleted, imported,
    /// or filtered. When sorted by title, rows are grouped into letter
    /// sections, with an A–Z index on iPhone. When sorted by date edited, the
    /// list is flat.
    var body: some View {
        List(selection: $viewModel.selection) {
            if viewModel.sections.isEmpty {
                ForEach(viewModel.visibleItems) { PasswordListRow(item: $0) }
            } else {
                ForEach(viewModel.sections) { section in
                    Section {
                        ForEach(section.items) { PasswordListRow(item: $0) }
                    } header: {
                        Text(verbatim: section.letter)
                            .padding(.leading, sidebarWidth)
                    }
                    #if os(iOS)
                    .sectionIndexLabel(section.letter)
                    #endif
                }
            }
        }
        .listStyle(.plain)
        .animation(DesignKit.Motion.listChange, value: viewModel.visibleItems.map(\.id))
        #if os(iOS)
        .listSectionIndexVisibility(appLayout == .compact ? .visible : .hidden)
        #else
        .alternatingRowBackgrounds(viewModel.visibleItems.isEmpty ? .disabled : .enabled)
        .onExitCommand { viewModel.selection = nil }
        #endif
        .contextMenu(forSelectionType: PasswordItem.ID.self) { ids in
            if ids.count == 1, let id = ids.first, let item = viewModel.items.first(where: { $0.id == id }) {
                Button("passwords.copyUsername", systemImage: DesignKit.Icon.username) {
                    clipboard.copy(item.username)
                }
                .disabled(item.username.isEmpty)
                .tint(.primary)
                Button("passwords.copyPassword", systemImage: DesignKit.Icon.copy) {
                    Task { await viewModel.copyPassword(item) }
                }
                .tint(.primary)
                Button("global.edit", systemImage: DesignKit.Icon.edit) {
                    gate.perform { onEdit(item) }
                }
                .tint(.primary)
                Divider()
                Button("global.delete", systemImage: DesignKit.Icon.delete, role: .destructive) {
                    gate.perform { pendingDeletion = item }
                }
                .tint(.red)
            }
        } primaryAction: { ids in
            open(ids)
        }
        .overlay {
            PasswordsEmptyState(
                errorMessage: viewModel.items.isEmpty ? viewModel.errorMessage : nil,
                isEmpty: viewModel.items.isEmpty,
                hasLoaded: viewModel.hasLoaded,
                searchText: viewModel.visibleItems.isEmpty ? viewModel.searchText : nil,
                onRetry: { Task { await viewModel.refresh() } }
            )
            .padding(.leading, sidebarWidth)
        }
        .leadingNavigationTitle("passwords.title", subtitle: Text(LocalizedKey("vault.subtitle", viewModel.items.count)), showsLockButton: true)
        .toolbar {
            PasswordsToolbar(
                viewModel: viewModel,
                isImportDisabled: !viewModel.hasLoaded || importer.progress != nil,
                onCreate: onCreate,
                onImport: onImport
            )
        }
        .safeAreaInset(edge: .bottom) {
            SubscriptionBanners {
                if autoFill.showsBanner {
                    AutoFillBanner()
                }
            }
        }
        .searchable(text: $viewModel.searchText, placement: .list, prompt: "passwords.search.prompt")
        #if os(macOS)
        .dropDestination(for: URL.self, action: importDroppedFile)
        .searchFocused($isSearchFocused)
        .focusedSceneValue(\.searchFocusRequest, searchFocusRequest)
        .onChange(of: searchFocusRequest.count, focusSearch)
        .task(focusSearchAtLaunch)
        #endif
        #if DEBUG
        .task(prepareDemoImport)
        #endif
    }
}

private extension PasswordList {
    #if os(macOS)
    /// A Boolean value that indicates whether the search field has been
    /// focused since the app launched.
    static var didFocusSearchAtLaunch = false

    /// Focuses the search field the first time the list appears after
    /// launch, but not when returning to it from another section.
    func focusSearchAtLaunch() {
        guard !Self.didFocusSearchAtLaunch else { return }
        Self.didFocusSearchAtLaunch = true
        isSearchFocused = true
    }

    /// Focuses the search field, for ⌘F.
    func focusSearch() {
        isSearchFocused = true
    }

    /// Reads a dropped CSV file and asks to import it, after the gate.
    func importDroppedFile(_ urls: [URL], _ location: CGPoint) -> Bool {
        guard let url = urls.first(where: { $0.pathExtension.lowercased() == "csv" }) else { return false }
        gate.perform { Task { await importer.prepare(fileAt: url) } }
        return true
    }
    #endif

    #if DEBUG
    /// Asks to import the demo vault, for the import screenshot; see ``DemoVault``.
    func prepareDemoImport() async {
        guard let url = DemoVault.importFile() else { return }
        await importer.prepare(fileAt: url)
    }
    #endif

    /// Opens the tapped password: in a sheet in the compact layout, otherwise by
    /// selecting it.
    func open(_ ids: Set<PasswordItem.ID>) {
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

/// A password row that selects its item; see ``SelectableRow``.
private struct PasswordListRow: View {
    /// The password to show.
    let item: PasswordItem

    var body: some View {
        SelectableRow(id: item.id) {
            PasswordItemRow(item: item)
        }
        .accessibilityIdentifier("passwords.row")
    }
}
