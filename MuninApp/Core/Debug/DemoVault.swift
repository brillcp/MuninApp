#if DEBUG
import Foundation

/// A demo vault for App Store screenshots, used with ``TestUser``.
///
/// The screenshot UI tests launch the app with `-testUser` and
/// `-demoVault <mode>`. The app then starts signed in as the test user, with
/// the vault locked and Face ID offered, and the in-memory server holds the
/// vault the mode asks for:
/// - `vault`: the demo logins, 2FA accounts, cards, and passkeys, with an active subscription.
/// - `import`: an empty vault with an active subscription, and the demo
///   logins and 2FA accounts waiting to be imported once it's unlocked.
enum DemoVault {
    /// The vault a screenshot needs.
    enum Mode: String {
        /// The demo logins, 2FA accounts, cards, and passkeys.
        case vault
        /// An empty vault, with the demo data waiting to be imported.
        case importFile = "import"
    }

    /// The mode from the `-demoVault` launch argument, or `nil` without one
    /// or without `-testUser`.
    static let mode: Mode? = TestUser.isEnabled ? UserDefaults.standard.string(forKey: "demoVault").flatMap(Mode.init) : nil

    /// The demo vault's master password, which the UI tests type to unlock.
    /// Only digits and dashes, which type the same with every language's keyboard.
    static let masterPassword = "4242-1717-9393"

    /// Key derivation with few rounds, so saving and unlocking the demo vault
    /// takes milliseconds instead of a second each.
    static let keyDerivation = KDFParameters(
        algorithm: KDFParameters.pbkdf2SHA256,
        iterations: 1_000,
        salt: Data((0..<16).map { _ in UInt8.random(in: .min ... .max) }).base64EncodedString()
    )

    /// The demo logins and 2FA accounts, as a CSV export.
    ///
    /// The names and addresses are made up, and the passwords and 2FA secrets
    /// are random.
    static let csv = """
name,url,username,password,note,otpauth
Amazon,https://amazon.com,victor.gidlow@email.com,Xa-z7eLJOQYF5XY4tXj9,,FDCWJYOCFTTUQOH4L6RJGSNI3YDFKPMG
Airbnb,https://airbnb.com,victor.gidlow@email.com,_KaYrchetAnSx!roOZW2,,
Apple Account,https://account.apple.com,victor.gidlow@email.com,blxlrdvU6PkgSbd#X3fc,,
Binance,https://binance.com,victor.gidlow@email.com,5W0vp-GMLamVZRSej7JU,,S2FY267RLFG3HZRJOG34GDIUB52LXIDV
Coinbase,https://coinbase.com,victor.gidlow@email.com,JFkG#4EbUdAbQBZBlLNP,,A3HX364XVGHQMBFJNPHELZ26FU4K254N
Discord,https://discord.com,victorgidlow,Js5SdrdeDAV74XH-01t.,,XDC5LX3KF474ILCNM7MJH3VSPEZV26FE
Dropbox,https://dropbox.com,victor@northwind.studio,1BTnug0B5D##hbT#2HHz,,5JCJPZEE66DQCQXOOJNQ3EAATTURE6GZ
Figma,https://figma.com,victor@northwind.studio,0CFtwe06DUqFhJ0Xp#Oz,,
GitHub,https://github.com,victorgidlow,3rSnApPVzYPcYHW!_u3W,,3CYLVST73Q5RFJIQMJF7TS4G4PB4SBOM
Gmail,https://mail.google.com,victor.gidlow@gmail.com,DXD!e!MkSWjCkxK5zPl.,,CCCFTVKYI3DDLZS4PLSAJWHTFXBGPILN
Instagram,https://instagram.com,victor.gidlow,AXFr_LrANUM2l6hcc.IN,,OTW55UXKIJEJ5XS23ZWIRYG5AIELDJB7
LinkedIn,https://linkedin.com,victor.gidlow@email.com,HAXG3SF#JZiiFYk8Ue4J,,
Microsoft,https://login.live.com,victor.gidlow@email.com,F7PR3zMLlXVT7bDH_SM3,,UAKUI5KR4FJO5YGR44SWDE7FPKZL4Z53
Netflix,https://netflix.com,victor.gidlow@email.com,Cp9p.pTMZQqWugIY1nZ8,,
Notion,https://notion.so,victor@northwind.studio,G16u0_RTnS1o7lTW_GNv,,
PayPal,https://paypal.com,victor.gidlow@email.com,W9Wz!X5U-rNL6NfwULOV,,3N4S4M2AT7I45FPY2PFQTMEWZ7ZCLQRX
Revolut,https://revolut.com,victor.gidlow@email.com,5Y7T33QcRL27#9H!wI4c,,
Slack,https://slack.com,victor@northwind.studio,HD!HBUg3IdeA-bnc2MoX,,
Spotify,https://spotify.com,victor.gidlow@email.com,s6.6KYG.l_Xx2wJiNwQU,,
Stripe,https://dashboard.stripe.com,victor@northwind.studio,70zd.Yd2jCLJrX6FUXp-,,AANBZ3QHBZTZFJBRGEGJSMLXFFNE66TA
X,https://x.com,victorgidlow,9s-QcnrGxw.jJxi.vLik,,A7M2E5HIJFPKBFUKUH34WNU44TOQIFSU
Zoom,https://zoom.us,victor@northwind.studio,5#BoOpi#bp9SnWl#WBSD,,
"""

    /// The demo cards, with the card networks' test numbers.
    static let cards = [
        CardFields(name: "Everyday Visa", holder: "Victor Gidlow", number: "4242 4242 4242 4242", expiry: "08/29", cvv: "123"),
        CardFields(name: "Travel Mastercard", holder: "Victor Gidlow", number: "5555 5555 5555 4444", expiry: "03/28", cvv: "456"),
        CardFields(name: "Work Amex", holder: "Victor Gidlow", number: "3782 822463 10005", expiry: "11/27", cvv: "7890"),
    ]

    /// The demo passkeys' sites and user names; their keys are made when the
    /// demo vault is filled in.
    static let passkeys = [
        ("github.com", "victorgidlow"),
        ("google.com", "victor.gidlow@email.com"),
        ("linkedin.com", "victor.gidlow@email.com"),
        ("paypal.com", "victor.gidlow@email.com"),
        ("shopify.com", "victor@northwind.studio"),
    ]

    /// Prepares the app for the demo vault: signs in as the test user, offers
    /// Face ID, and keeps the AutoFill guide and banner from covering the screens.
    ///
    /// - Parameter auth: The sign-in state to sign in.
    static func start(auth: AuthManager) {
        guard mode != nil else { return }
        let defaults = UserDefaults.standard
        defaults.set(true, forKey: "munin.biometrics.enabled")
        defaults.set(true, forKey: "munin.autofill.guideShown")
        defaults.set(true, forKey: "munin.autofill.bannerDismissed")
        auth.signInAsTestUser()
    }

    /// Writes the demo CSV to a temporary file for the import screenshot.
    ///
    /// - Returns: The file's URL, or `nil` in other modes or if it can't be written.
    static func importFile() -> URL? {
        guard mode == .importFile else { return nil }
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("demo-vault.csv")
        do {
            try Data(csv.utf8).write(to: url)
            return url
        } catch {
            return nil
        }
    }
}
#endif
