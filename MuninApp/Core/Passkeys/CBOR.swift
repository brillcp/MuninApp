import Foundation

/// The subset of CBOR (RFC 8949) that passkeys use: integers, byte and text
/// strings, and maps.
///
/// Encoding follows CTAP2's canonical form: integers and lengths in their
/// shortest form, and map keys in the order they're given, which callers keep
/// canonical (shorter keys first, then by their encoded bytes).
nonisolated enum CBOR: Equatable, Sendable {
    /// A non-negative or negative integer.
    case integer(Int64)
    /// A byte string.
    case bytes(Data)
    /// A UTF-8 text string.
    case text(String)
    /// A map, with its entries in canonical order.
    case map([(key: CBOR, value: CBOR)])

    /// The value's encoded bytes.
    var encoded: Data {
        var data = Data()
        append(to: &data)
        return data
    }

    static func == (lhs: CBOR, rhs: CBOR) -> Bool {
        lhs.encoded == rhs.encoded
    }
}

nonisolated private extension CBOR {
    /// The major types of the values this encoder writes.
    nonisolated enum MajorType: UInt8 {
        /// An unsigned integer.
        case unsigned = 0
        /// A negative integer, stored as -1 minus the value.
        case negative = 1
        /// A byte string.
        case bytes = 2
        /// A UTF-8 text string.
        case text = 3
        /// A map of key-value pairs.
        case map = 5
    }

    /// Appends the value's encoding.
    func append(to data: inout Data) {
        switch self {
        case .integer(let value) where value >= 0:
            Self.appendHead(.unsigned, UInt64(value), to: &data)
        case .integer(let value):
            Self.appendHead(.negative, UInt64(-1 - value), to: &data)
        case .bytes(let bytes):
            Self.appendHead(.bytes, UInt64(bytes.count), to: &data)
            data.append(bytes)
        case .text(let string):
            let utf8 = Data(string.utf8)
            Self.appendHead(.text, UInt64(utf8.count), to: &data)
            data.append(utf8)
        case .map(let entries):
            Self.appendHead(.map, UInt64(entries.count), to: &data)
            for entry in entries {
                entry.key.append(to: &data)
                entry.value.append(to: &data)
            }
        }
    }

    /// Appends a major type and its argument in the shortest form.
    static func appendHead(_ type: MajorType, _ argument: UInt64, to data: inout Data) {
        let major = type.rawValue << 5
        switch argument {
        case 0..<24:
            data.append(major | UInt8(argument))
        case 24...UInt64(UInt8.max):
            data.append(major | 24)
            data.append(UInt8(argument))
        case 256...UInt64(UInt16.max):
            data.append(major | 25)
            data.append(contentsOf: withUnsafeBytes(of: UInt16(argument).bigEndian, Array.init))
        case 65_536...UInt64(UInt32.max):
            data.append(major | 26)
            data.append(contentsOf: withUnsafeBytes(of: UInt32(argument).bigEndian, Array.init))
        default:
            data.append(major | 27)
            data.append(contentsOf: withUnsafeBytes(of: argument.bigEndian, Array.init))
        }
    }
}
