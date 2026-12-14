import SwiftUI

/// The requirements for a new master password: at least 10 characters, with
/// at least two numbers and one symbol, meaning any punctuation or symbol
/// character.
///
/// They apply when a master password is chosen or changed, not when unlocking,
/// so master passwords chosen before stay valid.
nonisolated enum MasterPasswordPolicy {
    /// The fewest characters accepted.
    static let minimumLength = 10
    /// The fewest numbers accepted.
    static let minimumDigits = 2

    /// A requirement for a new master password.
    enum Requirement: CaseIterable, Identifiable {
        /// At least ``MasterPasswordPolicy/minimumLength`` characters.
        case length
        /// At least ``MasterPasswordPolicy/minimumDigits`` numbers.
        case digits
        /// At least one symbol.
        case symbol

        /// The requirement, which identifies it in a list.
        var id: Self { self }

        /// The requirement as it's listed, such as "At least 10 characters".
        var title: LocalizedStringKey {
            switch self {
            case .length: LocalizedKey("masterPassword.rule.length", MasterPasswordPolicy.minimumLength)
            case .digits: LocalizedKey("masterPassword.rule.digits", MasterPasswordPolicy.minimumDigits)
            case .symbol: "masterPassword.rule.symbol"
            }
        }

        /// The message for a password that doesn't meet the requirement.
        var problem: LocalizedStringKey {
            switch self {
            case .length: LocalizedKey("masterPassword.tooShort", MasterPasswordPolicy.minimumLength)
            case .digits: LocalizedKey("masterPassword.needsDigits", MasterPasswordPolicy.minimumDigits)
            case .symbol: "masterPassword.needsSymbol"
            }
        }

        /// Returns a Boolean value that indicates whether the password meets the requirement.
        func isMet(by password: String) -> Bool {
            switch self {
            case .length: password.count >= MasterPasswordPolicy.minimumLength
            case .digits: password.filter(\.isNumber).count >= MasterPasswordPolicy.minimumDigits
            case .symbol: password.contains { $0.isPunctuation || $0.isSymbol }
            }
        }
    }

    /// Returns the first requirement the password doesn't meet, as a message,
    /// or `nil` if it meets them all.
    static func problem(with password: String) -> LocalizedStringKey? {
        Requirement.allCases.first { !$0.isMet(by: password) }?.problem
    }

    /// Returns a Boolean value that indicates whether the password meets every requirement.
    static func accepts(_ password: String) -> Bool {
        Requirement.allCases.allSatisfy { $0.isMet(by: password) }
    }
}
