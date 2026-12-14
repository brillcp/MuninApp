import Foundation

/// Unlock methods that download the password list in parallel.
///
/// The encrypted passwords start downloading when an unlock begins, so they're
/// usually available as soon as it succeeds. They're decrypted only after the
/// vault unlocks. If the unlock fails or is canceled, the download is
/// discarded.
extension VaultSession {
    /// Unlocks with Face ID or Touch ID while downloading the password list.
    ///
    /// - Parameter prefetcher: The object that downloads its data meanwhile, if any.
    func unlockWithBiometrics(prefetchingInto prefetcher: (any UnlockPrefetching)?) async {
        prefetcher?.prefetch()
        await unlockWithBiometrics()
        if state != .unlocked { prefetcher?.discardPrefetch() }
    }

    /// Unlocks with the master password while downloading the password list.
    ///
    /// - Parameters:
    ///   - masterPassword: The master password.
    ///   - prefetcher: The object that downloads its data meanwhile, if any.
    func unlock(masterPassword: String, prefetchingInto prefetcher: (any UnlockPrefetching)?) async {
        prefetcher?.prefetch()
        await unlock(masterPassword: masterPassword)
        if state != .unlocked { prefetcher?.discardPrefetch() }
    }
}
