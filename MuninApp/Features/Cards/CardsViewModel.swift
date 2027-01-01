import Foundation
import Observation

/// An observable model that loads, decrypts, and manages the user's stored cards.
///
/// Each card's name, cardholder, and last four digits are decrypted on load
/// for listing and searching. The number, expiry date, security code, and note
/// stay encrypted in memory until needed.
///
/// Creates, edits, and deletes show in the list immediately and are saved in
/// the background. ``clear()`` cancels saves still in flight.
@Observable
final class CardsViewModel {
    /// The session that provides the vault key, such as ``VaultSession``.
    ///
    /// Read on each use, so a lock or a changed master password takes effect immediately.
    private let session: any VaultKeyProvider
    /// The API that loads, saves, and deletes the cards.
    private let api: any CardsAPI
    /// The signed-in user, whose identifier scopes the cards.
    private let user: any UserSession
    /// Saves running in the background, cancelled by ``clear()``.
    private let saves = BackgroundSaves()
    /// The clipboard numbers and codes are copied to.
    private let clipboard: any Clipboard

    /// All cards, with the fields the list needs decrypted.
    private(set) var items: [CardItem] = [] {
        didSet {
            recomputeVisibleItems()
            recomputeSelectedItem()
        }
    }
    /// A description of the last error, or of how many cards couldn't be decrypted.
    private(set) var errorMessage: String?
    /// A Boolean value that indicates whether the first load has finished, successfully or not.
    private(set) var hasLoaded = false
    /// The ``items`` matching ``searchText``, sorted by name.
    private(set) var visibleItems: [CardItem] = []
    /// The card matching ``selection``, if it still exists.
    private(set) var selectedItem: CardItem?
    /// A description of why a create, edit, or delete couldn't be saved to the server.
    ///
    /// The change, already shown in the list, is reverted when this is set.
    var failureMessage: String?

    /// The search text that filters ``visibleItems`` by name and cardholder.
    var searchText = "" {
        didSet { recomputeVisibleItems() }
    }
    /// The identifier of the selected card.
    var selection: CardItem.ID? {
        didSet { recomputeSelectedItem() }
    }

    /// Creates a view model.
    ///
    /// - Parameters:
    ///   - session: The session that provides the vault key.
    ///   - api: The API that stores the encrypted cards.
    ///   - user: The signed-in user.
    ///   - clipboard: The clipboard numbers and codes are copied to.
    init(session: any VaultKeyProvider, api: any CardsAPI, user: any UserSession, clipboard: any Clipboard = SystemClipboard()) {
        self.session = session
        self.api = api
        self.user = user
        self.clipboard = clipboard
    }
}

extension CardsViewModel: CardImporting {}

// MARK: - Public functions
extension CardsViewModel {
    /// A card being edited, paired with its decrypted fields.
    struct EditDraft: Identifiable {
        /// The stored card.
        let item: CardItem
        /// The card's fields in plain text.
        let fields: CardFields
        /// The identifier of the stored card.
        var id: UUID { item.id }
    }

