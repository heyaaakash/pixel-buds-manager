import Foundation

/// High-Level Data Link Control (HDLC) frame.
public struct HDLCFrame: Equatable, Sendable {
    public var address: UInt32
    public var control: UInt8
    public var data: [UInt8]

    public init(address: UInt32, control: UInt8 = 0x03, data: [UInt8]) {
        self.address = address
        self.control = control
        self.data = data
    }
}

/// HDLC encoder & decoder following the Pigweed wire format.
public enum HDLC {
    public static let flag: UInt8 = 0x7E
    public static let escape: UInt8 = 0x7D
    public static let escapeMask: UInt8 = 0x20

    /// Encodes a complete HDLC frame with address, control byte, payload, CRC32, and byte escaping.
    public static func encode(_ frame: HDLCFrame) -> [UInt8] {
        var unescaped = HDLCVarint.encode(frame.address)
        unescaped.append(frame.control)
        unescaped.append(contentsOf: frame.data)

        let crc = CRC32.compute(unescaped)
        for i in 0..<4 {
            unescaped.append(UInt8((crc >> (8 * UInt32(i))) & 0xFF))
        }

        var out: [UInt8] = [flag]
        out.reserveCapacity(unescaped.count + 8)

        for b in unescaped {
            if b == escape || b == flag {
                out.append(escape)
                out.append(b ^ escapeMask)
            } else {
                out.append(b)
            }
        }
        out.append(flag)
        return out
    }

    /// Decodes an unescaped body payload into an HDLCFrame, validating the CRC32.
    public static func decodePayload(_ raw: [UInt8]) -> HDLCFrame? {
        guard raw.count >= 6 else { return nil } // Min: 1 varint + 1 control + 4 crc
        let body = Array(raw[0..<(raw.count - 4)])
        var expectedCrc: UInt32 = 0
        for i in 0..<4 {
            expectedCrc |= UInt32(raw[raw.count - 4 + i]) << (8 * UInt32(i))
        }

        guard CRC32.compute(body) == expectedCrc else { return nil }
        guard let (address, used) = HDLCVarint.decode(body[0...]), used < body.count else { return nil }

        let control = body[used]
        let data = Array(body[(used + 1)...])
        return HDLCFrame(address: address, control: control, data: data)
    }
}

/// Streaming HDLC de-framer capable of handling chunked and split Bluetooth RFCOMM data packets.
public struct HDLCDecoder {
    private var current: [UInt8] = []
    private var inFrame = false
    private var escaping = false

    public init() {}

    public mutating func reset() {
        current.removeAll(keepingCapacity: true)
        inFrame = false
        escaping = false
    }

    /// Pushes a new buffer chunk from the RFCOMM socket and returns any completed, CRC-verified frames.
    public mutating func push(_ incoming: [UInt8]) -> [HDLCFrame] {
        var frames: [HDLCFrame] = []
        for b in incoming {
            if b == HDLC.flag {
                if inFrame, !current.isEmpty, let frame = HDLC.decodePayload(current) {
                    frames.append(frame)
                }
                current.removeAll(keepingCapacity: true)
                inFrame = true
                escaping = false
                continue
            }

            guard inFrame else { continue }

            if escaping {
                current.append(b ^ HDLC.escapeMask)
                escaping = false
            } else if b == HDLC.escape {
                escaping = true
            } else {
                current.append(b)
            }
        }
        return frames
    }
}
