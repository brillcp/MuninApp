import Foundation

/// A clipboard that counts every copy as a use for ``ReviewPrompt``, then
/// copies with the clipboard it wraps.
nonisolated struct ReviewCountingClipboard: Clipboard {
    /// The clipboard that does the copying.
    let base: any Clipboard
    /// The prompt that counts the uses.
    let reviewPrompt: ReviewPrompt

    /// Copies text and counts a use.
    @MainActor func copy(_ string: String) {
        base.copy(string)
        reviewPrompt.recordUse()
    }

    /// Copies a sensitive value and counts a use.
    @MainActor func copySensitive(_ string: String) {
        base.copySensitive(string)
        reviewPrompt.recordUse()
    }

    /// Removes a copied sensitive value.
    @MainActor func clearSensitive() {
        base.clearSensitive()
    }
}
