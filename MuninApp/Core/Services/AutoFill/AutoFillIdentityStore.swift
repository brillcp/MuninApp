import AuthenticationServices

/// The AutoFill suggestions for passwords and passkeys.
///
/// Models receive it in their initializer, so tests can pass their own.
/// ``AutoFillIdentityStore`` uses the system's credential identity store.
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

/// Manages the app's AutoFill suggestions.
///
/// Each password's username and website, and each passkey's user name and
/// site, are stored in the system's credential identity store so they appear
/// above the keyboard and in the system's passkey sheet. Passwords and private
/// keys are never stored there; choosing a suggestion opens the AutoFill
/// extension, which unlocks with Face ID or Touch ID first.
///
/// The system store can only be replaced as a whole, so this object keeps the
/// last known suggestions of each kind. A load replaces that kind's
/// suggestions, and the store is replaced with both kinds once both have
/// loaded; until then, a load only adds its suggestions, so the other kind's
/// aren't removed. A create, edit, or delete changes only that item's.
/// Suggestions are removed on sign-out.
///
/// The app shares one instance between every model that changes suggestions,
/// so both kinds are known. Changes reach the system store in the order
/// they're made, and have no effect while the app isn't enabled as an
/// AutoFill provider.
final class AutoFillIdentityStore: AutoFillSuggestions {
    /// The system's credential identity store.
    private let store: any CredentialIdentityStoring
    /// The password suggestions, or `nil` before the passwords load.
    private var passwordIdentities: [any ASCredentialIdentity]?
    /// The passkey suggestions, or `nil` before the passkeys load.
    private var passkeyIdentities: [any ASCredentialIdentity]?
    /// The last change sent to the system store; the next one waits for it.
    private var lastChange: Task<Void, Never>?

    /// Creates a store.
    ///
    /// - Parameter store: The system's credential identity store.
    init(store: any CredentialIdentityStoring = SystemCredentialIdentityStore()) {
        self.store = store
    }
}

// MARK: - Public functions
extension AutoFillIdentityStore {
    /// Replaces all password suggestions with the given items.
    func replaceAll(with items: [PasswordItem]) {
        let identities = Self.identities(for: items)
        passwordIdentities = identities
        replaceStore(adding: identities)
    }

    /// Replaces all passkey suggestions with the given passkeys.
    func replaceAll(with passkeys: [PasskeyItem]) {
        let identities = Self.identities(for: passkeys)
        passkeyIdentities = identities
        replaceStore(adding: identities)
    }

    /// Adds suggestions for new items.
    func save(_ items: [PasswordItem]) {
        let identities = Self.identities(for: items)
        guard !identities.isEmpty else { return }
        passwordIdentities?.append(contentsOf: identities)
        enqueue { await $0.save(identities) }
    }

    /// Replaces an edited item's suggestion.
    func replace(_ original: PasswordItem, with updated: PasswordItem) {
        let removed = Self.identities(for: [original])
        let added = Self.identities(for: [updated])
        passwordIdentities?.removeAll { $0.recordIdentifier == original.id.uuidString }
        passwordIdentities?.append(contentsOf: added)
        enqueue { store in
            if !removed.isEmpty { await store.remove(removed) }
            if !added.isEmpty { await store.save(added) }
        }
    }

    /// Removes deleted items' suggestions.
    func remove(_ items: [PasswordItem]) {
        let identities = Self.identities(for: items)
        guard !identities.isEmpty else { return }
        passwordIdentities?.removeAll(where: Self.matching(identities))
        enqueue { await $0.remove(identities) }
    }

    /// Removes deleted passkeys' suggestions.
    func remove(_ passkeys: [PasskeyItem]) {
        let identities = Self.identities(for: passkeys)
        guard !identities.isEmpty else { return }
        passkeyIdentities?.removeAll(where: Self.matching(identities))
        enqueue { await $0.remove(identities) }
    }

    /// Removes all suggestions, even while the app isn't an enabled AutoFill provider.
    func removeAll() {
        passwordIdentities = nil
        passkeyIdentities = nil
        enqueue(requiresEnabled: false) { await $0.removeAll() }
    }

    /// Waits until every change made so far has reached the system store.
    func settle() async {
        await lastChange?.value
    }
}

// MARK: - Private functions
private extension AutoFillIdentityStore {
    /// Replaces the system store with both kinds of suggestions once both
    /// have loaded; until then, only adds the newly loaded ones.
    func replaceStore(adding loaded: [any ASCredentialIdentity]) {
        let all = passwordIdentities.flatMap { passwords in passkeyIdentities.map { passwords + $0 } }
        enqueue { store in
            if let all {
                await store.replace(with: all)
            } else if !loaded.isEmpty {
                await store.save(loaded)
            }
        }
    }

    /// Sends a change to the system store after the previous one.
    ///
    /// - Parameters:
    ///   - requiresEnabled: Whether to skip the change while the app isn't an
    ///     enabled AutoFill provider.
    ///   - change: The change.
    func enqueue(requiresEnabled: Bool = true, _ change: @escaping (any CredentialIdentityStoring) async -> Void) {
        let previous = lastChange
        let store = store
        lastChange = Task {
            await previous?.value
            if requiresEnabled, !(await store.isEnabled()) { return }
            await change(store)
        }
    }

    /// Returns a test that matches identities with the same record identifier
    /// as any of the given ones.
    static func matching(_ identities: [any ASCredentialIdentity]) -> (any ASCredentialIdentity) -> Bool {
        let removed = Set(identities.compactMap(\.recordIdentifier))
        return { $0.recordIdentifier.map(removed.contains) ?? false }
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
}

/// The system's credential identity store, as ``AutoFillIdentityStore`` uses it.
///
/// ``SystemCredentialIdentityStore`` is the real one; tests pass their own.
protocol CredentialIdentityStoring {
    /// Returns a Boolean value that indicates whether the app is an enabled AutoFill provider.
    func isEnabled() async -> Bool
    /// Adds suggestions.
    func save(_ identities: [any ASCredentialIdentity]) async
    /// Replaces every suggestion with the given ones.
    func replace(with identities: [any ASCredentialIdentity]) async
    /// Removes suggestions.
    func remove(_ identities: [any ASCredentialIdentity]) async
    /// Removes every suggestion.
    func removeAll() async
}

/// The shared `ASCredentialIdentityStore`. Errors are ignored: suggestions
/// are a convenience, and the next load replaces them again.
struct SystemCredentialIdentityStore: CredentialIdentityStoring {
    /// Returns a Boolean value that indicates whether the app is an enabled AutoFill provider.
    func isEnabled() async -> Bool {
        await ASCredentialIdentityStore.shared.state().isEnabled
    }

    /// Adds suggestions.
    func save(_ identities: [any ASCredentialIdentity]) async {
        try? await ASCredentialIdentityStore.shared.saveCredentialIdentities(identities)
    }

    /// Replaces every suggestion with the given ones.
    func replace(with identities: [any ASCredentialIdentity]) async {
        try? await ASCredentialIdentityStore.shared.replaceCredentialIdentities(identities)
    }

    /// Removes suggestions.
    func remove(_ identities: [any ASCredentialIdentity]) async {
        try? await ASCredentialIdentityStore.shared.removeCredentialIdentities(identities)
    }

    /// Removes every suggestion.
    func removeAll() async {
        try? await ASCredentialIdentityStore.shared.removeAllCredentialIdentities()
    }
}
