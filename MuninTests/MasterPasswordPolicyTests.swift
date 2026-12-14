@testable import MuninApp
import Testing

@Suite("Master password requirements")
struct MasterPasswordPolicyTests {
    @Test("Accepts passwords that meet every requirement", arguments: [
        "abcdefgh12!",
        "abcdef12-x",
        "Correct horse 42;",
        "ÅÄÖåäö12_x",
    ])
    func accepts(_ password: String) {
        #expect(MasterPasswordPolicy.accepts(password))
        #expect(MasterPasswordPolicy.problem(with: password) == nil)
    }

    @Test("Reports the first unmet requirement", arguments: [
        ("ab12!", MasterPasswordPolicy.Requirement.length),
        ("abcdefghij1!", .digits),
        ("abcdefgh123", .symbol),
        ("abcd efgh 12", .symbol),
    ])
    func rejects(_ password: String, unmet: MasterPasswordPolicy.Requirement) {
        #expect(!MasterPasswordPolicy.accepts(password))
        #expect(MasterPasswordPolicy.problem(with: password) == unmet.problem)
        #expect(!unmet.isMet(by: password))
    }

    @Test("Checks each requirement on its own")
    func requirements() {
        #expect(MasterPasswordPolicy.Requirement.length.isMet(by: String(repeating: "a", count: 10)))
        #expect(!MasterPasswordPolicy.Requirement.length.isMet(by: String(repeating: "a", count: 9)))
        #expect(MasterPasswordPolicy.Requirement.digits.isMet(by: "a1b2"))
        #expect(!MasterPasswordPolicy.Requirement.digits.isMet(by: "a1b"))
        #expect(MasterPasswordPolicy.Requirement.symbol.isMet(by: "a.b"))
        #expect(MasterPasswordPolicy.Requirement.symbol.isMet(by: "a+b"))
        #expect(!MasterPasswordPolicy.Requirement.symbol.isMet(by: "a b"))
    }
}
