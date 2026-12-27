import Foundation
@testable import MuninApp
import Testing

@Suite("CBOR")
struct CBORTests {
    /// RFC 8949 appendix A examples for the value types the encoder supports.
    nonisolated static let vectors: [(CBOR, String)] = [
        (.integer(0), "00"),
        (.integer(1), "01"),
        (.integer(10), "0a"),
        (.integer(23), "17"),
        (.integer(24), "1818"),
        (.integer(25), "1819"),
        (.integer(100), "1864"),
        (.integer(1000), "1903e8"),
        (.integer(1_000_000), "1a000f4240"),
        (.integer(1_000_000_000_000), "1b000000e8d4a51000"),
        (.integer(-1), "20"),
        (.integer(-10), "29"),
        (.integer(-100), "3863"),
        (.integer(-1000), "3903e7"),
        (.bytes(Data()), "40"),
        (.bytes(Data([1, 2, 3, 4])), "4401020304"),
        (.text(""), "60"),
        (.text("a"), "6161"),
        (.text("IETF"), "6449455446"),
        (.text("ü"), "62c3bc"),
        (.map([]), "a0"),
        (.map([(.integer(1), .integer(2)), (.integer(3), .integer(4))]), "a201020304"),
    ]

    @Test("Encodes RFC 8949 examples", arguments: vectors)
    func encode(value: CBOR, hex: String) {
        #expect(value.encoded.hexString == hex)
    }
}

extension Data {
    /// The bytes as lowercase hexadecimal.
    var hexString: String {
        map { String(format: "%02x", $0) }.joined()
    }
}
