import AuthenticationServices
import Foundation
import Observation

/// An object that imports passwords, 2FA accounts, cards, and passkeys from a
/// CSV file or from another app, such as Apple Passwords.
///
/// It reads the items, compares them with what's stored, and once the user
/// confirms, adds the new ones. A CSV file holds passwords and 2FA secrets;
/// another app can also send cards and passkeys through credential exchange,
/// which the system performs without writing a file. ``ImportDialogs``
/// presents the confirmation and the result.
@Observable
final class Importer {
    /// The stores that imported items are compared with and added to.
    private let models: Models
    /// Receives the items of a credential exchange as CXF JSON.
    private let receive: (UUID) async throws -> Data

    /// Read items waiting for confirmation.
    var plan: Plan?
    /// The result: how many items were added, or why they couldn't be read.
    var message: String?
    /// The progress of a running import, or `nil` when none is running.
    private(set) var progress: Progress?

    /// Creates an importer.
    ///
    /// - Parameters:
    ///   - models: The stores that imported items are compared with and added to.
    ///   - receive: Receives the items of a credential exchange as CXF JSON;
    ///     by default, from the system.
    init(models: Models, receive: @escaping (UUID) async throws -> Data = Importer.receiveFromSystem) {
        self.models = models
        self.receive = receive
    }
}

// MARK: - Public functions
extension Importer {
    /// The new items of an import, and how many are skipped.
    struct Plan: Identifiable {
        /// Where the items come from, which decides the dialog's texts.
        enum Source {
            /// A CSV file the user picked or dropped.
            case file
            /// Another app, through credential exchange.
            case otherApp
        }

        /// The plan's unique identifier.
        let id = UUID()
        /// Where the items come from.
        let source: Source
        /// The new passwords.
        let passwords: [PasswordFields]
        /// The new 2FA accounts.
        let twoFactorAccounts: [OTPAccount]
        /// The new cards.
        let cards: [CardFields]
        /// The new passkeys.
        let passkeys: [ImportedPasskey]
        /// The number of passwords already stored.
        let duplicatePasswordCount: Int
        /// The number of items already stored or that Munin can't store.
        let skippedCount: Int

        /// A Boolean value that indicates whether there's nothing new to add.
        var isEmpty: Bool {
            passwords.isEmpty && twoFactorAccounts.isEmpty && cards.isEmpty && passkeys.isEmpty
        }
    }

    /// The progress of a running import, over every kind of item.
    struct Progress: Equatable {
        /// The number of items saved so far.
        let done: Int
        /// The number of items being imported.
        let total: Int
    }

    /// The stores that imported items are compared with and added to.
    struct Models {
        /// The passwords.
        let passwords: any PasswordImporting
        /// The 2FA accounts.
        let twoFactor: any TwoFactorAccountImporting
        /// The cards.
        let cards: any CardImporting
        /// The passkeys.
        let passkeys: any PasskeyImporting
    }

    /// Reads a CSV file in memory and asks the user to confirm the import.
    func prepare(fileAt url: URL) async {
        do {
            let isScoped = url.startAccessingSecurityScopedResource()
            defer { if isScoped { url.stopAccessingSecurityScopedResource() } }
            let parsed = try PasswordCSVParser.parse(try Data(contentsOf: url))
            await preparePlan(
                for: ImportedItems(passwords: parsed.passwords, twoFactorAccounts: parsed.twoFactorAccounts),
                source: .file
            )
        } catch {
            message = error.localizedDescription
        }
    }

    /// Receives the items of a credential exchange and asks the user to
    /// confirm the import.
    ///
    /// - Parameter token: The token from the credential exchange activity.
    func prepare(exchange token: UUID) async {
        do {
            let items = try CredentialExchangeParser.parse(try await receive(token))
            await preparePlan(for: items, source: .otherApp)
        } catch {
            message = Localized("exchange.error") + "\n\n" + error.muninDescription
        }
    }

