import SwiftUI
import UniformTypeIdentifiers

/// A view that shows the password list and the selected password's detail,
/// and handles creating, editing, deleting, and importing passwords.
struct PasswordsView: View {
    /// The gate that Create and Import go through, which asks to sign in or
    /// subscribe first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The AutoFill status, which shows a banner while AutoFill is off.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The width the macOS sidebar covers, which the import progress starts
    /// after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The import that reads a picked or dropped CSV file.
    @Environment(Importer.self) private var importer
    @State private var isCreating = false
    /// The item being edited, with its password and note decrypted for the editor.
    @State private var editing: PasswordsViewModel.EditDraft?
    @State private var pendingDeletion: PasswordItem?
    @State private var isPickingImportFile = false
    /// A Boolean value that indicates whether the search field has focus on macOS.
    @FocusState private var isSearchFocused: Bool
    /// The trigger that lets ⌘F focus the search field on macOS.
    @State private var searchFocusRequest = SearchFocusRequest()
    /// A counter that toolbar buttons increment to play a light haptic.
    @State private var hapticTaps = 0

    /// The passwords and their selection.
    @Bindable var viewModel: PasswordsViewModel

    var body: some View {
        columns
            .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
            .task(viewModel.refresh)
            .onChange(of: autoFill.isEnabled, autoFillChanged)
            .sheet(isPresented: $isCreating) {
                PasswordEditorView { fields in
                    try viewModel.create(fields)
                }
            }
            .confirmationDialog("vault.delete.title", item: $pendingDeletion, titleVisibility: .visible) { item in
                Button(LocalizedKey("vault.delete.button", item.name), role: .destructive) {
                    viewModel.delete(item)
                }
            } message: { item in
                Text(LocalizedKey("vault.delete.message", item.name))
            }
            .sheet(item: $editing) { draft in
                PasswordEditorView(fields: draft.fields, isEditing: true) { fields in
                    try viewModel.update(draft.item, with: fields)
                }
            }
            .fileImporter(isPresented: $isPickingImportFile, allowedContentTypes: [.commaSeparatedText]) { result in
                if case .success(let url) = result { prepareImport(from: url) }
            }
            .overlay(alignment: .bottom) {
                if let progress = viewModel.importProgress {
                    ProgressView(value: Double(progress.done), total: Double(max(progress.total, 1))) {
                        Text(LocalizedKey("import.progress", progress.done, progress.total))
                    }
                    .padding()
                    .glassPanel()
                    .padding()
                    .padding(.leading, sidebarWidth)
                }
            }
    }
}

private extension PasswordsView {
    #if os(macOS)
    /// A Boolean value that indicates whether the search field has been
    /// focused since the app launched.
    static var didFocusSearchAtLaunch = false

    /// Focuses the search field the first time the vault appears after
    /// launch, but not when returning to it from another section.
    func focusSearchAtLaunch() {
        guard !Self.didFocusSearchAtLaunch else { return }
        Self.didFocusSearchAtLaunch = true
        isSearchFocused = true
    }
    #endif

    /// The list and the selected password's detail; see ``ListDetailContainer``.
    var columns: some View {
        ListDetailContainer(selectedItem: viewModel.selectedItem, currentItem: item(withID:), list: listColumn(openSheet:)) { item, isInSheet in
            PasswordDetail(item: item, viewModel: viewModel, isInSheet: isInSheet)
        }
    }

    /// Returns the password with an identifier, or `nil` once it's deleted.
    func item(withID id: PasswordItem.ID) -> PasswordItem? {
        viewModel.items.first { $0.id == id }
    }

    /// The list's navigation chrome: the title, the toolbar, and on macOS, the
    /// search field and CSV drop target.
    ///
    /// The search field gains focus when the vault unlocks, and ⌘F focuses it
    /// again. The list itself is ``PasswordList``.
    func listColumn(openSheet: @escaping (PasswordItem) -> Void) -> some View {
        PasswordList(
            viewModel: viewModel,
            pendingDeletion: $pendingDeletion,
            onEdit: startEditing,
            onOpen: openSheet
        )
        .leadingNavigationTitle("passwords.title", subtitle: Text(LocalizedKey("vault.subtitle", viewModel.items.count)), showsLockButton: true)
        .toolbar { toolbarContent }
        .safeAreaInset(edge: .bottom) {
            SubscriptionBanners {
                if autoFill.showsBanner {
                    AutoFillBanner()
                }
            }
        }
        .searchable(text: $viewModel.searchText, placement: .list, prompt: "vault.search.prompt")
        #if os(macOS)
        .dropDestination(for: URL.self) { urls, _ in
            guard let url = urls.first(where: { $0.pathExtension.lowercased() == "csv" }) else { return false }
            gate.perform { prepareImport(from: url) }
            return true
        }
        .searchFocused($isSearchFocused)
        .focusedSceneValue(\.searchFocusRequest, searchFocusRequest)
        .onChange(of: searchFocusRequest.count) { isSearchFocused = true }
        .task(focusSearchAtLaunch)
        #endif
        #if DEBUG
        .task(prepareDemoImport)
        #endif
    }