    /// Loads cards from the server and decrypts their name, cardholder, and
    /// last four digits off the main actor.
    ///
    /// Cards that fail to decrypt are counted in ``errorMessage``. Before
    /// sign-in, there are no cards.
    func refresh() async {
        guard user.isSignedIn else {
            hasLoaded = true
            return
        }
        do {
            let vault = try session.unlockedVault()
            let encrypted = try await api.cards()
            let decoded = await CardDecoder.items(from: encrypted, vault: vault)
            // The vault may have locked while the cards were decrypting.
            guard session.vault?.userID == vault.userID else { return }
            items = decoded.items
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

    /// Adds a new card to the list immediately and saves it to the server in the background.
    ///
    /// The card has a temporary identifier until the server assigns one. If
    /// saving fails, the card is removed and ``failureMessage`` describes the error.
    ///
    /// - Throws: An error if the fields can't be encrypted.
    func create(_ fields: CardFields) throws {
        let vault = try session.unlockedVault()
        let body = try CardDecoder.seal(fields, vault: vault)
        let placeholder = CardItem(
            id: UUID(), name: fields.name, holder: fields.holder, lastDigits: fields.lastDigits,
            encryptedNumber: body.number, encryptedExpiry: body.expiry, encryptedCVV: body.cvv,
            encryptedNote: body.note, lastUpdated: .now
        )
        items.append(placeholder)
        let api = api
        saves.run { [weak self] in
            do {
                let saved = CardDecoder.item(from: try await api.createCard(body), fields: fields)
                guard let self, !Task.isCancelled else { return }
                if let index = items.firstIndex(where: { $0.id == placeholder.id }) { items[index] = saved }
                if selection == placeholder.id { selection = saved.id }
            } catch {
                guard let self, !Task.isCancelled else { return }
                items.removeAll { $0.id == placeholder.id }
                if selection == placeholder.id { selection = nil }
                failureMessage = error.muninDescription
            }
        }
    }

    /// Updates a card in the list immediately and saves the change to the server in the background.
    ///
    /// The request includes the master password proof. If saving fails, the
    /// original card is restored and ``failureMessage`` describes the error.
    ///
    /// - Throws: An error if the fields can't be encrypted.
    func update(_ item: CardItem, with fields: CardFields) throws {
        let vault = try session.unlockedVault()
        let body = try CardDecoder.seal(fields, vault: vault)
        guard let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        let original = items[index]
        items[index] = CardItem(
            id: item.id, name: fields.name, holder: fields.holder, lastDigits: fields.lastDigits,
            encryptedNumber: body.number, encryptedExpiry: body.expiry, encryptedCVV: body.cvv,
            encryptedNote: body.note, lastUpdated: .now
        )
        let api = api
        saves.run { [weak self] in
            do {
                let saved = CardDecoder.item(from: try await api.updateCard(id: item.id, body, proof: vault.proof), fields: fields)
                guard let self, !Task.isCancelled else { return }
                if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = saved }
            } catch {
                guard let self, !Task.isCancelled else { return }
                if let index = items.firstIndex(where: { $0.id == item.id }) { items[index] = original }
                failureMessage = error.muninDescription
            }
        }
    }

    /// Removes a card from the list immediately and deletes it on the server in the background.
    ///
    /// The request includes the master password proof. If deletion fails, the
    /// card is restored and ``failureMessage`` describes the error.
    func delete(_ item: CardItem) {
        guard let vault = try? session.unlockedVault(),
              let index = items.firstIndex(where: { $0.id == item.id }) else { return }
        if selection == item.id { selection = nil }
        items.remove(at: index)
        let api = api
        saves.run { [weak self] in
            do {
                try await api.deleteCard(id: item.id, proof: vault.proof)
            } catch {
                guard let self, !Task.isCancelled else { return }
                items.insert(item, at: min(index, items.count))
                failureMessage = error.muninDescription
            }
        }
    }

    /// Returns the cards that aren't stored yet, comparing name and last
    /// four digits, case-insensitively.
    func newCards(in cards: [CardFields]) -> [CardFields] {
        /// A key for duplicate checks.
        func key(_ name: String, _ lastDigits: String) -> String {
            name.trimmingCharacters(in: .whitespaces).lowercased() + "\u{1F}" + lastDigits
        }
        var seen = Set(items.map { key($0.name, $0.lastDigits) })
        return cards.filter { seen.insert(key($0.name, $0.lastDigits)).inserted }
    }

    /// Encrypts and saves imported cards one at a time, adding each to the
    /// list once the server has stored it.
    ///
    /// Stops at the first card that can't be saved; the ones before it stay saved.
    ///
    /// - Parameters:
    ///   - cards: The cards to save.
    ///   - progress: Called with the number saved so far after each one.
    /// - Returns: The number of cards saved.
    func add(_ cards: [CardFields], progress: (Int) -> Void) async throws -> Int {
        let vault = try session.unlockedVault()
        var added = 0
        for fields in cards {
            let stored = try await api.createCard(try CardDecoder.seal(fields, vault: vault))
            items.append(CardDecoder.item(from: stored, fields: fields))
            added += 1
            progress(added)
        }
        return added
    }

    /// Returns the card with every field decrypted for editing.
    ///
    /// - Returns: The draft, or `nil` if the fields can't be decrypted, for
    ///   example while the vault is locked.
    func editDraft(for item: CardItem) -> EditDraft? {
        guard let number = try? decrypt(item.encryptedNumber, field: .number),
              let expiry = try? decrypt(item.encryptedExpiry, field: .expiry),
              let cvv = try? decrypt(item.encryptedCVV, field: .cvv),
              let note = try? decrypt(item.encryptedNote, field: .note) else { return nil }
        return EditDraft(item: item, fields: CardFields(
            name: item.name, holder: item.holder, number: number, expiry: expiry, cvv: cvv, note: note
        ))
    }

    /// Decrypts a single encrypted field, such as the number or security code.
    func decrypt(_ ciphertext: String, field: CardField) throws -> String {
        try CardDecoder.open(ciphertext, field, vault: try session.unlockedVault())
    }

    /// Decrypts and copies the card number or security code, which is cleared
    /// from the clipboard after a minute.
    func copySensitive(_ ciphertext: String, field: CardField) {
        do {
            clipboard.copySensitive(try decrypt(ciphertext, field: field).filter { !$0.isWhitespace })
        } catch {
            errorMessage = error.muninDescription
        }
    }

    /// Removes all decrypted data and cancels saves in flight, for example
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
private extension CardsViewModel {
    /// Recomputes ``visibleItems``.
    ///
    /// It's stored rather than computed, so observers update only when the inputs change.
    func recomputeVisibleItems() {
        let filtered = searchText.isEmpty ? items : items.filter {
            $0.name.localizedCaseInsensitiveContains(searchText)
                || $0.holder.localizedCaseInsensitiveContains(searchText)
        }
        visibleItems = filtered.sorted { $0.name.localizedCaseInsensitiveCompare($1.name) == .orderedAscending }
    }

    /// Updates ``selectedItem`` to match the selection.
    func recomputeSelectedItem() {
        selectedItem = selection.flatMap { id in items.first { $0.id == id } }
    }
}
