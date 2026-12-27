import AuthenticationServices

/// Manages the app's AutoFill keyboard suggestions.
///
/// Each password's username and website, and each passkey's user name and
/// site, are stored in the system's credential identity store so they appear
/// above the keyboard and in the system's passkey sheet. Passwords and private
/// keys are never stored there; choosing a suggestion opens the AutoFill
/// extension, which unlocks with Face ID or Touch ID first.
///
/// The store can only be replaced as a whole, so the last known suggestions
/// of each kind are kept here. A load replaces that kind's suggestions, and
/// the store is replaced with both kinds once both have loaded; until then,
/// a load only adds its suggestions, so the other kind's aren't removed. A
/// create, edit, or delete changes only that item's. Suggestions are removed
/// on sign-out. Changes have no effect while the app isn't enabled as an
/// AutoFill provider.
enum AutoFillIdentities {
    /// The password suggestions, or `nil` before the passwords load.
    private static var passwordIdentities: [any ASCredentialIdentity]?
    /// The passkey suggestions, or `nil` before the passkeys load.
    private static var passkeyIdentities: [any ASCredentialIdentity]?

    /// Replaces all password suggestions with the given items.
    static func replaceAll(with items: [PasswordItem]) {
        let identities = Self.identities(for: items)
        passwordIdentities = identities
        replaceStore(adding: identities)
    }

    /// Replaces all passkey suggestions with the given passkeys.
    static func replaceAll(with passkeys: [PasskeyItem]) {
        let identities = Self.identities(for: passkeys)
        passkeyIdentities = identities
        replaceStore(adding: identities)
    }

    /// Adds suggestions for new items.
    static func save(_ items: [PasswordItem]) {
        let identities = Self.identities(for: items)
        guard !identities.isEmpty else { return }
        passwordIdentities?.append(contentsOf: identities)
        Task {
            guard await isEnabled() else { return }
            try? await ASCredentialIdentityStore.shared.saveCredentialIdentities(identities)
        }
    }

    /// Replaces an edited item's suggestion.
    static func replace(_ original: PasswordItem, with updated: PasswordItem) {
        let removed = Self.identities(for: [original])
        let added = Self.identities(for: [updated])
        passwordIdentities?.removeAll { $0.recordIdentifier == original.id.uuidString }
        passwordIdentities?.append(contentsOf: added)
        Task {
            guard await isEnabled() else { return }
            let store = ASCredentialIdentityStore.shared
            if !removed.isEmpty { try? await store.removeCredentialIdentities(removed) }
            if !added.isEmpty { try? await store.saveCredentialIdentities(added) }
        }
    }

    /// Removes deleted items' suggestions.
    static func remove(_ items: [PasswordItem]) {
        remove(Self.identities(for: items), from: .passwords)
    }

    /// Removes deleted passkeys' suggestions.
    static func remove(_ passkeys: [PasskeyItem]) {
        remove(Self.identities(for: passkeys), from: .passkeys)
    }

    /// Removes all suggestions.
    static func removeAll() {
        passwordIdentities = nil
        passkeyIdentities = nil
        Task {
            try? await ASCredentialIdentityStore.shared.removeAllCredentialIdentities()
        }
    }
}

private extension AutoFillIdentities {
    /// The kept suggestions of one kind, for ``remove(_:from:)``.
    enum Kind {
        /// The password suggestions.
        case passwords
        /// The passkey suggestions.
        case passkeys
    }

    /// Replaces the store with both kinds of suggestions once both have
    /// loaded; until then, only adds the newly loaded ones.
    static func replaceStore(adding loaded: [any ASCredentialIdentity]) {
        let all = passwordIdentities.flatMap { passwords in passkeyIdentities.map { passwords + $0 } }
        Task {
            guard await isEnabled() else { return }
            let store = ASCredentialIdentityStore.shared
            if let all {
                try? await store.replaceCredentialIdentities(all)
            } else if !loaded.isEmpty {
                try? await store.saveCredentialIdentities(loaded)
            }
        }
    }

