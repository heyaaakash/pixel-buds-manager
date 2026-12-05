import Foundation

/// Built-in verification test suite for CRC32, HDLC, Protobuf, and Pigweed RPC.
public enum ProtocolTests {
    public static func runAll() -> Bool {
        print("Running Pixel Buds Protocol Test Suite...")
        var passed = 0
        var total = 0

        func verify(_ name: String, block: () throws -> Void) {
            total += 1
            do {
                try block()
                print("  [PASS] \(name)")
                passed += 1
            } catch {
                print("  [FAIL] \(name): \(error)")
            }
        }

        verify("CRC32 IEEE 802.3 Checksum") {
            assert(CRC32.compute([UInt8]()) == 0x0000_0000, "Empty buffer CRC must be 0")
            let sample: [UInt8] = [0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39] // "123456789"
            assert(CRC32.compute(sample) == 0xCBF4_3926, "CRC-32 vector mismatch")
        }

        verify("HDLC Varint Encode/Decode") {
            let enc0 = HDLCVarint.encode(0x00)
            assert(enc0 == [0x01] && HDLCVarint.decode(enc0)?.value == 0x00, "Varint 0x00 failed")

            let enc1 = HDLCVarint.encode(0x01)
            assert(enc1 == [0x03] && HDLCVarint.decode(enc1)?.value == 0x01, "Varint 0x01 failed")

            let enc7F = HDLCVarint.encode(0x7F)
            assert(enc7F == [0xFF] && HDLCVarint.decode(enc7F)?.value == 0x7F, "Varint 0x7F failed")

            let enc80 = HDLCVarint.encode(0x80)
            assert(enc80 == [0x00, 0x03] && HDLCVarint.decode(enc80)?.value == 0x80, "Varint 0x80 failed")

            let encMulti = HDLCVarint.encode(0x010203)
            assert(encMulti == [0x06, 0x08, 0x09] && HDLCVarint.decode(encMulti)?.value == 0x010203, "Multi-byte varint failed")
        }

        verify("HDLC Framing and Escaping Round-trip") {
            let frame = HDLCFrame(address: 0x010203, control: 0x03, data: [0x05, 0x06, 0x07, 0x7D, 0x7E, 0x7F, 0xFF])
            let encoded = HDLC.encode(frame)

            assert(encoded.first == HDLC.flag, "Missing start flag")
            assert(encoded.last == HDLC.flag, "Missing end flag")

            var decoder = HDLCDecoder()
            let decoded = decoder.push(encoded)
            assert(decoded.count == 1, "Expected exactly 1 frame")
            assert(decoded[0].address == frame.address, "Address mismatch")
            assert(decoded[0].control == frame.control, "Control mismatch")
            assert(decoded[0].data == frame.data, "Payload mismatch")
        }

        verify("HDLC Streaming Chunk Deframing") {
            let frame1 = HDLCFrame(address: 19, control: 0x03, data: [1, 2, 3])
            let frame2 = HDLCFrame(address: 21, control: 0x03, data: [4, 5, 6, 7])

            var combined = HDLC.encode(frame1)
            combined.append(contentsOf: HDLC.encode(frame2))

            var decoder = HDLCDecoder()
            var results: [HDLCFrame] = []
            for i in stride(from: 0, to: combined.count, by: 3) {
                let end = min(i + 3, combined.count)
                results.append(contentsOf: decoder.push(Array(combined[i..<end])))
            }

            assert(results.count == 2, "Expected 2 deframed packets from streaming chunks")
            assert(results[0].data == frame1.data, "Frame 1 data mismatch")
            assert(results[1].data == frame2.data, "Frame 2 data mismatch")
        }

        verify("Pigweed 65599 String Hashing") {
            assert(PwHash.hash65599("maestro_pw.Maestro") == 0x7EDE_71EA, "Maestro service hash mismatch")
            assert(PwHash.hash65599("GetSoftwareInfo") == 0x7199_FA44, "GetSoftwareInfo hash mismatch")
            assert(PwHash.hash65599("SubscribeToSettingsChanges") == 0x2821_ADF5, "SubscribeToSettingsChanges hash mismatch")
        }

        verify("Protobuf Serialization/Deserialization") {
            var writer = ProtoWriter()
            writer.field(1, varint: 42)
            writer.field(2, bool: true)
            writer.field(3, float: 3.14)
            writer.field(4, string: "PixelBudsPro2")

            let fields = ProtoReader.fields(writer.bytes)
            assert(fields[1]?.asUInt64 == 42, "Field 1 varint mismatch")
            assert(fields[2]?.asBool == true, "Field 2 bool mismatch")
            assert(abs((fields[3]?.asFloat ?? 0) - 3.14) < 0.001, "Field 3 float mismatch")
            assert(fields[4]?.asString == "PixelBudsPro2", "Field 4 string mismatch")
        }

        verify("RpcPacket Pigweed Wire Protocol") {
            let original = RpcPacket(
                type: PacketType.request.rawValue,
                channelId: 21,
                serviceId: MaestroConstants.serviceId,
                methodId: MaestroConstants.mGetSoftwareInfo,
                payload: [0x10, 0x20],
                status: 0,
                callId: 0x1234
            )

            let encoded = original.encoded()
            let decoded = RpcPacket.decode(encoded)

            assert(decoded.type == original.type, "Type mismatch")
            assert(decoded.channelId == original.channelId, "ChannelId mismatch")
            assert(decoded.serviceId == original.serviceId, "ServiceId mismatch")
            assert(decoded.methodId == original.methodId, "MethodId mismatch")
            assert(decoded.payload == original.payload, "Payload mismatch")
            assert(decoded.status == original.status, "Status mismatch")
            assert(decoded.callId == original.callId, "CallId mismatch")
        }

        verify("5-Band Equalizer Codec") {
            let original = EqBands(lowBass: 3.0, bass: 1.5, mid: -0.5, treble: 2.0, upperTreble: 4.5)
            let encoded = original.encoded()
            let decoded = EqBands.decode(encoded)

            assert(abs(decoded.lowBass - 3.0) < 0.001, "Low bass mismatch")
            assert(abs(decoded.bass - 1.5) < 0.001, "Bass mismatch")
            assert(abs(decoded.mid - (-0.5)) < 0.001, "Mid mismatch")
            assert(abs(decoded.treble - 2.0) < 0.001, "Treble mismatch")
            assert(abs(decoded.upperTreble - 4.5) < 0.001, "Upper treble mismatch")
        }

        print("\nTest Summary: \(passed)/\(total) tests passed successfully.")
        return passed == total
    }
}
