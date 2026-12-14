import Foundation
import Observation

/// Face ID or Touch ID unlock: whether this device supports it, whether the
/// user allows it, and this device's Keychain copy of the vault key.
///
/// ``VaultSession`` uses it to offer biometric unlock and to keep the copy in
/// step with the preference. The copy itself lives in ``VaultKeyStore``, and
/// ``VaultUnlocker`` reads it.
@Observable
final class BiometricUnlock {
    /// An override for the device's capability, used by previews and tests.
    private let isAvailableOverride: Bool?
    /// The device's Face ID or Touch ID capability, read again by ``refresh()``.
    private var biometry = Biometry.current()

    /// The user's vault preferences, which hold whether biometric unlock is allowed.
    let settings: VaultSettings

    /// Creates the biometric unlock state.
    ///
    /// - Parameters:
    ///   - settings: The user's vault preferences.
    ///   - isAvailable: Overrides whether Face ID or Touch ID is available,
    ///     for previews and tests. Pass `nil` to ask the device.
    init(settings: VaultSettings, isAvailable: Bool? = nil) {
        self.settings = settings
        isAvailableOverride = isAvailable
    }
}

// MARK: - Public functions
extension BiometricUnlock {
    /// A Boolean value that indicates whether Face ID or Touch ID is set up on this device.
    var isAvailable: Bool { isAvailableOverride ?? biometry.isAvailable }

    /// A Boolean value that indicates whether this device uses Face ID rather
    /// than Touch ID, used to choose labels and icons.
    var usesFaceID: Bool { biometry.usesFaceID }

    /// A Boolean value that indicates whether biometric unlock is offered: the
    /// device supports it and the user allows it.
    var isOffered: Bool { isAvailable && settings.isBiometricUnlockEnabled }

    /// Reads the device's capability again, for example when the app becomes active.
    func refresh() {
        let current = Biometry.current()
        if current != biometry { biometry = current }
    }

    /// Allows or disallows biometric unlock, saving a copy of the unlocked
    /// vault's key when allowed and deleting it when not.
    ///
    /// - Parameters:
    ///   - isEnabled: Whether the user allows biometric unlock.
    ///   - vault: The unlocked vault, or `nil` while locked.
    func setEnabled(_ isEnabled: Bool, vault: UnlockedVault?) {
        guard isEnabled != settings.isBiometricUnlockEnabled else { return }
        settings.isBiometricUnlockEnabled = isEnabled
        guard let vault else { return }
        if isEnabled {
            saveCopy(of: vault)
        } else {
            deleteCopy(userID: vault.userID)
        }
    }

    /// Saves a copy of the vault's key, readable only after Face ID or Touch ID.
    func saveCopy(of vault: UnlockedVault) {
        VaultKeyStore.saveForBiometrics(vault)
    }

    /// Deletes this device's copy of the user's key.
    func deleteCopy(userID: String) {
        VaultKeyStore.deleteBiometric(userID: userID)
    }
}
