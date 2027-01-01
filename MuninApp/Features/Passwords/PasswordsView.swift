import SwiftUI
import UniformTypeIdentifiers

/// A view that shows the password list and the selected password's detail,
/// and handles creating, editing, deleting, and importing passwords.
struct PasswordsView: View {
    /// The gate that Create and Import go through, which asks to sign in or
    /// subscribe first when needed.
    @Environment(ProAccessGate.self) private var gate
    /// The AutoFill status, whose change to on offers every password to AutoFill.
    @Environment(AutoFillSetup.self) private var autoFill
    /// The width the macOS sidebar covers, which the import progress starts
    /// after.
    @Environment(\.sidebarWidth) private var sidebarWidth
    /// The import that reads a picked CSV file, and shows its progress.
    @Environment(Importer.self) private var importer
    /// A Boolean value that indicates whether the New Password sheet is presented.
    @State private var isCreating = false
    /// The item being edited, with its password and note decrypted for the editor.
    @State private var editing: PasswordsViewModel.EditDraft?
    /// The item awaiting delete confirmation.
    @State private var pendingDeletion: PasswordItem?
    /// A Boolean value that indicates whether the CSV file picker is presented.
    @State private var isPickingImportFile = false
    /// A counter that toolbar buttons increment to play a light haptic.
    @State private var hapticTaps = 0

    /// The passwords and their selection.
    @Bindable var viewModel: PasswordsViewModel

    var body: some View {
        ListDetailContainer(selectedItem: viewModel.selectedItem, currentItem: item(withID:)) { openSheet in
            PasswordList(
                viewModel: viewModel,
                pendingDeletion: $pendingDeletion,
                onEdit: startEditing,
                onOpen: openSheet,
                onCreate: startCreating,
                onImport: pickImportFile
            )
        } detail: { item, isInSheet in
            PasswordDetail(item: item, viewModel: viewModel, isInSheet: isInSheet)
        }
        .sensoryFeedback(.impact(weight: .light), trigger: hapticTaps)
        .task(viewModel.refresh)
        .onChange(of: autoFill.isEnabled, autoFillChanged)
        .sheet(isPresented: $isCreating) {
            PasswordEditorView { fields in
                try viewModel.create(fields)
            }
        }
        .confirmationDialog("passwords.delete.title", item: $pendingDeletion, titleVisibility: .visible) { item in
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
        .fileImporter(isPresented: $isPickingImportFile, allowedContentTypes: [.commaSeparatedText], onCompletion: importPickedFile)
        .overlay(alignment: .bottom) {
            if let progress = importer.progress {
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
    /// Returns the password with an identifier, or `nil` once it's deleted.
    func item(withID id: PasswordItem.ID) -> PasswordItem? {
        viewModel.items.first { $0.id == id }
    }

    /// Opens the New Password sheet, after the gate.
    func startCreating() {
        hapticTaps += 1
        gate.perform { isCreating = true }
    }

    /// Opens the CSV file picker, after the gate.
    func pickImportFile() {
        hapticTaps += 1
        gate.perform { isPickingImportFile = true }
    }

    /// Reads a picked CSV file and asks the user to confirm the import.
    func importPickedFile(_ result: Result<URL, any Error>) {
        guard case .success(let url) = result else { return }
        Task { await importer.prepare(fileAt: url) }
    }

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
