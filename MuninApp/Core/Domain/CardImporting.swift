/// The cards an import compares with and adds to, such as
/// ``CardsViewModel``; tests pass their own.
protocol CardImporting: AnyObject {
    /// A Boolean value that indicates whether the cards have loaded.
    var hasLoaded: Bool { get }
    /// Loads the cards.
    func refresh() async
    /// Returns the cards that aren't stored yet.
    func newCards(in cards: [CardFields]) -> [CardFields]
    /// Encrypts and stores cards.
    ///
    /// - Returns: The number of cards added.
    func add(_ cards: [CardFields]) throws -> Int
}
