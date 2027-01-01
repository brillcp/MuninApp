import Foundation
import Observation

/// An observable model that loads, decrypts, and deletes the user's passkeys.
///
/// Each passkey's site, user name, user handle, and credential identifier are
/// decrypted on load; the private key stays encrypted. Passkeys are created
/// by the AutoFill extension when a site asks for one, so the app only lists
/// and deletes them.
///
/// A load replaces the passkeys' AutoFill suggestions, and a delete removes
/// its passkey's. Deletes show in the list immediately and are saved in the
/// background. ``clear()`` cancels deletes still in flight.
@Observable
final class PasskeysViewModel {
    /// The session that provides the vault key, such as ``VaultSession``.
    ///
    /// Read on each use, so a lock or a changed master password takes effect immediately.
    private let session: any VaultKeyProvider
    /// The API that loads and deletes the passkeys.
    private let api: any PasskeysAPI
    /// The signed-in user, whose identifier scopes the passkeys.
    private let user: any UserSession
    /// The AutoFill suggestions, kept in step with the passkeys.
    private let autoFill: any AutoFillSuggestions
    /// Deletes running in the background, cancelled by ``clear()``.
    private let saves = BackgroundSaves()

    /// All passkeys.
    private(set) var items: [PasskeyItem] = [] {
        didSet {
            recomputeVisibleItems()
            recomputeSelectedItem()
        }
    }
    /// A description of the last error, or of how many passkeys couldn't be decrypted.
    private(set) var errorMessage: String?
    /// A Boolean value that indicates whether the first load has finished, successfully or not.
    private(set) var hasLoaded = false
    /// The ``items`` matching ``searchText``, sorted by site, then user name.
    private(set) var visibleItems: [PasskeyItem] = []
    /// The passkey matching ``selection``, if it still exists.
    private(set) var selectedItem: PasskeyItem?
    /// A description of why a delete couldn't be saved to the server.
    ///
    /// The passkey, already removed from the list, is restored when this is set.
    var failureMessage: String?

    /// The search text that filters ``visibleItems`` by site and user name.
    var searchText = "" {
        didSet { recomputeVisibleItems() }
    }
    /// The identifier of the selected passkey.
    var selection: PasskeyItem.ID? {
        didSet { recomputeSelectedItem() }
    }

    /// Creates a view model.
    ///
    /// - Parameters:
    ///   - session: The session that provides the vault key.
    ///   - api: The API that stores the encrypted passkeys.
    ///   - user: The signed-in user.
    ///   - autoFill: The AutoFill suggestions, shared with the other models that change them.
    init(
        session: any VaultKeyProvider,
        api: any PasskeysAPI,
        user: any UserSession,
        autoFill: any AutoFillSuggestions
    ) {
        self.session = session
        self.api = api
        self.user = user
        self.autoFill = autoFill
    }
}

extension PasskeysViewModel: PasskeyImporting {}

// MARK: - Public functions
extension PasskeysViewModel {
    /// Loads passkeys from the server, decrypts them off the main actor, and
    /// replaces their AutoFill suggestions.
    ///
    /// Passkeys that fail to decrypt are counted in ``errorMessage``. Before
    /// sign-in, there are no passkeys.
    func refresh() async {
        guard user.isSignedIn else {
            hasLoaded = true
            return
        }
        do {
            let vault = try session.unlockedVault()
            let encrypted = try await api.passkeys()
            let decoded = await PasskeyDecoder.items(from: encrypted, vault: vault)
            // The vault may have locked while the passkeys were decrypting.
            guard session.vault?.userID == vault.userID else { return }
            items = decoded.items
            autoFill.replaceAll(with: decoded.items)
            errorMessage = decoded.failures > 0 ? Localized("vault.undecryptable", decoded.failures) : nil
            hasLoaded = true
        } catch is CancellationError {
            return
        } catch where Task.isCancelled {
            // A cancelled load isn't shown as an error.
            return
        } catch {
            errorMessage = error.muninDescription
            hasLoaded = true
        }
    }

    /// Removes a passkey from the list and its AutoFill suggestion immediately,
    /// and deletes it on the server in the background.
    ///
    /// The request includes the master password proof. If deletion fails, the
    /// passkey and its suggestion are restored and ``failureMessage``
    /// describes the error.
    func delete(_ item: PasskeyItem) {
        guard let vault = try? session.unlockedVault(),
              let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        if selection == item.id { selection = nil }
        items.remove(at: index)
        autoFill.remove([item])
        let api = api
        saves.run { [weak self] in
            do {
                try await api.deletePasskey(id: item.id, proof: vault.proof)
            } catch {
                guard let self, !Task.isCancelled else { return }
                items.insert(item, at: min(index, items.count))
                autoFill.replaceAll(with: items)
                failureMessage = error.muninDescription
            }
        }
    }

    /// Returns the passkeys that aren't stored yet, comparing credential identifiers.
    func newPasskeys(in passkeys: [ImportedPasskey]) -> [ImportedPasskey] {
        var seen = Set(items.map(\.credentialID))
        return passkeys.filter { seen.insert($0.credentialID).inserted }
    }

    /// Encrypts and stores passkeys received from another app, then reloads
    /// the list and its AutoFill suggestions.
    ///
    /// Stops at the first passkey that can't be saved; the ones before it stay saved.
    ///
    /// - Parameters:
    ///   - passkeys: The passkeys to save.
    ///   - progress: Called with the number saved so far after each one.
    /// - Returns: The number of passkeys added.
    func add(_ passkeys: [ImportedPasskey], progress: (Int) -> Void) async throws -> Int {
        guard !passkeys.isEmpty else { return 0 }
        let vault = try session.unlockedVault()
        var added = 0
        do {
            for passkey in passkeys {
                _ = try await api.createPasskey(try PasskeyDecoder.seal(passkey, vault: vault))
                added += 1
                progress(added)
            }
        } catch {
            await refresh()
            throw error
        }
        await refresh()
        return added
    }

    /// Removes all decrypted data and cancels deletes in flight, for example
    /// when the vault locks or the user signs out.
    func clear() {
        saves.cancelAll()
        items = []
        selection = nil
        searchText = ""
        errorMessage = nil
        hasLoaded = false
    }
}

// MARK: - Private functions
private extension PasskeysViewModel {
    /// Recomputes ``visibleItems``.
    ///
    /// It's stored rather than computed, so observers update only when the inputs change.
    func recomputeVisibleItems() {
        let filtered = searchText.isEmpty ? items : items.filter {
            $0.relyingParty.localizedCaseInsensitiveContains(searchText)
                || $0.userName.localizedCaseInsensitiveContains(searchText)
        }
        visibleItems = filtered.sorted {
            let order = $0.relyingParty.localizedCaseInsensitiveCompare($1.relyingParty)
            if order != .orderedSame { return order == .orderedAscending }
            return $0.userName.localizedCaseInsensitiveCompare($1.userName) == .orderedAscending
        }
    }

    /// Updates ``selectedItem`` to match the selection.
    func recomputeSelectedItem() {
        selectedItem = selection.flatMap { id in items.first { $0.id == id } }
    }
}
