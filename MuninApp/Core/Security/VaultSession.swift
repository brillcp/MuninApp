import CryptoKit
import Foundation
import Observation

/// An object that manages the signed-in user's vault: its setup, lock state,
/// and the unlocked vault key.
///
/// The vault key is held in memory only while unlocked. The vault unlocks with
/// Face ID or Touch ID, using this device's Keychain copy of the key, or with
/// the master password, which unwraps the key stored on the server. A
/// forgotten master password is reset with the recovery key.
///
/// A new user can create the vault before signing in: the master password is
/// chosen during onboarding, and the vault is kept on the device as a
/// ``PendingVault`` until Sign in with Apple, when it's saved to the server.
///
/// The session is the lock state machine. Key wrapping lives in
/// ``VaultKeyCrypto``, saving and replacing the key on the server and on the
/// device in ``VaultKeyRepository``, and preferences in ``VaultSettings``.
@Observable
final class VaultSession {
    /// The object that saves and replaces the wrapped vault key, on the
    /// server and, before sign-in, on the device.
    private let keys: VaultKeyRepository
    /// The signed-in user, whose identifier scopes the stored keys.
    private let user: any UserSession
    /// Face ID or Touch ID unlock: the device's capability, the preference,
    /// and this device's copy of the key.
    private let biometrics: BiometricUnlock
    /// The object that unlocks the vault, shared with the AutoFill extension.
    private let unlocker: VaultUnlocker
    /// The clipboard, whose copied password is cleared on lock.
    private let clipboard: any Clipboard
    /// The website icon cache, cleared on lock and sign-out.
    private let icons: WebsiteIconStore
    /// The identifier of the user the vault was last prepared for.
    private var userID: String?
    /// The wrapped vault key fetched from the server. It can arrive after
    /// the vault is unlocked with Face ID or Touch ID.
    private var record: VaultKeyRecord?
    /// The in-flight request for the wrapped vault key, started by
    /// ``prepare()``. A master password unlock awaits it if needed.
    private var recordFetch: Task<VaultKeyRecord?, any Error>?
    /// The current stage, with the data that only exists in it: the key
    /// awaiting a master password, or the unlocked vault.
    private var stage: Stage = .checking
    /// A Boolean value that indicates whether a long-running operation, such
    /// as key derivation or a network request, is in progress.
    private(set) var isWorking = false
    /// The most recent error message, shown on the lock screen or in Settings.
    private(set) var errorMessage: String?

    /// The user's vault preferences.
    let settings: VaultSettings

    /// A Boolean value that indicates whether a vault created before sign-in
    /// is waiting on this device to be saved to the server.
    private(set) var hasPendingVault = false

    /// The recovery key for a newly created vault, set once so it can be shown to the user.
    var newRecoveryKey: NewRecoveryKey?
    /// The recovery key for a vault created before sign-in, set once so
    /// onboarding can show it.
    var pendingRecoveryKey: NewRecoveryKey?

    /// Creates a session in the checking state.
    ///
    /// - Parameters:
    ///   - api: The API that stores the wrapped vault key and lists the items.
    ///   - user: The signed-in user.
    ///   - settings: The user's vault preferences.
    ///   - biometricsAvailable: Overrides whether Face ID or Touch ID is
    ///     available, for previews. Pass `nil` to ask the device.
    ///   - clipboard: The clipboard, whose copied password is cleared on lock.
    ///   - icons: The website icon cache, cleared on lock and sign-out.
    ///   - unlocker: The object that unlocks the vault.
    init(
        api: any VaultKeyAPI & CodesAPI & PasswordsAPI,
        user: any UserSession,
        settings: VaultSettings = VaultSettings(),
        biometricsAvailable: Bool? = nil,
        clipboard: any Clipboard = SystemClipboard(),
        icons: WebsiteIconStore = .shared,
        unlocker: VaultUnlocker = VaultUnlocker()
    ) {
        keys = VaultKeyRepository(api: api)
        self.user = user
        self.settings = settings
        biometrics = BiometricUnlock(settings: settings, isAvailable: biometricsAvailable)
        self.unlocker = unlocker
        self.clipboard = clipboard
        self.icons = icons
        hasPendingVault = keys.pendingVault != nil
    }
}

extension VaultSession: VaultKeyProvider, VaultLocking {}

extension VaultSession {
    /// The stages of the vault's lifecycle, as views compare them.
    ///
    /// The data each stage holds stays private to the session; see ``state``.
    enum State: Equatable {
        /// The session is asking the server whether a vault key exists.
        case checking
        /// The user needs to choose a master password, either during first
        /// setup or after unlocking with the recovery key.
        case needsMasterPassword
        /// A vault key exists and the vault is locked.
        case locked
        /// The vault key is in memory.
        case unlocked
        /// The server couldn't be reached or returned an error.
        case failed(String)
    }

