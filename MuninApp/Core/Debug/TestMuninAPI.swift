#if DEBUG
import CryptoKit
import Foundation

/// An in-memory Munin server for ``TestUser``.
///
/// It starts with no vault and no items, and with a subscription that's
/// required but inactive, so the gate shows the paywall. A purchase made in
/// the paywall activates it. Nothing is kept after the app quits.
///
/// With a ``DemoVault`` mode, it starts with the demo vault instead, saved
/// under the demo master password, and an active subscription.
final class TestMuninAPI: MuninAPI {
    /// The demo vault to start with, if any.
    private let demo: DemoVault.Mode?
    /// The task that fills in the demo vault, started by the first request.
    private var seeding: Task<Void, any Error>?
    /// The wrapped vault key, once saved.
    private var record: VaultKeyRecord?
    /// The 2FA accounts.
    private var storedEntries: [EncryptedEntry] = []
    /// The password items.
    private var storedPasswords: [EncryptedPassword] = []
    /// The cards.
    private var storedCards: [EncryptedCard] = []
    /// The passkeys.
    private var storedPasskeys: [EncryptedPasskey] = []
    /// A Boolean value that indicates whether a purchase was linked.
    private var isSubscribed = false

    /// Creates an in-memory server.
    ///
    /// - Parameter demo: The demo vault to start with, or `nil` for an empty account.
    init(demo: DemoVault.Mode? = nil) {
        self.demo = demo
    }
}

extension TestMuninAPI {
    // MARK: - 2FA accounts

    /// Returns the stored 2FA accounts.
    func entries() async throws -> [EncryptedEntry] {
        try await seedDemoIfNeeded()
        return storedEntries
    }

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
    func passwords() async throws -> [EncryptedPassword] {
        try await seedDemoIfNeeded()
        return storedPasswords
    }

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
    func cards() async throws -> [EncryptedCard] {
        try await seedDemoIfNeeded()
        return storedCards
    }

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

    // MARK: - Passkeys

    /// Returns the stored passkeys.
    func passkeys() async throws -> [EncryptedPasskey] {
        try await seedDemoIfNeeded()
        return storedPasskeys
    }

    /// Stores a passkey.
    func createPasskey(_ body: PasskeyFieldsBody) async throws -> EncryptedPasskey {
        let saved = passkey(id: UUID(), body, createdAt: .now)
        storedPasskeys.append(saved)
        return saved
    }

    /// Updates a passkey's last-used date.
    func touchPasskey(id: UUID) async throws -> EncryptedPasskey {
        guard let stored = storedPasskeys.first(where: { $0.id == id }) else { throw URLError(.fileDoesNotExist) }
        let body = PasskeyFieldsBody(
            relyingParty: stored.relyingParty, userName: stored.userName, userHandle: stored.userHandle,
            credentialID: stored.credentialID, privateKey: stored.privateKey
        )
        let touched = passkey(id: id, body, createdAt: stored.createdAt)
        storedPasskeys.removeAll { $0.id == id }
        storedPasskeys.append(touched)
        return touched
    }

    /// Deletes a passkey.
    func deletePasskey(id: UUID, proof: String) async throws {
        storedPasskeys.removeAll { $0.id == id }
    }

    // MARK: - Vault key

    /// Returns the wrapped vault key, or `nil` before one is saved.
    func vaultKey() async throws -> VaultKeyRecord? {
        try await seedDemoIfNeeded()
        return record
    }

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
        try await seedDemoIfNeeded()
        return SubscriptionStatus(required: true, active: isSubscribed, billingIssue: nil)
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
    /// Fills in the demo vault once, if there's a demo mode. Requests made
    /// while it's being filled in wait for it.
    func seedDemoIfNeeded() async throws {
        guard let demo else { return }
        if seeding == nil {
            seeding = Task { try await seedDemo(demo) }
        }
        try await seeding?.value
    }

    /// Saves a vault key under the demo master password, activates the
    /// subscription, and, in the vault mode, stores the demo logins, 2FA
    /// accounts, cards, and passkeys encrypted with that key.
    func seedDemo(_ mode: DemoVault.Mode) async throws {
        let key = SymmetricKey(size: .bits256)
        let (body, proof) = try await VaultKeyCrypto.makeVaultKeyBody(
            key: key, password: DemoVault.masterPassword, userID: TestUser.id, currentProof: nil, parameters: DemoVault.keyDerivation
        )
        record = VaultKeyCrypto.record(for: body)
        isSubscribed = true
        guard mode == .vault else { return }
        let vault = UnlockedVault(userID: TestUser.id, key: key, proof: proof)
        let demoData = try PasswordCSVParser.parse(Data(DemoVault.csv.utf8))
        storedPasswords = try demoData.passwords.map { password(id: UUID(), try VaultDecoder.seal($0, vault: vault)) }
        storedEntries = try demoData.twoFactorAccounts.map { EncryptedEntry(id: UUID(), ciphertext: try VaultDecoder.seal($0, vault: vault)) }
        storedCards = try DemoVault.cards.map { card(id: UUID(), try CardDecoder.seal($0, vault: vault)) }
        storedPasskeys = try DemoVault.passkeys.map { site, userName in
            let registration = PasskeyAuthenticator.register(relyingPartyID: site)
            let body = try PasskeyDecoder.seal(registration, relyingParty: site, userName: userName, userHandle: Data(userName.utf8), vault: vault)
            return passkey(id: UUID(), body, createdAt: .now)
        }
    }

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

    /// Returns a stored passkey with its fields, last used now.
    func passkey(id: UUID, _ body: PasskeyFieldsBody, createdAt: Date) -> EncryptedPasskey {
        EncryptedPasskey(
            id: id, relyingParty: body.relyingParty, userName: body.userName, userHandle: body.userHandle,
            credentialID: body.credentialID, privateKey: body.privateKey, createdAt: createdAt, updatedAt: .now
        )
    }
}
#endif
