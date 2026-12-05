import Foundation

/// Pigweed 65599 polynomial hash algorithm used to hash service and method names.
public enum PwHash {
    public static func hash65599(_ str: String) -> UInt32 {
        var hash = UInt32(truncatingIfNeeded: str.unicodeScalars.count)
        var coef: UInt32 = 65599
        for scalar in str.unicodeScalars {
            hash = hash &+ (coef &* scalar.value)
            coef = coef &* 65599
        }
        return hash
    }
}

/// Pigweed RPC Packet Types.
public enum PacketType: UInt64, Sendable {
    case request = 0
    case response = 1
    case clientStream = 2
    case clientError = 4
    case serverError = 5
    case serverStream = 7
    case clientStreamEnd = 8
}

/// Pigweed RPC wire packet (wrapped inside HDLC frames).
public struct RpcPacket: Equatable, Sendable {
    public var type: UInt64
    public var channelId: UInt32
    public var serviceId: UInt32
    public var methodId: UInt32
    public var payload: [UInt8]
    public var status: UInt32
    public var callId: UInt32

    public init(
        type: UInt64 = 0,
        channelId: UInt32 = 0,
        serviceId: UInt32 = 0,
        methodId: UInt32 = 0,
        payload: [UInt8] = [],
        status: UInt32 = 0,
        callId: UInt32 = 0
    ) {
        self.type = type
        self.channelId = channelId
        self.serviceId = serviceId
        self.methodId = methodId
        self.payload = payload
        self.status = status
        self.callId = callId
    }

    /// Encodes this RPC packet to protobuf format.
    public func encoded() -> [UInt8] {
        var w = ProtoWriter()
        if type != 0 { w.field(1, varint: type) }
        if channelId != 0 { w.field(2, varint: UInt64(channelId)) }
        if serviceId != 0 { w.field(3, fixed32: serviceId) }
        if methodId != 0 { w.field(4, fixed32: methodId) }
        if !payload.isEmpty { w.field(5, bytes: payload) }
        if status != 0 { w.field(6, varint: UInt64(status)) }
        if callId != 0 { w.field(7, varint: UInt64(callId)) }
        return w.bytes
    }

    /// Decodes an RPC packet from protobuf bytes.
    public static func decode(_ bytes: [UInt8]) -> RpcPacket {
        var p = RpcPacket()
        let f = ProtoReader.fields(bytes)
        p.type = f[1]?.asUInt64 ?? 0
        p.channelId = UInt32(truncatingIfNeeded: f[2]?.asUInt64 ?? 0)
        p.serviceId = f[3]?.asUInt32Fixed ?? 0
        p.methodId = f[4]?.asUInt32Fixed ?? 0
        p.payload = f[5]?.asBytes ?? []
        p.status = UInt32(truncatingIfNeeded: f[6]?.asUInt64 ?? 0)
        p.callId = UInt32(truncatingIfNeeded: f[7]?.asUInt64 ?? 0)
        return p
    }
}

/// Address resolution and channel mappings for Google Pixel Buds Maestro protocol.
public enum MaestroAddr {
    public static let maestroA: UInt32 = 10
    public static let maestroB: UInt32 = 13
    public static let peerCase: UInt32 = 2
    public static let leftBtCore: UInt32 = 3
    public static let rightBtCore: UInt32 = 4

    public static func address(source: UInt32, target: UInt32) -> UInt32 {
        ((source & 0x0F) << 6) | ((target & 0x0F) << 10)
    }

    /// Maps an RPC channel ID to its HDLC address.
    public static func addressForChannel(_ channel: UInt32) -> UInt32? {
        switch channel {
        case 18: return address(source: maestroA, target: peerCase)
        case 19: return address(source: maestroA, target: leftBtCore)
        case 21: return address(source: maestroA, target: rightBtCore)
        case 23: return address(source: maestroB, target: peerCase)
        case 24: return address(source: maestroB, target: leftBtCore)
        case 26: return address(source: maestroB, target: rightBtCore)
        default: return nil
        }
    }

    /// The candidate channels to probe during channel resolution.
    public static let candidates: [UInt32] = [18, 19, 21, 23, 24, 26]
}
