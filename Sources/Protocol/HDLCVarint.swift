import Foundation

/// HDLC variable-length integer encoding as defined in Pigweed HDLC.
/// 7 bits per byte, bit 0 is termination flag (0 = more bytes follow, 1 = final byte).
public enum HDLCVarint {
    public static func encode(_ value: UInt32) -> [UInt8] {
        var num = value
        var out: [UInt8] = []
        while (num >> 7) != 0 {
            out.append(UInt8((num & 0x7F) << 1))
            num >>= 7
        }
        out.append(UInt8((num & 0x7F) << 1) | 1)
        return out
    }

    public static func decode(_ bytes: ArraySlice<UInt8>) -> (value: UInt32, count: Int)? {
        var acc: UInt64 = 0
        for (i, b) in bytes.enumerated() {
            acc |= UInt64(b >> 1) << (i * 7)
            if acc > UInt64(UInt32.max) { return nil }
            if b & 0x01 == 0x01 {
                return (UInt32(acc), i + 1)
            }
        }
        return nil
    }

    public static func decode(_ bytes: [UInt8]) -> (value: UInt32, count: Int)? {
        decode(bytes[...])
    }
}
