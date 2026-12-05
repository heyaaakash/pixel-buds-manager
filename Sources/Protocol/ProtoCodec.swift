import Foundation

/// Value type representing decoded Protocol Buffer fields.
public enum ProtoValue: Equatable, Sendable {
    case varint(UInt64)
    case fixed64(UInt64)
    case bytes([UInt8])
    case fixed32(UInt32)

    public var asUInt64: UInt64? {
        if case .varint(let v) = self { return v }
        return nil
    }

    public var asBool: Bool? {
        if case .varint(let v) = self { return v != 0 }
        return nil
    }

    public var asInt32: Int32? {
        if case .varint(let v) = self { return Int32(truncatingIfNeeded: v) }
        return nil
    }

    public var asUInt32Fixed: UInt32? {
        if case .fixed32(let v) = self { return v }
        return nil
    }

    public var asFloat: Float? {
        if case .fixed32(let v) = self { return Float(bitPattern: v) }
        return nil
    }

    public var asBytes: [UInt8]? {
        if case .bytes(let b) = self { return b }
        return nil
    }

    public var asString: String? {
        guard let b = asBytes else { return nil }
        return String(bytes: b, encoding: .utf8)
    }
}

/// Lightweight protobuf writer for creating requests and command payloads.
public struct ProtoWriter {
    public private(set) var bytes: [UInt8] = []

    public init() {}

    public mutating func varint(_ value: UInt64) {
        var v = value
        repeat {
            var byte = UInt8(v & 0x7F)
            v >>= 7
            if v != 0 { byte |= 0x80 }
            bytes.append(byte)
        } while v != 0
    }

    private mutating func writeKey(_ field: Int, wireType: UInt8) {
        varint((UInt64(field) << 3) | UInt64(wireType))
    }

    public mutating func field(_ fieldNumber: Int, varint value: UInt64) {
        writeKey(fieldNumber, wireType: 0)
        varint(value)
    }

    public mutating func field(_ fieldNumber: Int, bool value: Bool) {
        writeKey(fieldNumber, wireType: 0)
        varint(value ? 1 : 0)
    }

    public mutating func field(_ fieldNumber: Int, int32 value: Int32) {
        writeKey(fieldNumber, wireType: 0)
        varint(UInt64(bitPattern: Int64(value)))
    }

    public mutating func field(_ fieldNumber: Int, fixed32 value: UInt32) {
        writeKey(fieldNumber, wireType: 5)
        for i in 0..<4 {
            bytes.append(UInt8((value >> (8 * UInt32(i))) & 0xFF))
        }
    }

    public mutating func field(_ fieldNumber: Int, float value: Float) {
        self.field(fieldNumber, fixed32: value.bitPattern)
    }

    public mutating func field(_ fieldNumber: Int, bytes value: [UInt8]) {
        writeKey(fieldNumber, wireType: 2)
        varint(UInt64(value.count))
        bytes.append(contentsOf: value)
    }

    public mutating func field(_ fieldNumber: Int, string value: String) {
        let utf8 = [UInt8](value.utf8)
        self.field(fieldNumber, bytes: utf8)
    }
}

/// Lightweight protobuf reader for parsing device responses.
public struct ProtoReader {
    private let bytes: [UInt8]
    private var index: Int

    public init(_ bytes: [UInt8]) {
        self.bytes = bytes
        self.index = 0
    }

    private mutating func readVarint() -> UInt64? {
        var acc: UInt64 = 0
        var shift: UInt64 = 0
        while index < bytes.count {
            let b = bytes[index]
            index += 1
            acc |= UInt64(b & 0x7F) << shift
            if b & 0x80 == 0 { return acc }
            shift += 7
            if shift > 63 { return nil }
        }
        return nil
    }

    public mutating func next() -> (field: Int, value: ProtoValue)? {
        guard index < bytes.count, let tag = readVarint() else { return nil }
        let fieldNumber = Int(tag >> 3)
        let wireType = UInt8(tag & 0x07)

        switch wireType {
        case 0: // Varint
            guard let val = readVarint() else { return nil }
            return (fieldNumber, .varint(val))

        case 1: // 64-bit
            guard index + 8 <= bytes.count else { return nil }
            var val: UInt64 = 0
            for j in 0..<8 {
                val |= UInt64(bytes[index + j]) << (8 * UInt64(j))
            }
            index += 8
            return (fieldNumber, .fixed64(val))

        case 2: // Length-delimited (bytes, strings, embedded messages)
            guard let len = readVarint(), index + Int(len) <= bytes.count else { return nil }
            let sub = Array(bytes[index..<(index + Int(len))])
            index += Int(len)
            return (fieldNumber, .bytes(sub))

        case 5: // 32-bit
            guard index + 4 <= bytes.count else { return nil }
            var val: UInt32 = 0
            for j in 0..<4 {
                val |= UInt32(bytes[index + j]) << (8 * UInt32(j))
            }
            index += 4
            return (fieldNumber, .fixed32(val))

        default:
            return nil
        }
    }

    /// Parses bytes into a map of single fields.
    public static func fields(_ bytes: [UInt8]) -> [Int: ProtoValue] {
        var reader = ProtoReader(bytes)
        var out: [Int: ProtoValue] = [:]
        while let (f, v) = reader.next() {
            out[f] = v
        }
        return out
    }

    /// Parses bytes collecting repeated fields.
    public static func repeatedFields(_ bytes: [UInt8]) -> [Int: [ProtoValue]] {
        var reader = ProtoReader(bytes)
        var out: [Int: [ProtoValue]] = [:]
        while let (f, v) = reader.next() {
            out[f, default: []].append(v)
        }
        return out
    }
}
