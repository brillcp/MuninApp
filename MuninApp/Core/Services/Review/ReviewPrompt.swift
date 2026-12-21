import Foundation
import Observation

/// Decides when to ask for an App Store rating.
///
/// Every copy counts as a use: a password, username, code, card number or
/// generated password. After ``usesBeforePrompt`` uses, the prompt is due, and
/// the app asks the next time it becomes active, typically when the user comes
/// back after pasting. It asks at most once per app version; the system also
/// limits how often the rating sheet appears.
@Observable
final class ReviewPrompt {
    /// The user defaults key for the uses counted since the last prompt.
    private static let usesKey = "munin.review.uses"
    /// The user defaults key for the app version the prompt was last shown in.
    private static let promptedVersionKey = "munin.review.promptedVersion"
    /// The number of uses before the prompt is due.
    private static let usesBeforePrompt = 5

    /// The user defaults that keep the count between launches.
    private let defaults: UserDefaults
    /// The running app's version, such as `1.8`.
    private let version: String

    /// A Boolean value that indicates whether the rating prompt should be shown.
    private(set) var isDue = false

    /// Creates the prompt.
    ///
    /// - Parameters:
    ///   - defaults: The user defaults that keep the count between launches.
    ///   - version: The running app's version.
    init(
        defaults: UserDefaults = .standard,
        version: String = Bundle.main.infoDictionary?["CFBundleShortVersionString"] as? String ?? ""
    ) {
        self.defaults = defaults
        self.version = version
    }
}

// MARK: - Public functions
extension ReviewPrompt {
    /// Counts one use, and makes the prompt due once there are enough.
    func recordUse() {
        guard !wasShownInThisVersion else { return }
        let uses = defaults.integer(forKey: Self.usesKey) + 1
        defaults.set(uses, forKey: Self.usesKey)
        if uses >= Self.usesBeforePrompt { isDue = true }
    }

    /// Records that the prompt was shown, so it isn't due again until the next version.
    func markShown() {
        defaults.set(version, forKey: Self.promptedVersionKey)
        defaults.set(0, forKey: Self.usesKey)
        isDue = false
    }
}

// MARK: - Private functions
private extension ReviewPrompt {
    /// A Boolean value that indicates whether the prompt was already shown in this app version.
    var wasShownInThisVersion: Bool {
        defaults.string(forKey: Self.promptedVersionKey) == version
    }
}
