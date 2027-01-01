import AuthenticationServices
import Foundation
import Observation

/// An object that imports the items another app, such as Apple Passwords,
/// sends through credential exchange.
///
/// It receives the items, compares them with what's stored, and once the
/// user confirms, adds the new passwords, 2FA accounts, cards, and passkeys.
@Observable
final class CredentialExchangeImporter {
    /// Received items waiting for confirmation.
    var plan: Plan?
    /// The result: how many items were added, or why they couldn't be received.
    var message: String?
}

// MARK: - Public functions
extension CredentialExchangeImporter {
    /// The new items of an export, and how many are skipped.
    struct Plan: Identifiable {
        /// The plan's unique identifier.
        let id = UUID()
        /// The new passwords and 2FA accounts.
        let passwords: PasswordsViewModel.ImportPlan
        /// The new cards.
        let cards: [CardFields]
        /// The new passkeys.
        let passkeys: [ImportedPasskey]
        /// The number of items already stored or that Munin can't store.
        let skippedCount: Int

        /// A Boolean value that indicates whether there's nothing new to add.
        var isEmpty: Bool {
            passwords.newItems.isEmpty && passwords.twoFactorAccounts.isEmpty && cards.isEmpty && passkeys.isEmpty
        }
    }

    /// Receives the items of an export and asks the user to confirm the import.
    ///
    /// Lists that haven't loaded yet load first, so duplicates are found.
    ///
    /// - Parameters:
    ///   - token: The token from the credential exchange activity.
    ///   - models: The models that compare and store each kind of item.
    func prepare(token: UUID, models: Models) async {
        let parsed: CredentialExchangeParser.Import
        do {
            let data = try await ASCredentialImportManager().importCredentials(token: token)
            parsed = try CredentialExchangeParser.parse(try JSONEncoder().encode(data))
        } catch {
            message = Localized("exchange.error") + "\n\n" + error.muninDescription
            return
        }
        await models.loadIfNeeded()
        let newAccounts = models.twoFactor.newAccounts(in: parsed.twoFactorAccounts)
        let passwords = models.vault.planImport(parsed.passwords, twoFactorAccounts: newAccounts)
        let cards = models.cards.newCards(in: parsed.cards)
        let passkeys = models.passkeys.newPasskeys(in: parsed.passkeys)
        let skipped = parsed.skipped
            + passwords.duplicateCount
            + parsed.twoFactorAccounts.count - newAccounts.count
            + parsed.cards.count - cards.count
            + parsed.passkeys.count - passkeys.count
        plan = Plan(passwords: passwords, cards: cards, passkeys: passkeys, skippedCount: skipped)
    }

    /// Imports the plan's passwords, 2FA accounts, cards, and passkeys, and
    /// reports how many of each were added.
    ///
    /// - Parameters:
    ///   - plan: The confirmed plan.
    ///   - models: The models that store each kind of item.
    func run(_ plan: Plan, models: Models) async {
        var failures: [String] = []
        let passwords = await models.vault.runImport(plan.passwords)
        var codes = 0
        do {
            codes = try await models.twoFactor.add(plan.passwords.twoFactorAccounts)
        } catch {
            failures.append(error.muninDescription)
        }
        var cards = 0
        do {
            for card in plan.cards {
                try models.cards.create(card)
                cards += 1
            }
        } catch {
            failures.append(error.muninDescription)
        }
        var passkeys = 0
        do {
            passkeys = try await models.passkeys.add(plan.passkeys)
        } catch {
            failures.append(error.muninDescription)
        }
        message = ([Localized("exchange.done.message", passwords, codes, cards, passkeys)] + failures)
            .joined(separator: "\n\n")
    }

    /// The models an import compares with and stores into.
    struct Models {
        /// The passwords.
        let vault: PasswordsViewModel
        /// The 2FA accounts.
        let twoFactor: any TwoFactorAccountImporting
        /// The cards.
        let cards: CardsViewModel
        /// The passkeys.
        let passkeys: PasskeysViewModel

        /// Loads the lists that haven't loaded yet.
        func loadIfNeeded() async {
            if !vault.hasLoaded { await vault.refresh() }
            if !twoFactor.hasLoaded { await twoFactor.refresh() }
            if !cards.hasLoaded { await cards.refresh() }
            if !passkeys.hasLoaded { await passkeys.refresh() }
        }
    }
}
