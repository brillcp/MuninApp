import Foundation

// The Munin API, as the app's models use it, split by area so each model
// depends only on the calls it makes.
//
// ``MuninService`` is the live implementation of all of them. Models receive
// an instance in their initializer, so tests can pass a fake.
//
// Calls that change or delete existing data take the master password `proof`
// of the unlocked vault, which the server checks.

/// The whole Munin API: every area together.
typealias MuninAPI = CodesAPI & PasswordsAPI & CardsAPI & PasskeysAPI & VaultKeyAPI & SubscriptionAPI & AccountAPI

/// The API for the user's 2FA accounts.
protocol CodesAPI: AnyObject, Sendable {
    /// Fetches the user's encrypted 2FA accounts.
    func entries() async throws -> [EncryptedEntry]
    /// Stores an encrypted 2FA account.
    func createEntry(ciphertext: String) async throws -> EncryptedEntry
    /// Deletes a 2FA account.
    func deleteEntry(id: UUID, proof: String) async throws
}

/// The API for the user's password items.
protocol PasswordsAPI: AnyObject, Sendable {
    /// Fetches the user's encrypted password items.
    func passwords() async throws -> [EncryptedPassword]
    /// Stores a new password item.
    func createPassword(_ body: PasswordFieldsBody) async throws -> EncryptedPassword
    /// Replaces a password item's fields.
    func updatePassword(id: UUID, _ body: PasswordFieldsBody, proof: String) async throws -> EncryptedPassword
    /// Deletes a password item.
    func deletePassword(id: UUID, proof: String) async throws
    /// Updates a password item's modification date, such as after its password is copied.
    func touchPassword(id: UUID) async throws -> EncryptedPassword
}

/// The API for the user's cards.
protocol CardsAPI: AnyObject, Sendable {
    /// Fetches the user's encrypted cards.
    func cards() async throws -> [EncryptedCard]
    /// Stores a new card.
    func createCard(_ body: CardFieldsBody) async throws -> EncryptedCard
    /// Replaces a card's fields.
    func updateCard(id: UUID, _ body: CardFieldsBody, proof: String) async throws -> EncryptedCard
    /// Deletes a card.
    func deleteCard(id: UUID, proof: String) async throws
}

/// The API for the user's passkeys.
protocol PasskeysAPI: AnyObject, Sendable {
    /// Fetches the user's encrypted passkeys.
    func passkeys() async throws -> [EncryptedPasskey]
    /// Stores a new passkey.
    func createPasskey(_ body: PasskeyFieldsBody) async throws -> EncryptedPasskey
    /// Updates a passkey's last-used date after a sign-in.
    func touchPasskey(id: UUID) async throws -> EncryptedPasskey
    /// Deletes a passkey.
    func deletePasskey(id: UUID, proof: String) async throws
}

/// The API for the user's wrapped vault key.
protocol VaultKeyAPI: AnyObject, Sendable {
    /// Fetches the wrapped vault key, or `nil` if no master password is set up.
    func vaultKey() async throws -> VaultKeyRecord?
    /// Saves the user's first vault key.
    ///
    /// - Returns: `false` if a master password already exists, such as one set
    ///   up on another device.
    func createVaultKey(_ body: VaultKeyRequestBody) async throws -> Bool
    /// Replaces the vault key after a master password change or reset.
    func replaceVaultKey(_ body: VaultKeyRequestBody) async throws
}

/// The API for the user's subscription.
protocol SubscriptionAPI: AnyObject, Sendable {
    /// Fetches whether a subscription is required and whether the user has one.
    func subscription() async throws -> SubscriptionStatus
    /// Links an App Store purchase to the user.
    func linkSubscription(transactionID: String) async throws -> SubscriptionStatus
}

/// The API for the user's account.
protocol AccountAPI: AnyObject, Sendable {
    /// Deletes the account and all its data.
    ///
    /// - Parameters:
    ///   - appleAuthorizationCode: A code the server uses to revoke the user's
    ///     Sign in with Apple tokens, if available.
    ///   - proof: The master password proof, once a master password is set up.
    func deleteAccount(appleAuthorizationCode: String?, proof: String?) async throws
}
