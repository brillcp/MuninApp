import SwiftUI

/// The kind of text a field takes, which sets its keyboard, automatic
/// capitalization, and AutoFill suggestions on iOS.
///
/// On macOS, fields keep their defaults.
enum TextInput {
    /// Text kept as typed, without automatic capitalization, such as a
    /// username, a link, or a recovery key.
    case verbatim
    /// Text capitalized as typed, such as a Base32 setup key.
    case uppercase
    /// A web address.
    case url
    /// An existing password, which AutoFill can fill in.
    case password
    /// A new password, for which AutoFill can suggest a strong one.
    case newPassword
    /// The name on a card.
    case cardholderName
    /// A card number, on a number pad.
    case cardNumber
    /// A card's expiration date, with digits and a slash.
    case cardExpiry
    /// A card's security code, on a number pad.
    case cardCode
}

extension View {
    /// Sets the keyboard, automatic capitalization, and AutoFill suggestions
    /// for the kind of text the field takes, on iOS.
    ///
    /// - Parameter input: The kind of text the field takes.
    func textInput(_ input: TextInput) -> some View {
        #if os(iOS)
        keyboardType(input.keyboard)
            .textInputAutocapitalization(input.capitalization)
            .textContentType(input.contentType)
        #else
        self
        #endif
    }
}

#if os(iOS)
private extension TextInput {
    /// The keyboard for the text.
    var keyboard: UIKeyboardType {
        switch self {
        case .url: .URL
        case .cardNumber, .cardCode: .numberPad
        case .cardExpiry: .numbersAndPunctuation
        default: .default
        }
    }

    /// The automatic capitalization, or `nil` for the system's default.
    var capitalization: TextInputAutocapitalization? {
        switch self {
        case .verbatim, .url: .never
        case .uppercase: .characters
        default: nil
        }
    }

    /// The content type AutoFill suggests for, or `nil` for none.
    var contentType: UITextContentType? {
        switch self {
        case .password: .password
        case .newPassword: .newPassword
        case .cardholderName: .creditCardName
        case .cardNumber: .creditCardNumber
        default: nil
        }
    }
}
#endif
