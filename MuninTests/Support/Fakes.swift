import AuthenticationServices
import CryptoKit
import Foundation
@testable import MuninApp
import Synchronization

/// Key derivation parameters with few rounds, so tests stay fast.
let fastKDF = KDFParameters(algorithm: KDFParameters.pbkdf2SHA256, iterations: 1_000, salt: Data("0123456789abcdef".utf8).base64EncodedString())

/// A signed-in user that records sign-outs.
final class FakeUser: UserSession {
    var isSignedIn = true
    var userID: String? = "user-1"
    private(set) var signOutCount = 0

    func signOut() {
        signOutCount += 1
        isSignedIn = false
        userID = nil
    }
}

/// An in-memory Munin API.
final class FakeMuninAPI: MuninAPI {
    var record: VaultKeyRecord?
    var storedEntries: [EncryptedEntry] = []
    var storedPasswords: [EncryptedPassword] = []
    var storedCards: [EncryptedCard] = []
    var storedPasskeys: [EncryptedPasskey] = []
    /// The proofs sent with each call that requires one.
    private(set) var receivedProofs: [String] = []
    /// The error every write throws, if set.
    var writeError: (any Error)?
    /// The subscription status the server reports.
    var subscriptionStatus = SubscriptionStatus(required: false, active: true, billingIssue: nil)

    func entries() async throws -> [EncryptedEntry] { storedEntries }

    func createEntry(ciphertext: String) async throws -> EncryptedEntry {
        if let writeError { throw writeError }
        let entry = EncryptedEntry(id: UUID(), ciphertext: ciphertext)
        storedEntries.append(entry)
        return entry
    }

    func deleteEntry(id: UUID, proof: String) async throws {
        receivedProofs.append(proof)
        storedEntries.removeAll { $0.id == id }
    }

    func passwords() async throws -> [EncryptedPassword] { storedPasswords }

    func createPassword(_ body: PasswordFieldsBody) async throws -> EncryptedPassword {
        if let writeError { throw writeError }
        let saved = EncryptedPassword(
            id: UUID(), name: body.name, url: body.url, username: body.username,
            password: body.password, note: body.note, updatedAt: .now
        )
        storedPasswords.append(saved)
        return saved
    }

    func updatePassword(id: UUID, _ body: PasswordFieldsBody, proof: String) async throws -> EncryptedPassword {
        receivedProofs.append(proof)
        if let writeError { throw writeError }
        let saved = EncryptedPassword(
            id: id, name: body.name, url: body.url, username: body.username,
            password: body.password, note: body.note, updatedAt: .now
        )
        storedPasswords.removeAll { $0.id == id }
        storedPasswords.append(saved)
        return saved
    }

    func deletePassword(id: UUID, proof: String) async throws {
        receivedProofs.append(proof)
        if let writeError { throw writeError }
        storedPasswords.removeAll { $0.id == id }
    }

    func touchPassword(id: UUID) async throws -> EncryptedPassword {
        guard let stored = storedPasswords.first(where: { $0.id == id }) else { throw URLError(.fileDoesNotExist) }
        return stored
    }

    func cards() async throws -> [EncryptedCard] { storedCards }

    func createCard(_ body: CardFieldsBody) async throws -> EncryptedCard {
        if let writeError { throw writeError }
        let saved = EncryptedCard(
            id: UUID(), name: body.name, holder: body.holder, number: body.number,
            expiry: body.expiry, cvv: body.cvv, note: body.note, updatedAt: .now
        )
        storedCards.append(saved)
        return saved
    }

    func updateCard(id: UUID, _ body: CardFieldsBody, proof: String) async throws -> EncryptedCard {
        receivedProofs.append(proof)
        if let writeError { throw writeError }
        let saved = EncryptedCard(
            id: id, name: body.name, holder: body.holder, number: body.number,
            expiry: body.expiry, cvv: body.cvv, note: body.note, updatedAt: .now
        )
        storedCards.removeAll { $0.id == id }
        storedCards.append(saved)
        return saved
    }

