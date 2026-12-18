import Foundation
import LocalAuthentication
import Security

/// A namespace for reading and writing the app's keychain items.
///
/// All items live in the data protection keychain under a single service. Most
/// are stored in an access group shared with the AutoFill extension, so both
/// see the same session and the same biometric copy of the vault key.
///
/// - Session tokens and user details are stored on this device only.
/// - A vault created before sign-in is stored on this device only, and only
///   while the device is unlocked.
/// - Biometric items require Face ID or Touch ID to read.
nonisolated enum KeychainService {
    /// The keychain service for all items.
    ///
    /// This is the app's bundle identifier, used by the extension as well.
    private static let service = "dev.gidlof.Munin"
    /// The keychain access group shared by the app and the AutoFill extension.
    ///
    /// Read from the `MuninKeychainGroup` Info.plist key, which includes the team prefix.
    private static let sharedGroup = Bundle.main.object(forInfoDictionaryKey: "MuninKeychainGroup") as? String
    /// The account name of the access token.
    private static let accessTokenAccount = "auth.token"
    /// The account name of the refresh token.
    private static let refreshTokenAccount = "auth.refresh_token"
    /// The account name of the user identifier.
    private static let userIDAccount = "auth.user_id"
    /// The account name of the email address.
    private static let emailAccount = "auth.email"
    /// The account name of a vault created before sign-in.
    private static let pendingVaultAccount = "vault.pending"

    // MARK: - Session

    /// Saves the access token.
    static func saveAccessToken(_ token: String) { save(token, account: accessTokenAccount) }
    /// Returns the saved access token.
    static func loadAccessToken() -> String? { load(account: accessTokenAccount) }
    /// Deletes the access token.
    static func deleteAccessToken() { deleteEverywhere(account: accessTokenAccount) }

    /// Saves the refresh token.
    static func saveRefreshToken(_ token: String) { save(token, account: refreshTokenAccount) }
    /// Returns the saved refresh token.
    static func loadRefreshToken() -> String? { load(account: refreshTokenAccount) }
    /// Deletes the refresh token.
    static func deleteRefreshToken() { deleteEverywhere(account: refreshTokenAccount) }

    // MARK: - Signed-in user

    /// Saves the signed-in user's identifier.
    static func saveUserID(_ id: String) { save(id, account: userIDAccount) }
    /// Returns the saved user identifier.
    static func loadUserID() -> String? { load(account: userIDAccount) }
    /// Deletes the saved user identifier.
    static func deleteUserID() { deleteEverywhere(account: userIDAccount) }

    /// Saves the signed-in user's email address.
    static func saveEmail(_ email: String) { save(email, account: emailAccount) }
    /// Returns the saved email address.
    static func loadEmail() -> String? { load(account: emailAccount) }
    /// Deletes the saved email address.
    static func deleteEmail() { deleteEverywhere(account: emailAccount) }

    // MARK: - Vault created before sign-in

    /// Saves a vault created before sign-in, readable only while this device
    /// is unlocked and never synced.
    ///
    /// - Returns: `true` if the item was saved.
    static func savePendingVault(_ data: Data) -> Bool {
        deleteEverywhere(account: pendingVaultAccount)
        var query = baseQuery(account: pendingVaultAccount)
        query[kSecValueData as String] = data
        query[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    /// Returns the saved vault created before sign-in.
    static func loadPendingVault() -> Data? { read(baseQuery(account: pendingVaultAccount)) }

    /// Deletes the saved vault created before sign-in.
    static func deletePendingVault() { deleteEverywhere(account: pendingVaultAccount) }

    // MARK: - Biometrics

    /// The result of reading a biometric item.
    enum BiometricRead {
        /// The user authenticated, and the item's data was read.
        case success(Data)
        /// No item was found.
        case notFound
        /// The user dismissed the prompt.
        case canceled
        /// Authentication failed, or the keychain returned another error.
        case failed
    }

    /// Saves an item that requires Face ID or Touch ID to read.
    ///
    /// The item stays on this device and becomes unreadable if the enrolled
    /// biometrics change.
    ///
    /// - Returns: `true` if the item was saved.
    static func saveBiometric(_ data: Data, account: String) -> Bool {
        deleteBiometric(account: account)
        guard let access = SecAccessControlCreateWithFlags(
            nil,
            kSecAttrAccessibleWhenPasscodeSetThisDeviceOnly,
            .biometryCurrentSet,
            nil
        ) else { return false }
        var query = baseQuery(account: account)
        query[kSecValueData as String] = data
        query[kSecAttrAccessControl as String] = access
        return SecItemAdd(query as CFDictionary, nil) == errSecSuccess
    }

    /// Reads a biometric item, prompting the user to authenticate.
    ///
    /// This call blocks until the user responds, so don't call it on the main thread.
    ///
    /// - Parameters:
    ///   - account: The item's account name.
    ///   - reason: The explanation shown in the authentication prompt.
    static func loadBiometric(account: String, reason: String) -> BiometricRead {
        let context = LAContext()
        context.localizedReason = reason
        // The lock screen has its own "Use Master Password" button.
        context.localizedFallbackTitle = ""

        var query = baseQuery(account: account)
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecUseAuthenticationContext as String] = context

        var result: CFTypeRef?
        switch SecItemCopyMatching(query as CFDictionary, &result) {
        case errSecSuccess:
            guard let data = result as? Data else { return .failed }
            return .success(data)
        case errSecItemNotFound:
            return .notFound
        case errSecUserCanceled:
            return .canceled
        default:
            return .failed
        }
    }

    /// Returns a Boolean value that indicates whether a biometric item exists, without prompting.
    static func hasBiometric(account: String) -> Bool {
        let context = LAContext()
        context.interactionNotAllowed = true
        var query = baseQuery(account: account)
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        query[kSecUseAuthenticationContext as String] = context
        let status = SecItemCopyMatching(query as CFDictionary, nil)
        return status == errSecSuccess || status == errSecInteractionNotAllowed
    }

    /// Deletes a biometric item without prompting.
    static func deleteBiometric(account: String) {
        deleteEverywhere(account: account)
    }

    #if DEBUG
    /// Deletes every item the app stored, in every access group it can reach,
    /// so ``TestUser`` starts from a clean device.
    static func deleteAll() {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecUseDataProtectionKeychain as String: true,
        ]
        SecItemDelete(query as CFDictionary)
    }
    #endif

    // MARK: - Private

    /// Returns an item's value as a UTF-8 string.
    private static func load(account: String) -> String? {
        read(baseQuery(account: account)).flatMap { String(data: $0, encoding: .utf8) }
    }

    /// Returns the data of the first item matching the query, without prompting.
    private static func read(_ query: [String: Any]) -> Data? {
        var query = query
        query[kSecReturnData as String] = true
        query[kSecMatchLimit as String] = kSecMatchLimitOne
        var result: CFTypeRef?
        guard SecItemCopyMatching(query as CFDictionary, &result) == errSecSuccess else { return nil }
        return result as? Data
    }

    /// Saves a string to the shared group on this device only, replacing any existing item.
    private static func save(_ value: String, account: String) {
        deleteEverywhere(account: account)
        var query = baseQuery(account: account)
        query[kSecValueData as String] = Data(value.utf8)
        query[kSecAttrAccessible as String] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly
        SecItemAdd(query as CFDictionary, nil)
    }

    /// Deletes the item from every access group the app can reach.
    private static func deleteEverywhere(account: String) {
        SecItemDelete(baseQuery(account: account, inSharedGroup: false) as CFDictionary)
    }

    /// Returns the base query for an item: its class, service, and account.
    ///
    /// - Parameter inSharedGroup: Whether to scope the query to the shared
    ///   access group. When `false`, a search covers every group the app can reach.
    private static func baseQuery(account: String, inSharedGroup: Bool = true) -> [String: Any] {
        var query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            // On macOS, use the data protection keychain to avoid login keychain prompts.
            kSecUseDataProtectionKeychain as String: true,
        ]
        if inSharedGroup, let sharedGroup {
            query[kSecAttrAccessGroup as String] = sharedGroup
        }
        return query
    }
}