    /// Adds the plan's passwords, 2FA accounts, cards, and passkeys, updating
    /// ``progress`` as each is saved, and reports how many of each were
    /// added, followed by any errors.
    func run(_ plan: Plan) async {
        let total = plan.passwords.count + plan.twoFactorAccounts.count + plan.cards.count + plan.passkeys.count
        var offset = 0
        progress = Progress(done: 0, total: total)
        defer { progress = nil }
        /// Reports the items saved so far in the current step.
        func report(_ done: Int) {
            progress = Progress(done: offset + done, total: total)
        }
        var failures: [String] = []

        let passwords = await models.passwords.add(plan.passwords, progress: report)
        offset += plan.passwords.count
        var codes = 0
        if !plan.twoFactorAccounts.isEmpty {
            do { codes = try await models.twoFactor.add(plan.twoFactorAccounts) } catch { failures.append(error.muninDescription) }
            report(plan.twoFactorAccounts.count)
            offset += plan.twoFactorAccounts.count
        }
        var cards = 0
        if !plan.cards.isEmpty {
            do { cards = try await models.cards.add(plan.cards, progress: report) } catch { failures.append(error.muninDescription) }
            offset += plan.cards.count
        }
        var passkeys = 0
        if !plan.passkeys.isEmpty {
            do { passkeys = try await models.passkeys.add(plan.passkeys, progress: report) } catch { failures.append(error.muninDescription) }
        }
        let summary = switch plan.source {
        case .file where plan.twoFactorAccounts.isEmpty:
            Localized("import.done.message", passwords)
        case .file:
            Localized("import.done.messageWithCodes", passwords, codes)
        case .otherApp:
            Localized("exchange.done.message", passwords, codes, cards, passkeys)
        }
        message = ([summary] + failures).joined(separator: "\n\n")
    }

    /// Forgets read items and the last result, for example when the vault locks.
    func clear() {
        plan = nil
        message = nil
    }

    /// Receives the items of a credential exchange from the system, encoded as CXF JSON.
    static func receiveFromSystem(token: UUID) async throws -> Data {
        try JSONEncoder().encode(try await ASCredentialImportManager().importCredentials(token: token))
    }
}

// MARK: - Private functions
private extension Importer {
    /// Compares read items with what's stored and asks the user to confirm
    /// adding the new ones.
    ///
    /// Lists that haven't loaded yet load first, so duplicates are found.
    func preparePlan(for items: ImportedItems, source: Plan.Source) async {
        await loadIfNeeded(for: items)
        let passwords = models.passwords.newItems(in: items.passwords)
        let codes = models.twoFactor.newAccounts(in: items.twoFactorAccounts)
        let cards = models.cards.newCards(in: items.cards)
        let passkeys = models.passkeys.newPasskeys(in: items.passkeys)
        let duplicatePasswords = items.passwords.count - passwords.count
        plan = Plan(
            source: source,
            passwords: passwords,
            twoFactorAccounts: codes,
            cards: cards,
            passkeys: passkeys,
            duplicatePasswordCount: duplicatePasswords,
            skippedCount: items.skipped
                + duplicatePasswords
                + items.twoFactorAccounts.count - codes.count
                + items.cards.count - cards.count
                + items.passkeys.count - passkeys.count
        )
    }

    /// Loads the lists that the items are compared with, if they haven't loaded yet.
    func loadIfNeeded(for items: ImportedItems) async {
        if !models.passwords.hasLoaded { await models.passwords.refresh() }
        if !items.twoFactorAccounts.isEmpty, !models.twoFactor.hasLoaded { await models.twoFactor.refresh() }
        if !items.cards.isEmpty, !models.cards.hasLoaded { await models.cards.refresh() }
        if !items.passkeys.isEmpty, !models.passkeys.hasLoaded { await models.passkeys.refresh() }
    }
}
