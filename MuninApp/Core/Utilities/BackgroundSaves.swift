import Foundation

/// Saves that run in the background until they finish, so a model can cancel
/// them all at once, for example when the vault locks.
final class BackgroundSaves {
    /// The saves still running, keyed by an identifier for each.
    private var tasks: [UUID: Task<Void, Never>] = [:]
}

extension BackgroundSaves {
    /// Runs a save in the background and keeps it until it ends.
    ///
    /// - Parameter operation: The save.
    func run(_ operation: @escaping @MainActor () async -> Void) {
        let id = UUID()
        tasks[id] = Task { [weak self] in
            await operation()
            self?.tasks[id] = nil
        }
    }

    /// Cancels every save still running.
    func cancelAll() {
        tasks.values.forEach { $0.cancel() }
        tasks.removeAll()
    }
}
