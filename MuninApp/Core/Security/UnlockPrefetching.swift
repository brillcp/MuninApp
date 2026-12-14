import SwiftUI

/// An object that starts downloading its data while an unlock is in progress,
/// so it's ready as soon as the vault unlocks, such as the password list.
protocol UnlockPrefetching: AnyObject {
    /// Starts downloading, keeping the data encrypted until the vault unlocks.
    func prefetch()
    /// Discards the download, for example after an unlock fails.
    func discardPrefetch()
}

extension EnvironmentValues {
    /// The object the lock screen prefetches into while it unlocks, if any.
    @Entry var unlockPrefetcher: (any UnlockPrefetching)?
}
