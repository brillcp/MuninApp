import SwiftUI

/// The app's design tokens.
nonisolated enum DesignKit {
    /// Spacing tokens, for paddings and stack spacing.
    enum Spacing {
        /// Raw spacing values in points, named by size.
        enum Primitive {
            static let s0: CGFloat = 0
            static let s2: CGFloat = 2
            static let s4: CGFloat = 4
            static let s6: CGFloat = 6
            static let s8: CGFloat = 8
            static let s12: CGFloat = 12
            static let s16: CGFloat = 16
            static let s24: CGFloat = 24
            static let s32: CGFloat = 32
            static let s40: CGFloat = 40
            static let s44: CGFloat = 44
            static let s48: CGFloat = 48
            static let s56: CGFloat = 56
            static let s64: CGFloat = 64
            static let s72: CGFloat = 72
            static let s80: CGFloat = 80
        }
    }

    /// Tokens for list and detail rows, which are roomier on iOS and denser
    /// on macOS.
    enum Row {
        #if os(iOS)
        /// The spacing between a row's icon and its text.
        static let spacing = Spacing.Primitive.s16
        /// The padding above and below a row's content.
        static let verticalPadding = Spacing.Primitive.s6
        /// The font of a row's text: subheadline on iOS.
        static let font: Font? = .subheadline
        #else
        /// The spacing between a row's icon and its text.
        static let spacing = Spacing.Primitive.s12
        /// The padding above and below a row's content.
        static let verticalPadding = Spacing.Primitive.s8
        /// The font of a row's text: on macOS, `nil`, so it keeps the list's font.
        static let font: Font? = nil
        #endif
    }

    /// Animation tokens, for implicit and explicit animations.
    enum Motion {
        /// The system default, for small state changes like copy feedback.
        static let linear: Animation = .linear(duration: 0.25)
        /// A springy bounce, for content that changes step or size.
        static let bouncy: Animation = .bouncy
        /// A short bounce, for showing and hiding panels.
        static let quickBouncy: Animation = .bouncy(duration: 0.25)
        /// A spring with a light bounce, for banners sliding in from the bottom.
        static let banner: Animation = .spring(bounce: 0.25)
        /// A gentle ease, for color and tint changes.
        static let easeInOut: Animation = .easeInOut
        /// A short bounce, for rows being added, removed or moved in a list.
        static let listChange: Animation = .bouncy(duration: 0.25)
        /// A slow, smooth curve, for full-screen transitions like the lock screen.
        static let slowSmooth: Animation = .smooth(duration: 0.45)
        /// How long a “Copied” label shows after copying.
        static let copiedFeedback: Duration = .seconds(1.2)
        /// How long ``AccentSpinner`` takes for one full turn.
        static let spinDuration: CFTimeInterval = 0.4
    }

    /// SF Symbol names, grouped by meaning.
    ///
    /// Use with `systemImage:` parameters and `Image(systemName:)`.
    enum Icon {
        // MARK: Sections
        /// Passwords.
        static let passwords = "lock.rectangle.stack"
        /// 2FA accounts.
        static let twoFactor = "key.viewfinder"
        /// Stored cards.
        static let cards = "creditcard"
        /// Passkeys.
        static let passkeys = "person.badge.key"
        /// Settings.
        static let settings = "gearshape"

        // MARK: Actions
        /// Add a 2FA account.
        static let createCode = "plus.viewfinder"
        /// Create a password.
        static let createPassword = "plus.square.on.square"
        /// Create a card.
        static let createCard = "plus.rectangle.on.rectangle"
        /// Copy a value.
        static let copy = "square.on.square"
        /// A value was just copied.
        static let copied = "checkmark"
        /// Edit an item.
        static let edit = "square.and.pencil"
        /// Delete an item.
        static let delete = "trash"
        /// Close a panel.
        static let close = "xmark"
        /// Reload from the server.
        static let refresh = "arrow.clockwise"
        /// Generate a new password in the generator.
        static let regenerate = "arrow.counterclockwise"
        /// Open the password generator.
        static let generatePassword = "wand.and.stars"
        /// Import from a file.
        static let importFile = "folder.badge.plus"
        /// Export to a file.
        static let export = "square.and.arrow.up"
        /// Open an item's website.
        static let openWebsite = "arrow.up.right.square.fill"
        /// Reveal a password.
        static let showPassword = "eye"
        /// Hide a revealed password.
        static let hidePassword = "eye.slash"
        /// Quit the app (Mac menu bar).
        static let quit = "power"

        // MARK: Sorting
        /// The sort menu.
        static let sort = "arrow.up.and.down.text.horizontal"
        /// Sort by title.
        static let sortByTitle = "textformat"
        /// Sort by date edited.
        static let sortByDateEdited = "square.and.pencil"
        /// Ascending order.
        static let ascending = "arrow.down"
        /// Descending order.
        static let descending = "arrow.up"

        // MARK: Items
        /// A website, and the placeholder for a missing website icon.
        static let website = "globe"
        /// A username.
        static let username = "person"
        /// A password (Mac menu bar copy).
        static let password = "key"
        /// A card number (Mac menu bar copy).
        static let cardNumber = "creditcard"
        /// A card's security code (Mac menu bar copy).
        static let securityCode = "creditcard.and.123"
        /// Scan a 2FA QR code.
        static let scanQRCode = "qrcode.viewfinder"
        /// Choose an image or screenshot with a QR code.
        static let chooseImage = "photo"
        /// No 2FA accounts yet.
        static let noAccounts = "key.viewfinder"

        // MARK: Lock and security
        /// Lock the vault.
        static let lock = "lock"
        /// Locked: read-only mode and auto-lock.
        static let locked = "lock.fill"
        /// The master password.
        static let masterPassword = "lock.shield"
        /// Unlock with the master password instead of biometrics.
        static let useMasterPassword = "lock.shield.fill"
        /// Reset a forgotten master password with the recovery key.
        static let forgotPassword = "questionmark.circle"
        /// The recovery key.
        static let recoveryKey = "key"
        /// Set up AutoFill.
        static let autoFill = "rectangle.and.pencil.and.ellipsis"
        /// Face ID.
        static let faceID = "faceid"
        /// Touch ID.
        static let touchID = "touchid"
        /// A generated password's strength.
        static let passwordStrength = "checkmark.shield.fill"
        /// A master password requirement that's met.
        static let requirementMet = "checkmark.circle.fill"
        /// A master password requirement that isn't met yet.
        static let requirementUnmet = "checkmark.circle"

        // MARK: Account and subscription
        /// Subscribe.
        static let subscribe = "star"
        /// Restore App Store purchases.
        static let restorePurchases = "arrow.clockwise"
        /// Manage the App Store subscription.
        static let manageSubscription = "creditcard"
        /// The selected subscription plan.
        static let planSelected = "checkmark.circle.fill"
        /// A subscription plan that isn't selected.
        static let planUnselected = "circle"
        /// Sign out.
        static let signOut = "rectangle.portrait.and.arrow.right"
        /// Delete the account.
        static let deleteAccount = "xmark.octagon.fill"
        /// The privacy policy.
        static let privacyPolicy = "hand.raised"
        /// Rate the app on the App Store.
        static let rateApp = "star.bubble"
        /// The terms of use.
        static let termsOfUse = "doc.text"

        // MARK: Status
        /// Something went wrong.
        static let warning = "exclamationmark.triangle"
        /// The App Store couldn't renew the subscription.
        static let billingIssue = "exclamationmark.triangle.fill"
        /// The server couldn't be reached.
        static let offline = "wifi.exclamationmark"
        /// Items that couldn't be decrypted.
        static let undecryptable = "exclamationmark.lock"
    }

    /// Fixed sizes of interface elements.
    enum Size {
        /// The widest a leading navigation title can be before it truncates, on iOS.
        static let navigationTitleMaximumWidth: CGFloat = 250
    }

    /// Image names in the asset catalog.
    enum Asset {
        /// The app icon, shown on the lock screen and the paywall. Debug builds show the beta
        /// icon, except in App Store screenshots, where fastlane snapshot sets `-FASTLANE_SNAPSHOT`.
        #if DEBUG
        static let appIcon = isSnapshot ? "icon-512" : "icon-512-beta"
        /// The app icon's dark variant.
        static let appIconDark = isSnapshot ? "icon-dark-512" : "icon-dark-512-beta"
        /// A Boolean value that indicates whether the app runs for fastlane snapshot.
        private static let isSnapshot = ProcessInfo.processInfo.arguments.contains("-FASTLANE_SNAPSHOT")
        #else
        static let appIcon = "icon-512"
        /// The app icon's dark variant.
        static let appIconDark = "icon-dark-512"
        #endif
        /// The raven artwork behind the lock screen.
        static let lockArtwork = "corpus"
        static let lockArtworkDark = "corpus-dark-2"
        /// The raven silhouette in the Mac menu bar: a template image, sized
        /// for the menu bar (18 pt high) in the asset itself.
        static let menuBarIcon = "munin-silouette"
        /// The artwork at the top of the Mac menu bar's panel.
        static let menuBarHeader = "header"
        /// The menu bar header's dark variant.
        static let menuBarHeaderDark = "header-dark"
    }
}