    func deleteCard(id: UUID, proof: String) async throws {
        receivedProofs.append(proof)
        if let writeError { throw writeError }
        storedCards.removeAll { $0.id == id }
    }

    func passkeys() async throws -> [EncryptedPasskey] { storedPasskeys }

    func createPasskey(_ body: PasskeyFieldsBody) async throws -> EncryptedPasskey {
        if let writeError { throw writeError }
        let saved = EncryptedPasskey(
            id: UUID(), relyingParty: body.relyingParty, userName: body.userName, userHandle: body.userHandle,
            credentialID: body.credentialID, privateKey: body.privateKey, createdAt: .now, updatedAt: .now
        )
        storedPasskeys.append(saved)
        return saved
    }

    func touchPasskey(id: UUID) async throws -> EncryptedPasskey {
        guard let stored = storedPasskeys.first(where: { $0.id == id }) else { throw URLError(.fileDoesNotExist) }
        return stored
    }

    func deletePasskey(id: UUID, proof: String) async throws {
        receivedProofs.append(proof)
        if let writeError { throw writeError }
        storedPasskeys.removeAll { $0.id == id }
    }

    func vaultKey() async throws -> VaultKeyRecord? { record }

    func createVaultKey(_ body: VaultKeyRequestBody) async throws -> Bool {
        guard record == nil else { return false }
        record = VaultKeyCrypto.record(for: body)
        return true
    }

    func replaceVaultKey(_ body: VaultKeyRequestBody) async throws {
        record = VaultKeyCrypto.record(for: body)
    }

    func subscription() async throws -> SubscriptionStatus {
        subscriptionStatus
    }

    func linkSubscription(transactionID: String) async throws -> SubscriptionStatus {
        try await subscription()
    }

    func deleteAccount(appleAuthorizationCode: String?, proof: String?) async throws {}
}

/// Returns a session unlocked with a fake API and a vault key wrapped by `password`.
///
/// - Returns: The session, the API, and the user.
func makeUnlockedSession(password: String = "correct horse") async throws -> (VaultSession, FakeMuninAPI, FakeUser) {
    let api = FakeMuninAPI()
    let user = FakeUser()
    let key = SymmetricKey(size: .bits256)
    let (body, _) = try await VaultKeyCrypto.makeVaultKeyBody(key: key, password: password, userID: "user-1", currentProof: nil, parameters: fastKDF)
    api.record = VaultKeyCrypto.record(for: body)
    let settings = VaultSettings(defaults: UserDefaults(suiteName: UUID().uuidString)!)
    let session = VaultSession(api: api, user: user, settings: settings, biometricsAvailable: false)
    await session.prepare()
    await session.unlock(masterPassword: password)
    return (session, api, user)
}

/// A session store in memory, which any actor can use.
nonisolated final class FakeSessionStore: SessionStore {
    /// The stored values.
    private struct Values {
        var access: String?
        var refresh: String?
        var userID: String?
        var email: String?
    }

    /// The stored values, behind a lock.
    private let values: Mutex<Values>

    /// Creates a store with a signed-in session, or an empty one.
    init(userID: String? = nil, email: String? = nil, refresh: String? = nil) {
        values = Mutex(Values(access: nil, refresh: refresh, userID: userID, email: email))
    }

    func loadAccessToken() -> String? { values.withLock { $0.access } }
    func loadRefreshToken() -> String? { values.withLock { $0.refresh } }
    func saveTokens(access: String, refresh: String) { values.withLock { $0.access = access; $0.refresh = refresh } }
    func deleteTokens() { values.withLock { $0.access = nil; $0.refresh = nil } }
    func loadUserID() -> String? { values.withLock { $0.userID } }
    func loadEmail() -> String? { values.withLock { $0.email } }
    func saveUser(id: String?, email: String?) { values.withLock { $0.userID = id; $0.email = email } }
}

/// AutoFill suggestions that count removals instead of touching the system store.
final class FakeAutoFillSuggestions: AutoFillSuggestions {
    /// The number of times every suggestion was removed.
    private(set) var removeAllCount = 0

    /// The passkeys of the last replace.
    private(set) var replacedPasskeys: [PasskeyItem] = []
    /// The passkeys removed so far.
    private(set) var removedPasskeys: [PasskeyItem] = []

