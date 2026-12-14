import Foundation

/// An object that encrypts and uploads many password items at once, a few at
/// a time, for an import.
struct PasswordUploader {
    /// The number of items uploaded at the same time.
    private static let concurrency = 4

    /// The API that stores the items.
    let api: any PasswordsAPI

    /// The items an upload saved before one failed, and the failure.
    nonisolated struct Failure: Error {
        /// The items saved before the failure.
        let saved: [PasswordItem]
        /// The error that stopped the upload.
        let error: any Error
    }

    /// Encrypts and uploads rows, a few at a time, reporting progress as each
    /// finishes. Stops at the first failure.
    ///
    /// - Parameters:
    ///   - rows: The items to upload.
    ///   - vault: The unlocked vault whose key encrypts them.
    ///   - progress: Called with the number saved so far after each one.
    /// - Returns: The saved items, in the order they finished.
    /// - Throws: A ``Failure`` with the items saved before the first error, or
    ///   an error if a row can't be encrypted.
    func upload(_ rows: [PasswordFields], vault: UnlockedVault, progress: (Int) -> Void) async throws -> [PasswordItem] {
        let bodies = try rows.map { try VaultDecoder.seal($0, vault: vault) }
        let api = api
        var saved: [PasswordItem] = []
        var firstError: (any Error)?
        await withTaskGroup(of: Result<PasswordItem, any Error>.self) { group in
            var next = 0
            func addNext() {
                guard next < rows.count else { return }
                let (fields, body) = (rows[next], bodies[next])
                next += 1
                group.addTask {
                    do {
                        return .success(VaultDecoder.passwordItem(from: try await api.createPassword(body), fields: fields))
                    } catch {
                        return .failure(error)
                    }
                }
            }
            for _ in 0..<Self.concurrency { addNext() }
            for await result in group {
                switch result {
                case .success(let item):
                    saved.append(item)
                    progress(saved.count)
                    if firstError == nil { addNext() }
                case .failure(let error):
                    if firstError == nil {
                        firstError = error
                        group.cancelAll()
                    }
                }
            }
        }
        if let firstError { throw Failure(saved: saved, error: firstError) }
        return saved
    }
}
