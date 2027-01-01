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
    /// - Parameters:
    ///   - cards: The cards to save.
    ///   - progress: Called with the number saved so far after each one.
    /// - Returns: The number of cards saved.
    func add(_ cards: [CardFields], progress: (Int) -> Void) async throws -> Int
}
