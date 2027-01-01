import SwiftUI

/// The password list's toolbar.
///
/// On macOS, Create follows the title, and Import and Sort sit at the
/// trailing edge; Edit and Delete live in the detail panel. On iOS, the
/// toolbar shows Sort, Import, and Create. Lock sits beside the title.
struct PasswordsToolbar: ToolbarContent {
    /// The passwords, whose sort order the Sort menu changes.
    @Bindable var viewModel: PasswordsViewModel
    /// A Boolean value that indicates whether Import is disabled, until the
    /// passwords load and while an import runs.
    let isImportDisabled: Bool
    /// The action that opens the New Password sheet (⌘N), after the gate.
    let onCreate: () -> Void
    /// The action that opens the CSV file picker, after the gate.
    let onImport: () -> Void

    var body: some ToolbarContent {
        #if os(macOS)
        ToolbarItem(placement: .primaryAction) {
            PasswordCreateButton(action: onCreate)
        }
        ToolbarSpacer(.flexible, placement: .primaryAction)
        ToolbarItemGroup(placement: .primaryAction) {
            PasswordImportButton(isDisabled: isImportDisabled, action: onImport)
        }
        ToolbarItem(placement: .primaryAction) {
            PasswordSortMenu(viewModel: viewModel)
        }
        #else
        ToolbarItem(placement: .confirmationAction) {
            PasswordCreateButton(action: onCreate)
        }
        ToolbarItemGroup(placement: .secondaryAction) {
            PasswordImportButton(isDisabled: isImportDisabled, action: onImport)
            PasswordSortMenu(viewModel: viewModel)
        }
        #endif
    }
}

/// A button that opens the New Password sheet (⌘N).
private struct PasswordCreateButton: View {
    /// The action that opens the sheet.
    let action: () -> Void

    var body: some View {
        Button("passwords.createItem", systemImage: DesignKit.Icon.createPassword, action: action)
            .buttonStyle(.glassProminent)
            .keyboardShortcut("n")
    }
}

/// A button that opens the CSV file picker.
private struct PasswordImportButton: View {
    /// A Boolean value that indicates whether the button is disabled.
    let isDisabled: Bool
    /// The action that opens the picker.
    let action: () -> Void

    var body: some View {
        Button("import.button", systemImage: DesignKit.Icon.importFile, action: action)
            .disabled(isDisabled)
    }
}

/// A menu that sorts the list by title or date edited, ascending or descending.
private struct PasswordSortMenu: View {
    /// The passwords, whose sort order the menu changes.
    @Bindable var viewModel: PasswordsViewModel

    var body: some View {
        Menu("passwords.sort", systemImage: DesignKit.Icon.sort) {
            Picker("passwords.sort", selection: $viewModel.sortColumn) {
                Label("passwords.sort.title", systemImage: DesignKit.Icon.sortByTitle)
                    .tag(PasswordsViewModel.SortColumn.title)
                Label("passwords.sort.dateEdited", systemImage: DesignKit.Icon.sortByDateEdited)
                    .tag(PasswordsViewModel.SortColumn.dateEdited)
            }
            .pickerStyle(.inline)
            Picker("passwords.sort.direction", selection: $viewModel.sortDirection) {
                Label("passwords.sort.ascending", systemImage: DesignKit.Icon.ascending)
                    .tag(SortOrder.forward)
                Label("passwords.sort.descending", systemImage: DesignKit.Icon.descending)
                    .tag(SortOrder.reverse)
            }
            .pickerStyle(.inline)
        }
        .sensoryFeedback(.selection, trigger: viewModel.sortOrder)
    }
}