    /// The current lifecycle state.
    var state: State {
        switch stage {
        case .checking: .checking
        case .needsMasterPassword: .needsMasterPassword
        case .locked: .locked
        case .unlocked: .unlocked
        case .failed(let message): .failed(message)
        }
    }

    /// The vault key and password proof, available while unlocked.
    var vault: UnlockedVault? {
        if case .unlocked(let vault) = stage { vault } else { nil }
    }

    /// A newly created recovery key, presented as a sheet item.
    struct NewRecoveryKey: Identifiable {
        /// The recovery key, formatted for the user to write down.
        let key: String
        /// The recovery key, which identifies the sheet.
        var id: String { key }
    }

    /// The reason the vault couldn't be opened, in the ``State/failed(_:)`` state.
    ///
    /// Drives the lock screen's failure alert. The setter is a no-op so the
    /// property can back an alert binding; the alert's actions retry or sign
    /// out, which leave the failed state.
    var failureMessage: String? {
        get {
            if case .failed(let message) = stage { message } else { nil }
        }
        set { } // swiftlint:disable:this unused_setter_value
    }

    /// A Boolean value that indicates whether the user is choosing a new
    /// master password after unlocking with the recovery key.
    var isResettingMasterPassword: Bool {
        guard case .needsMasterPassword(let setup) = stage, case .reset = setup.purpose else { return false }
        return true
    }

    /// A Boolean value that indicates whether Face ID or Touch ID is set up on this device.
    var canUseBiometrics: Bool { biometrics.isAvailable }

    /// A Boolean value that indicates whether this device uses Face ID rather
    /// than Touch ID, used to choose labels and icons.
    var usesFaceID: Bool { biometrics.usesFaceID }

    /// A Boolean value that indicates whether the lock screen offers biometric unlock.
    var offersBiometricUnlock: Bool { biometrics.isOffered }

    /// A Boolean value that indicates whether the user allows biometric unlock.
    ///
    /// The preference lives in ``settings``; the key itself lives in the
    /// Keychain. Turning it off deletes this device's copy of the key, and
    /// turning it on while unlocked saves one; see ``BiometricUnlock``.
    var isBiometricUnlockEnabled: Bool {
        get { settings.isBiometricUnlockEnabled }
        set { biometrics.setEnabled(newValue, vault: vault) }
    }

    /// How long the app can stay inactive before the vault locks.
    ///
    /// See ``SwiftUI/View/autoLock(_:)``.
    var autoLockTimeout: AutoLockTimeout {
        get { settings.autoLockTimeout }
        set { settings.autoLockTimeout = newValue }
    }

    /// Reads the device's Face ID or Touch ID capability again, for example
    /// when the app becomes active.
    func refreshBiometry() {
        biometrics.refresh()
    }

    // MARK: - Startup

    /// Determines the vault's state for the signed-in user.
    ///
    /// The vault is locked when the server has a vault key. Otherwise the user
    /// needs a master password for a new key when the account has no data.
    /// Every vault gets its key with its master password, so data without a
    /// key is reported as a failure rather than overwritten. When no
    /// user is signed in, the previous user's biometric key copy is deleted.
    ///
    /// When this device has a biometric copy of the key, the lock screen
    /// appears immediately and the server is queried in the background. If the
    /// server rejects the session, the user is signed out; if it has no vault
    /// key, the session moves to the setup state it needs.
    ///
    /// A vault created before sign-in is saved to the server and unlocked, so
    /// the user doesn't enter the master password again. If the account
    /// already has a vault, the one on this device is discarded and the user
    /// unlocks the account's vault instead.
    func prepare() async {
        let previousUserID = userID
        clear()
        guard user.isSignedIn, let userID = user.userID else {
            if let previousUserID { biometrics.deleteCopy(userID: previousUserID) }
            return
        }
        self.userID = userID
        let unlocksWithoutMunin = offersBiometricUnlock && unlocker.hasBiometricCopy(userID: userID)
        stage = unlocksWithoutMunin ? .locked : .checking
        do {
            let keys = keys
            let fetch = Task { try await keys.fetch() }
            recordFetch = fetch
            if let record = try await fetch.value {
                self.record = record
                if hasPendingVault {
                    discardPendingVault()
                    errorMessage = Localized("onboarding.vaultExists")
                }
                if case .checking = stage { stage = .locked }
                return
            }
            // Without a server key, a vault unlocked from the local copy is stale.
            if isUnlocked { stage = .checking }
            if try await keys.accountIsEmpty() {
                if let pending = keys.pendingVault {
                    try await savePendingVault(pending, userID: userID)
                    return
                }
                stage = .needsMasterPassword(PasswordSetup(key: SymmetricKey(size: .bits256), purpose: .newVault))
            } else {
                stage = .failed(Localized("errors.keyMissing"))
            }
        } catch is CancellationError {
            return
        } catch where Task.isCancelled {
            return
        } catch let error where error.isMuninAuthRejection {
            user.signOut()
        } catch {
            // An already unlocked vault stays open; its lists report their own errors.
            if !isUnlocked { stage = .failed(error.muninDescription) }
        }
    }

