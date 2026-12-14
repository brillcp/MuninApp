import SwiftUI

/// Copies text for the app, clearing sensitive values such as passwords after
/// a while.
///
/// Views read it from the environment, and models receive it in their
/// initializer, so tests can pass their own. ``SystemClipboard`` uses the
/// system pasteboard.
@MainActor
protocol Clipboard: Sendable {
    /// Copies text that isn't sensitive, such as a username or a note.
    func copy(_ string: String)
    /// Copies a sensitive value, such as a password, and clears it after a while.
    func copySensitive(_ string: String)
    /// Removes a copied sensitive value if it's still on the clipboard, for
    /// example when the vault locks.
    func clearSensitive()
}

/// The clipboard backed by the system pasteboard; see ``Pasteboard``.
nonisolated struct SystemClipboard: Clipboard {
    /// Creates the system clipboard.
    init() {}

    /// Copies text to the system pasteboard.
    @MainActor func copy(_ string: String) {
        Pasteboard.copy(string)
    }

    /// Copies a sensitive value to the system pasteboard, cleared after
    /// ``Pasteboard/sensitiveLifetime``.
    @MainActor func copySensitive(_ string: String) {
        Pasteboard.copySensitive(string)
    }

    /// Removes the app's sensitive value from the system pasteboard.
    @MainActor func clearSensitive() {
        Pasteboard.clearSensitive()
    }
}

extension EnvironmentValues {
    /// The clipboard that views copy to.
    @Entry var clipboard: any Clipboard = SystemClipboard()
}
