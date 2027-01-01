import Foundation

/// How the password list is sorted and split into letter sections, and how
/// the sort order is saved between launches.
///
/// Pure functions of the items and the order, so ``PasswordsViewModel`` only
/// decides when to apply them.
enum PasswordListOrder {
    /// The user defaults key for the sort order.
    private static let defaultsKey = "munin.vault.sort"
    /// The section letters in ascending order: #, A–Z, then Å, Ä, and Ö.
    private static let sectionLetters = ["#"] + "ABCDEFGHIJKLMNOPQRSTUVWXYZÅÄÖ".map(String.init)

    /// A column the list can be sorted by.
    enum Column: Hashable {
        /// The item's name.
        case title
        /// When the item was last edited.
        case dateEdited
    }

    /// A section of the list, grouped by first letter when sorted by title.
    struct Section: Identifiable {
        /// The section's letter: A–Z, Å, Ä, Ö, or # for digits and symbols.
        let letter: String
        /// The section's items, in the list's sort order.
        let items: [PasswordItem]
        /// The section's letter, which is unique within the list.
        var id: String { letter }
    }

    /// Returns the column a sort order sorts by.
    static func column(of order: [KeyPathComparator<PasswordItem>]) -> Column {
        order.first?.keyPath == \PasswordItem.name as PartialKeyPath<PasswordItem> ? .title : .dateEdited
    }

    /// Returns the comparator that sorts items by a column.
    ///
    /// - Parameters:
    ///   - column: The column to sort by.
    ///   - order: The sort direction.
    /// - Returns: The comparator.
    static func comparator(for column: Column, order: SortOrder) -> KeyPathComparator<PasswordItem> {
        switch column {
        case .title: KeyPathComparator(\PasswordItem.name, order: order)
        case .dateEdited: KeyPathComparator(\PasswordItem.lastUpdated, order: order)
        }
    }

    /// Groups items into sections by the first letter of their name.
    ///
    /// Items keep their order within each section. Sections run #, A–Z, Å, Ä,
    /// Ö, and are reversed when the order is descending.
    static func sections(for items: [PasswordItem], order: SortOrder) -> [Section] {
        let grouped = Dictionary(grouping: items, by: sectionLetter(for:))
        let letters = order == .reverse ? Array(sectionLetters.reversed()) : sectionLetters
        return letters.compactMap { letter in
            grouped[letter].map { Section(letter: letter, items: $0) }
        }
    }

    /// Returns the section letter for an item.
    ///
    /// The letter is the name's uppercased first character, with diacritics
    /// removed except on Å, Ä, and Ö. Digits, symbols, other scripts, and
    /// empty names use #.
    static func sectionLetter(for item: PasswordItem) -> String {
        guard let first = item.name.trimmingCharacters(in: .whitespacesAndNewlines).first else { return "#" }
        let letter = String(first).uppercased()
        if ["Å", "Ä", "Ö"].contains(letter) { return letter }
        let folded = letter.folding(options: .diacriticInsensitive, locale: nil)
        return sectionLetters.contains(folded) ? folded : "#"
    }

    /// Returns the saved sort order, or ascending by name if none is saved.
    static func saved(in defaults: UserDefaults) -> [KeyPathComparator<PasswordItem>] {
        switch defaults.string(forKey: defaultsKey) {
        case "name.reverse": [KeyPathComparator(\PasswordItem.name, order: .reverse)]
        case "lastUpdated": [KeyPathComparator(\PasswordItem.lastUpdated)]
        case "lastUpdated.reverse": [KeyPathComparator(\PasswordItem.lastUpdated, order: .reverse)]
        default: [KeyPathComparator(\PasswordItem.name)]
        }
    }

    /// Saves a sort order so it's restored at the next launch.
    static func save(_ order: [KeyPathComparator<PasswordItem>], in defaults: UserDefaults) {
        guard let primary = order.first else { return }
        let column = column(of: order) == .title ? "name" : "lastUpdated"
        let key = primary.order == .reverse ? "\(column).reverse" : column
        defaults.set(key, forKey: defaultsKey)
    }
}