    /// Removes suggestions from the store and from the kept ones of their kind.
    static func remove(_ identities: [any ASCredentialIdentity], from kind: Kind) {
        guard !identities.isEmpty else { return }
        let removed = Set(identities.compactMap(\.recordIdentifier))
        switch kind {
        case .passwords:
            passwordIdentities?.removeAll { $0.recordIdentifier.map(removed.contains) ?? false }
        case .passkeys:
            passkeyIdentities?.removeAll { $0.recordIdentifier.map(removed.contains) ?? false }
        }
        Task {
            guard await isEnabled() else { return }
            try? await ASCredentialIdentityStore.shared.removeCredentialIdentities(identities)
        }
    }

    /// Returns the suggestions for items, skipping those without a website or username.
    static func identities(for items: [PasswordItem]) -> [any ASCredentialIdentity] {
        items.compactMap { item in
            guard let domain = item.domain, !item.username.isEmpty else { return nil }
            return ASPasswordCredentialIdentity(
                serviceIdentifier: ASCredentialServiceIdentifier(identifier: domain, type: .domain),
                user: item.username,
                recordIdentifier: item.id.uuidString
            )
        }
    }

    /// Returns the suggestions for passkeys.
    static func identities(for passkeys: [PasskeyItem]) -> [any ASCredentialIdentity] {
        passkeys.map { item in
            ASPasskeyCredentialIdentity(
                relyingPartyIdentifier: item.relyingParty,
                userName: item.userName,
                credentialID: item.credentialID,
                userHandle: item.userHandle,
                recordIdentifier: item.id.uuidString
            )
        }
    }

    /// Returns a Boolean value that indicates whether the app is an enabled AutoFill provider.
    static func isEnabled() async -> Bool {
        await ASCredentialIdentityStore.shared.state().isEnabled
    }
}

/// The AutoFill suggestions for passwords and passkeys.
///
/// Models receive it in their initializer, so tests can pass their own.
/// ``SystemAutoFillSuggestions`` uses the system's credential identity store.
protocol AutoFillSuggestions {
    /// Replaces all password suggestions with the given items.
    func replaceAll(with items: [PasswordItem])
    /// Replaces all passkey suggestions with the given passkeys.
    func replaceAll(with passkeys: [PasskeyItem])
    /// Adds suggestions for new items.
    func save(_ items: [PasswordItem])
    /// Replaces an item's suggestion after it's edited.
    func replace(_ original: PasswordItem, with updated: PasswordItem)
    /// Removes the suggestions for deleted items.
    func remove(_ items: [PasswordItem])
    /// Removes the suggestions for deleted passkeys.
    func remove(_ passkeys: [PasskeyItem])
    /// Removes every suggestion, for example on sign-out.
    func removeAll()
}

/// The suggestions in the system's credential identity store; see ``AutoFillIdentities``.
struct SystemAutoFillSuggestions: AutoFillSuggestions {
    /// Replaces all password suggestions with the given items.
    func replaceAll(with items: [PasswordItem]) {
        AutoFillIdentities.replaceAll(with: items)
    }

    /// Replaces all passkey suggestions with the given passkeys.
    func replaceAll(with passkeys: [PasskeyItem]) {
        AutoFillIdentities.replaceAll(with: passkeys)
    }

    /// Adds suggestions for new items.
    func save(_ items: [PasswordItem]) {
        AutoFillIdentities.save(items)
    }

    /// Replaces an item's suggestion after it's edited.
    func replace(_ original: PasswordItem, with updated: PasswordItem) {
        AutoFillIdentities.replace(original, with: updated)
    }

    /// Removes the suggestions for deleted items.
    func remove(_ items: [PasswordItem]) {
        AutoFillIdentities.remove(items)
    }

    /// Removes the suggestions for deleted passkeys.
    func remove(_ passkeys: [PasskeyItem]) {
        AutoFillIdentities.remove(passkeys)
    }

    /// Removes every suggestion.
    func removeAll() {
        AutoFillIdentities.removeAll()
    }
}
