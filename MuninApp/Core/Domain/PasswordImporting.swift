/// The passwords an import compares with and adds to, such as
/// ``PasswordsViewModel``; tests pass their own.
protocol PasswordImporting: AnyObject {
    /// A Boolean value that indicates whether the passwords have loaded.
    var hasLoaded: Bool { get }
    /// Loads the passwords.
    func refresh() async
    /// Returns the rows that aren't stored yet, comparing name, username, and
    /// website without regard to case or surrounding spaces.
    func newItems(in rows: [PasswordFields]) -> [PasswordFields]
    /// Encrypts and stores rows, a few at a time.
    ///
    /// - Returns: The number of rows saved.
    func add(_ rows: [PasswordFields]) async -> Int
}