    /// The toolbar's buttons.
    ///
    /// On macOS, Create follows the title, and Import and Sort sit at the
    /// trailing edge; Edit and Delete live in the detail panel. On iOS, the
    /// toolbar shows Sort, Import, and Create. Lock sits beside the title.
    @ToolbarContentBuilder
    var toolbarContent: some ToolbarContent {
        #if os(macOS)
        ToolbarItem(placement: .primaryAction) { createButton }
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            importButton
        }
        ToolbarItem(placement: .primaryAction) { sortMenu }
        #else
        ToolbarItem(placement: .confirmationAction) { createButton }
        ToolbarItemGroup(placement: .secondaryAction) {
            importButton
            sortMenu
        }
        #endif
    }

    /// A menu that sorts the list by title or date edited, ascending or descending.
    var sortMenu: some View {
        Menu("vault.sort", systemImage: DesignKit.Icon.sort) {
            Picker("vault.sort", selection: $viewModel.sortColumn) {
                Label("vault.sort.title", systemImage: DesignKit.Icon.sortByTitle)
                    .tag(PasswordsViewModel.SortColumn.title)
                Label("vault.sort.dateEdited", systemImage: DesignKit.Icon.sortByDateEdited)
                    .tag(PasswordsViewModel.SortColumn.dateEdited)
            }
            .pickerStyle(.inline)
            Picker("vault.sort.direction", selection: $viewModel.sortDirection) {
                Label("vault.sort.ascending", systemImage: DesignKit.Icon.ascending)
                    .tag(SortOrder.forward)
                Label("vault.sort.descending", systemImage: DesignKit.Icon.descending)
                    .tag(SortOrder.reverse)
            }
            .pickerStyle(.inline)
        }
        .sensoryFeedback(.selection, trigger: viewModel.sortOrder)
    }

    /// A button that opens the New Password sheet (⌘N), after the gate.
    var createButton: some View {
        Button("vault.createItem", systemImage: DesignKit.Icon.createPassword, action: startCreating)
            .buttonStyle(.glassProminent)
            .keyboardShortcut("n")
    }

    /// Opens the New Password sheet, after the gate.
    func startCreating() {
        hapticTaps += 1
        gate.perform { isCreating = true }
    }

    /// A button that opens the CSV file picker, after the gate.
    ///
    /// The button is disabled until the vault loads and while an import runs.
    var importButton: some View {
        Button("import.button", systemImage: DesignKit.Icon.importFile, action: pickImportFile)
            .disabled(!viewModel.hasLoaded || viewModel.importProgress != nil)
    }

    /// Opens the CSV file picker, after the gate.
    func pickImportFile() {
        hapticTaps += 1
        gate.perform { isPickingImportFile = true }
    }

    /// Reads a CSV file and asks the user to confirm the import.
    func prepareImport(from url: URL) {
        Task { await importer.prepare(fileAt: url) }
    }

    #if DEBUG
    /// Asks to import the demo vault, for the import screenshot; see ``DemoVault``.
    func prepareDemoImport() {
        guard let url = DemoVault.importFile() else { return }
        prepareImport(from: url)
    }
    #endif

    /// Offers the vault's passwords to AutoFill once AutoFill is turned on.
    func autoFillChanged() {
        if autoFill.isEnabled == true { viewModel.offerAllToAutoFill() }
    }

    /// Decrypts the item's password and note and opens the editor with them.
    func startEditing(_ item: PasswordItem) {
        editing = viewModel.editDraft(for: item)
    }
}

/// A row that shows a password's website icon, name, and username.
struct PasswordItemRow: View {
    /// The item to display.
    let item: PasswordItem

    var body: some View {
        HStack(spacing: DesignKit.Row.spacing) {
            WebsiteIcon(url: item.url)
            VStack(alignment: .leading, spacing: DesignKit.Spacing.Primitive.s2) {
                Text(item.name)
                    .fontWeight(.semibold)
                if !item.username.isEmpty {
                    Text(item.username)
                        .foregroundStyle(.secondary)
                }
            }
            .font(DesignKit.Row.font)
        }
        .padding(.vertical, DesignKit.Row.verticalPadding)
    }
}
