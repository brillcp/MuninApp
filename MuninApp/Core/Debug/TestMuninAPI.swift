#if DEBUG
import Foundation

/// An in-memory Munin server for ``TestUser``.
///
/// It starts with no vault and no items, and with a subscription that's
/// required but inactive, so the gate shows the paywall. A purchase made in
/// the paywall activates it. Nothing is kept after the app quits.
final class TestMuninAPI: MuninAPI {
    /// The wrapped vault key, once saved.
    private var record: VaultKeyRecord?
    /// The 2FA accounts.
    private var storedEntries: [EncryptedEntry] = []
    /// The password items.
    private var storedPasswords: [EncryptedPassword] = []
    /// The cards.
    private var storedCards: [EncryptedCard] = []
    /// A Boolean value that indicates whether a purchase was linked.
    private var isSubscribed = false
}

extension TestMuninAPI {
    // MARK: - 2FA accounts

    /// Returns the stored 2FA accounts.
    func entries() async throws -> [EncryptedEntry] { storedEntries }

    /// Stores a 2FA account.
    func createEntry(ciphertext: String) async throws -> EncryptedEntry {
        let entry = EncryptedEntry(id: UUID(), ciphertext: ciphertext)
        storedEntries.append(entry)
        return entry
    }

    /// Deletes a 2FA account.
    func deleteEntry(id: UUID, proof: String) async throws {
        storedEntries.removeAll { $0.id == id }
    }

    // MARK: - Passwords

    /// Returns the stored password items.
    func passwords() async throws -> [EncryptedPassword] { storedPasswords }

    /// Stores a password item.
    func createPassword(_ body: PasswordFieldsBody) async throws -> EncryptedPassword {
        let saved = password(id: UUID(), body)
        storedPasswords.append(saved)
        return saved
    }

    /// Replaces a password item.
    func updatePassword(id: UUID, _ body: PasswordFieldsBody, proof: String) async throws -> EncryptedPassword {
        let saved = password(id: id, body)
        storedPasswords.removeAll { $0.id == id }
        storedPasswords.append(saved)
        return saved
    }

    /// Deletes a password item.
    func deletePassword(id: UUID, proof: String) async throws {
        storedPasswords.removeAll { $0.id == id }
    }

    /// Returns a password item unchanged.
    func touchPassword(id: UUID) async throws -> EncryptedPassword {
        guard let stored = storedPasswords.first(where: { $0.id == id }) else { throw URLError(.fileDoesNotExist) }
        return stored
    }

    // MARK: - Cards

    /// Returns the stored cards.
    func cards() async throws -> [EncryptedCard] { storedCards }

    /// Stores a card.
    func createCard(_ body: CardFieldsBody) async throws -> EncryptedCard {
        let saved = card(id: UUID(), body)
        storedCards.append(saved)
        return saved
    }

    /// Replaces a card.
    func updateCard(id: UUID, _ body: CardFieldsBody, proof: String) async throws -> EncryptedCard {
        let saved = card(id: id, body)
        storedCards.removeAll { $0.id == id }
        storedCards.append(saved)
        return saved
    }

    /// Deletes a card.
    func deleteCard(id: UUID, proof: String) async throws {
        storedCards.removeAll { $0.id == id }
    }

    // MARK: - Vault key

    /// Returns the wrapped vault key, or `nil` before one is saved.
    func vaultKey() async throws -> VaultKeyRecord? { record }

    /// Saves the first vault key, or returns `false` if one exists.
    func createVaultKey(_ body: VaultKeyRequestBody) async throws -> Bool {
        guard record == nil else { return false }
        record = VaultKeyCrypto.record(for: body)
        return true
    }

    /// Replaces the vault key.
    func replaceVaultKey(_ body: VaultKeyRequestBody) async throws {
        record = VaultKeyCrypto.record(for: body)
    }

    // MARK: - Subscription and account

    /// Returns a required subscription, active once a purchase is linked.
    func subscription() async throws -> SubscriptionStatus {
        SubscriptionStatus(required: true, active: isSubscribed, billingIssue: nil)
    }

    /// Activates the subscription.
    func linkSubscription(transactionID: String) async throws -> SubscriptionStatus {
        isSubscribed = true
        return try await subscription()
    }

    /// Deletes everything.
    func deleteAccount(appleAuthorizationCode: String?, proof: String?) async throws {
        record = nil
        storedEntries = []
        storedPasswords = []
        storedCards = []
        isSubscribed = false
    }
}

private extension TestMuninAPI {
    /// Returns a password item with the given ID and fields, modified now.
    func password(id: UUID, _ body: PasswordFieldsBody) -> EncryptedPassword {
        EncryptedPassword(
            id: id, name: body.name, url: body.url, username: body.username,
            password: body.password, note: body.note, updatedAt: .now
        )
    }

    /// Returns a card with the given ID and fields, modified now.
    func card(id: UUID, _ body: CardFieldsBody) -> EncryptedCard {
        EncryptedCard(
            id: id, name: body.name, holder: body.holder, number: body.number,
            expiry: body.expiry, cvv: body.cvv, note: body.note, updatedAt: .now
        )
    }
}
#endif