    func replaceAll(with items: [PasswordItem]) {}
    func replaceAll(with passkeys: [PasskeyItem]) { replacedPasskeys = passkeys }
    func save(_ items: [PasswordItem]) {}
    func replace(_ original: PasswordItem, with updated: PasswordItem) {}
    func remove(_ items: [PasswordItem]) {}
    func remove(_ passkeys: [PasskeyItem]) { removedPasskeys += passkeys }
    func removeAll() { removeAllCount += 1 }
}

/// A credential identity store that records changes instead of touching the system's.
final class FakeCredentialIdentityStore: CredentialIdentityStoring {
    /// A change, with the record identifiers of the suggestions involved, sorted.
    enum Change: Equatable {
        case save([String])
        case replace([String])
        case remove([String])
        case removeAll
    }

    /// The changes so far, in order.
    private(set) var changes: [Change] = []
    /// Whether the app counts as an enabled AutoFill provider.
    var isProviderEnabled = true

    func isEnabled() async -> Bool { isProviderEnabled }
    func save(_ identities: [any ASCredentialIdentity]) async { changes.append(.save(Self.ids(identities))) }
    func replace(with identities: [any ASCredentialIdentity]) async { changes.append(.replace(Self.ids(identities))) }
    func remove(_ identities: [any ASCredentialIdentity]) async { changes.append(.remove(Self.ids(identities))) }
    func removeAll() async { changes.append(.removeAll) }

    /// Returns the sorted record identifiers of suggestions.
    private static func ids(_ identities: [any ASCredentialIdentity]) -> [String] {
        identities.compactMap(\.recordIdentifier).sorted()
    }
}

/// Passwords for import tests, compared by name only.
final class FakePasswords: PasswordImporting {
    /// The stored rows.
    var stored: [PasswordFields] = []
    private(set) var hasLoaded = false

    func refresh() async { hasLoaded = true }
    func newItems(in rows: [PasswordFields]) -> [PasswordFields] {
        rows.filter { row in !stored.contains { $0.name == row.name } }
    }
    func add(_ rows: [PasswordFields], progress: (Int) -> Void) async -> Int {
        stored += rows
        progress(rows.count)
        return rows.count
    }
}

/// 2FA accounts for import tests.
final class FakeTwoFactorAccounts: TwoFactorAccountImporting {
    /// The stored accounts.
    var stored: [OTPAccount] = []
    private(set) var hasLoaded = false

    func refresh() async { hasLoaded = true }
    func newAccounts(in accounts: [OTPAccount]) -> [OTPAccount] {
        accounts.filter { !stored.contains($0) }
    }
    func add(_ accounts: [OTPAccount]) async throws -> Int {
        stored += accounts
        return accounts.count
    }
}

/// Cards for import tests, compared by number only.
final class FakeCards: CardImporting {
    /// The stored cards.
    var stored: [CardFields] = []
    private(set) var hasLoaded = false

    func refresh() async { hasLoaded = true }
    func newCards(in cards: [CardFields]) -> [CardFields] {
        cards.filter { card in !stored.contains { $0.number == card.number } }
    }
    func add(_ cards: [CardFields], progress: (Int) -> Void) async throws -> Int {
        stored += cards
        progress(cards.count)
        return cards.count
    }
}

/// Passkeys for import tests, compared by credential identifier.
final class FakePasskeys: PasskeyImporting {
    /// The stored passkeys.
    var stored: [ImportedPasskey] = []
    /// The error that adding throws, if any.
    var addError: (any Error)?
    private(set) var hasLoaded = false

    func refresh() async { hasLoaded = true }
    func newPasskeys(in passkeys: [ImportedPasskey]) -> [ImportedPasskey] {
        passkeys.filter { passkey in !stored.contains { $0.credentialID == passkey.credentialID } }
    }
    func add(_ passkeys: [ImportedPasskey], progress: (Int) -> Void) async throws -> Int {
        if let addError { throw addError }
        stored += passkeys
        progress(passkeys.count)
        return passkeys.count
    }
}
