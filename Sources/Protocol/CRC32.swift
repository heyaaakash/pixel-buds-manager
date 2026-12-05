import Foundation

/// IEEE 802.3 32-bit Cyclic Redundancy Check (reflected, polynomial 0xEDB88320).
/// Matches the CRC-32 algorithm used by Pigweed HDLC framing on Google Pixel Buds.
public enum CRC32 {
    private static let table: [UInt32] = {
        (0..<256).map { i -> UInt32 in
            var c = UInt32(i)
            for _ in 0..<8 {
                c = (c & 1) != 0 ? (0xEDB8_8320 ^ (c >> 1)) : (c >> 1)
            }
            return c
        }
    }()

    public static func compute<S: Sequence>(_ bytes: S) -> UInt32 where S.Element == UInt8 {
        var state: UInt32 = 0xFFFF_FFFF
        for b in bytes {
            state = table[Int(UInt8(truncatingIfNeeded: state) ^ b)] ^ (state >> 8)
        }
        return ~state
    }

    public static func compute(_ data: Data) -> UInt32 {
        compute([UInt8](data))
    }
}