    // MARK: - Master password setup / reset

    /// Wraps the pending vault key with a master password, saves it to the
    /// server, and unlocks.
    ///
    /// Creates the vault key on first setup, or replaces it when resetting with
    /// the recovery key. If another device has already set up a master
    /// password, the session moves to the locked state instead.
    ///
    /// Before sign-in, creates a vault on this device instead; see
    /// ``createPendingVault(password:)``.
    ///
    /// - Parameter password: The new master password.
    func setMasterPassword(_ password: String) async {
        guard user.isSignedIn else {
            await createPendingVault(password: password)
            return
        }
        guard let userID, case .needsMasterPassword(let setup) = stage, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            let proof: String
            switch setup.purpose {
            case .reset(let resetProof):
                let replaced = try await keys.replace(key: setup.key, password: password, userID: userID, currentProof: resetProof)
                record = replaced.record
                proof = replaced.proof
            case .newVault:
                switch try await keys.create(key: setup.key, password: password, userID: userID) {
                case .created(let created, let createdProof):
                    record = created
                    proof = createdProof
                    newRecoveryKey = NewRecoveryKey(key: VaultKeyStore.recoveryString(for: setup.key))
                case .exists(let existing):
                    // Another device created the key first; unlock with its password.
                    errorMessage = Localized("masterPassword.exists")
                    record = existing
                    stage = .locked
                    return
                }
            }
            finishUnlock(UnlockedVault(userID: userID, key: setup.key, proof: proof))
        } catch let error where error.isMuninAuthRejection {
            user.signOut()
        } catch {
            errorMessage = error.muninDescription
        }
    }

    /// Rewraps the vault key with a new master password.
    ///
    /// Verifies the current password locally, then sends its proof so the
    /// server accepts the change.
    ///
    /// - Parameters:
    ///   - current: The current master password.
    ///   - new: The new master password.
    /// - Returns: `true` if the change was saved.
    func changeMasterPassword(current: String, new: String) async -> Bool {
        guard let vault, let record, !isWorking else { return false }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            guard let currentKeys = try await VaultKeyCrypto.verify(record, password: current, userID: vault.userID) else {
                errorMessage = Localized("lock.wrongMasterPassword")
                return false
            }
            let replaced = try await keys.replace(key: vault.key, password: new, userID: vault.userID, currentProof: currentKeys.proof)
            self.record = replaced.record
            // The vault may have locked while the change was saved.
            guard isUnlocked else { return true }
            let updated = UnlockedVault(userID: vault.userID, key: vault.key, proof: replaced.proof)
            stage = .unlocked(updated)
            if offersBiometricUnlock { biometrics.saveCopy(of: updated) }
            return true
        } catch let error where error.isMuninAuthRejection {
            user.signOut()
            return false
        } catch {
            errorMessage = error.muninDescription
            return false
        }
    }

    /// Creates a vault on this device before sign-in, and sets
    /// ``pendingRecoveryKey`` so onboarding can show the recovery key.
    ///
    /// The vault key and the keys derived from the master password are kept
    /// in the Keychain until the user signs in; see ``prepare()``.
    ///
    /// - Parameter password: The new master password.
    func createPendingVault(password: String) async {
        guard !user.isSignedIn, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        do {
            let pending = try await keys.createPendingVault(password: password)
            hasPendingVault = true
            pendingRecoveryKey = NewRecoveryKey(key: VaultKeyStore.recoveryString(for: pending.key))
        } catch is VaultKeyRepository.PendingVaultError {
            errorMessage = Localized("onboarding.saveFailed")
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Clears the most recent error message.
    func clearError() {
        errorMessage = nil
    }

    /// Cancels a master password reset and returns to the locked state.
    func cancelReset() {
        errorMessage = nil
        stage = .locked
    }

    // MARK: - Unlock

    /// Unlocks with this device's Keychain copy of the key, protected by Face ID or Touch ID.
    func unlockWithBiometrics() async {
        guard case .locked = stage, let userID, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        switch await unlocker.unlockWithBiometrics(userID: userID) {
        case .unlocked(let vault):
            finishUnlock(vault, saveForBiometrics: false)
        case .notAvailable:
            errorMessage = Localized("lock.biometrics.notSetUp")
        case .canceled:
            break
        case .failed:
            errorMessage = Localized("lock.biometrics.failed")
        }
    }

    /// Unlocks by deriving a key from the master password and unwrapping the
    /// vault key with it.
    ///
    /// Waits for the wrapped key if its request is still in flight. A wrong
    /// password fails to unwrap and sets ``errorMessage``.
    ///
    /// - Parameter masterPassword: The master password the user entered.
    func unlock(masterPassword: String) async {
        guard case .locked = stage, let userID, !isWorking else { return }
        isWorking = true
        defer { isWorking = false }
        errorMessage = nil
        if self.record == nil, let recordFetch {
            self.record = try? await recordFetch.value
        }
        guard let record, case .locked = stage else { return }
        do {
            guard let vault = try await unlocker.unlock(record, masterPassword: masterPassword, userID: userID) else {
                errorMessage = Localized("lock.wrongMasterPassword")
                return
            }
            finishUnlock(vault)
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    /// Verifies the recovery key, then moves to the state for choosing a new master password.
    ///
    /// - Parameter recoveryString: The recovery key the user entered.
    func unlock(recoveryKey recoveryString: String) {
        guard case .locked = stage, let userID, let record else { return }
        guard let recovered = VaultKeyCrypto.recover(record, recoveryString: recoveryString, userID: userID) else {
            errorMessage = Localized("lock.recovery.invalid")
            return
        }
        errorMessage = nil
        stage = .needsMasterPassword(PasswordSetup(key: recovered.key, purpose: .reset(proof: recovered.proof)))
    }

    // MARK: - Lock

    /// Locks the vault, removing the key from memory and clearing the icon
    /// cache and any copied password.
    func lock() {
        guard isUnlocked else { return }
        let icons = icons
        Task { await icons.clear() }
        clipboard.clearSensitive()
        errorMessage = nil
        stage = .locked
    }
}

private extension VaultSession {
    /// Stores the unlocked vault and optionally saves a biometric copy of its key.
    func finishUnlock(_ vault: UnlockedVault, saveForBiometrics: Bool = true) {
        if saveForBiometrics, offersBiometricUnlock {
            biometrics.saveCopy(of: vault)
        }
        errorMessage = nil
        stage = .unlocked(vault)
    }

    /// Saves a vault created before sign-in to the server, then unlocks it.
    ///
    /// If another device saved a vault key first, the one on this device is
    /// discarded and the session moves to the locked state.
    func savePendingVault(_ pending: PendingVault, userID: String) async throws {
        switch try await keys.create(pending, userID: userID) {
        case .created(let created, let proof):
            record = created
            discardPendingVault()
            finishUnlock(UnlockedVault(userID: userID, key: pending.key, proof: proof))
        case .exists(let existing):
            discardPendingVault()
            errorMessage = Localized("masterPassword.exists")
            record = existing
            stage = .locked
        }
    }

    /// Deletes the vault created before sign-in from this device.
    func discardPendingVault() {
        keys.discardPendingVault()
        hasPendingVault = false
    }

    /// Resets the session to the checking state.
    func clear() {
        let icons = icons
        Task { await icons.clear() }
        stage = .checking
        userID = nil
        record = nil
        recordFetch = nil
        errorMessage = nil
        newRecoveryKey = nil
    }
}

private extension VaultSession {
    /// The stages of the vault's lifecycle, with the data that only exists
    /// in each.
    ///
    /// Keeping the data in the stage makes combinations that can't happen,
    /// such as an unlocked vault without its key, impossible to represent.
    enum Stage {
        /// The session is asking the server whether a vault key exists.
        case checking
        /// A vault key awaits a master password.
        case needsMasterPassword(PasswordSetup)
        /// A vault key exists and the vault is locked.
        case locked
        /// The vault key is in memory.
        case unlocked(UnlockedVault)
        /// The server couldn't be reached or returned an error.
        case failed(String)
    }

    /// A vault key awaiting a master password, and why.
    struct PasswordSetup {
        /// Why a master password is needed.
        enum Purpose {
            /// The key is new, so its recovery key is shown once saved.
            case newVault
            /// The key was recovered with the recovery key, and the proof
            /// authorizes replacing it on the server.
            case reset(proof: String)
        }

        /// The vault key to wrap with the master password.
        let key: SymmetricKey
        /// Why a master password is needed.
        let purpose: Purpose
    }
}
