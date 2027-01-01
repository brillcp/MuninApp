![icon](https://github.com/user-attachments/assets/4947bff9-c02e-41a0-ab7a-0272424aaa4f)

# Munin – Passwords and 2FA Authenticator

![platforms](https://img.shields.io/badge/Platforms-iOS%2026%2B%20%7C%20macOS%2026%2B-blue)
![swift](https://img.shields.io/badge/Swift-6-orange)
![tests](https://img.shields.io/github/actions/workflow/status/brillcp/MuninApp/tests.yml?branch=main&event=push&label=tests)
![release](https://img.shields.io/github/v/release/brillcp/MuninApp)
[![license](https://img.shields.io/github/license/brillcp/MuninApp)](/LICENSE)
![stars](https://img.shields.io/github/stars/brillcp/MuninApp?style=social)

Munin is an end-to-end encrypted password manager and two-factor authenticator
for iPhone, iPad, and Mac.

## Features

- **Passwords.** Store names, websites, usernames, passwords, and notes.
  Generate passwords, search, and sort the vault.
- **Cards.** Store payment cards with the cardholder, number, expiry date,
  security code, and a note. Numbers and codes are copied to a clipboard that
  clears itself.
- **Two-factor codes.** TOTP codes (SHA-1, SHA-256, SHA-512), added by scanning
  a QR code, opening an `otpauth://` link, or entering the setup key. Google
  Authenticator exports (`otpauth-migration://`) import several accounts at
  once.
- **Passkeys.** Create passkeys when a site offers them and sign in with them,
  on iPhone, iPad, and Mac. They're stored in the encrypted vault, so they're
  available on every device you sign in on.
- **AutoFill.** A credential provider extension fills passwords, passkeys,
  and one-time codes in Safari and other apps.
- **Import and export.** Import passwords, 2FA codes, cards, and passkeys
  straight from Apple Passwords and other apps that support credential
  exchange (*Export All Items to App*), without a file. Import CSV exports
  from other password managers, including Chrome, Apple Passwords, 1Password,
  Bitwarden, LastPass, Proton Pass, NordPass, and Firefox. Export passwords as
  CSV and 2FA accounts as `otpauth://` links.
- **Sign in with Apple.** No separate account or password to create.
- **Localization.** 20 languages: Chinese (Simplified), Czech, Danish, Dutch,
  English, Finnish, French, German, Greek, Icelandic, Italian, Japanese, Korean,
  Norwegian Bokmål, Polish, Portuguese (Brazil), Russian, Spanish, Swedish, and
  Ukrainian.

## Security

Everything you store is encrypted on your device before it's sent to the
server. The server stores ciphertext it can't read, and can't reset your
master password for you. See [SECURITY.md](SECURITY.md) for the cryptographic
design and how to report a vulnerability.

## Project structure

```
MuninApp/                 The app target
├── App/                  The macOS app delegate and menu bar commands (Find, Lock, sections)
├── Core/
│   ├── CredentialExchange/ Reading items that other apps send through credential exchange
│   ├── Debug/            The test user and demo vault, in Debug builds only
│   ├── DesignSystem/     Design tokens, shared components such as the list and detail layout, platform helpers, and AppKit color overrides
│   ├── Domain/           Password, card, and passkey items, the password generator, import protocols, and vault errors
│   ├── Passkeys/         Creating passkeys and signing in with them (WebAuthn, CBOR)
│   ├── Security/         The vault session's lock states, unlocking (shared with AutoFill), saving the vault key, master password rules, settings, and auto-lock
│   ├── Services/         The API protocol and client, sign-in, subscription, AutoFill suggestions, icons, updates
│   ├── Utilities/        Keychain, clipboard, localization helpers
│   └── Vault/            Encryption, key wrapping, decoding, TOTP, and CSV import/export
└── Features/
    ├── AddAccount/       Adding 2FA accounts by QR code, link, or setup key
    ├── AutoFill/         AutoFill setup guide and banner
    ├── Cards/            The card list, detail, and editor
    ├── Import/           Importing from a CSV file or another app, with its confirmation
    ├── Lock/             Sign-in and lock screen
    ├── Main/             The main window: sidebar, tabs, 2FA setup links, and the sheet for actions that need a subscription
    ├── MenuBar/          The Mac menu bar extra
    ├── Onboarding/       The welcome screen and vault setup before sign-in
    ├── Passkeys/         The passkey list and detail
    ├── Passwords/        The password list, detail, editor, and generator
    ├── Settings/         Settings and changing the master password
    ├── Subscription/     Paywall and subscription banners
    ├── TwoFactor/        The list of 2FA codes
    └── VaultKey/         Master password setup and the recovery key
MuninAutoFill/            The AutoFill credential provider extension: passwords, passkeys, and one-time codes
MuninTests/               Unit tests
MuninUITests/             App Store screenshots
Config/                   Build settings
fastlane/                 App Store screenshots and listing
```

## Requirements

Xcode 27.1 or later.

## Development

- **Munin Beta.** Debug builds are a separate app, *Munin Beta*, with the
  bundle identifier `dev.gidlof.Munin.debug` and a BETA icon, so they can be
  installed next to the App Store version. They have their own keychain, so
  you sign in and unlock them separately; the vault is the same.
- **Sign in with Apple.** Add `dev.gidlof.Munin.debug` to the client IDs of
  the Apple provider in Supabase, next to `dev.gidlof.Munin`.
- **Purchases.** The `MuninApp` scheme uses `Store.storekit`, so purchases
  work in Munin Beta without the App Store. The server can't verify those
  purchases, so Pro features work fully only against a local server, where
  `SUBSCRIPTION_REQUIRED` is off by default.
- **Passkeys and AutoFill.** Turn Munin Beta on in Settings › General ›
  AutoFill & Passwords. On the Mac, macOS can keep an Xcode build's old
  AutoFill settings; if the provider doesn't list passkeys, archive and run
  the app from `/Applications`. [webauthn.io](https://webauthn.io) is handy
  for creating a passkey and signing in with it.
- **Credential exchange.** In Apple Passwords, choose *File › Export All Items
  to App* and pick Munin Beta.

## License

Munin is licensed under the GNU General Public License v3.0. See
[LICENSE](LICENSE).
