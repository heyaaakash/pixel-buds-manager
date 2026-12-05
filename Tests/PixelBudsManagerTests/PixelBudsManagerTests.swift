import XCTest
@testable import PixelBudsManager

final class PixelBudsManagerTests: XCTestCase {

    func testAverageEarbudLevelUsesAvailableReadings() {
        let left = DeviceBattery(level: 81, state: .notCharging)
        let right = DeviceBattery(level: 60, state: .notCharging)
        let chargingCase = DeviceBattery(level: 12, state: .charging)

        XCTAssertNil(BatteryTelemetry(caseBattery: chargingCase).averageEarbudLevel(placement: nil))
        XCTAssertEqual(BatteryTelemetry(leftBudBattery: left).averageEarbudLevel(placement: nil), 81)
        XCTAssertEqual(BatteryTelemetry(rightBudBattery: right).averageEarbudLevel(placement: nil), 60)
        XCTAssertEqual(
            BatteryTelemetry(caseBattery: chargingCase, leftBudBattery: left, rightBudBattery: right).averageEarbudLevel(placement: nil),
            71
        )
        let both = BatteryTelemetry(leftBudBattery: left, rightBudBattery: right)
        XCTAssertEqual(both.averageEarbudLevel(placement: PlacementTelemetry(leftBudInCase: true)), 60)
        XCTAssertEqual(both.averageEarbudLevel(placement: PlacementTelemetry(rightBudInCase: true)), 81)
        XCTAssertNil(both.averageEarbudLevel(placement: PlacementTelemetry(leftBudInCase: true, rightBudInCase: true)))
    }

    // MARK: - CRC32 Tests

    func testCRC32KnownVectors() {
        let empty = [UInt8]()
        XCTAssertEqual(CRC32.compute(empty), 0x0000_0000)

        let testBytes: [UInt8] = [0x31, 0x32, 0x33, 0x34, 0x35, 0x36, 0x37, 0x38, 0x39] // "123456789"
        XCTAssertEqual(CRC32.compute(testBytes), 0xCBF4_3926)
    }

    // MARK: - HDLCVarint Tests

    func testHDLCVarintEncodingDecoding() {
        // Test 0x00
        let enc0 = HDLCVarint.encode(0x00)
        XCTAssertEqual(enc0, [0x01])
        XCTAssertEqual(HDLCVarint.decode(enc0)?.value, 0x00)

        // Test 0x01
        let enc1 = HDLCVarint.encode(0x01)
        XCTAssertEqual(enc1, [0x03])
        XCTAssertEqual(HDLCVarint.decode(enc1)?.value, 0x01)

        // Test 0x7F
        let enc7F = HDLCVarint.encode(0x7F)
        XCTAssertEqual(enc7F, [0xFF])
        XCTAssertEqual(HDLCVarint.decode(enc7F)?.value, 0x7F)

        // Test 0x80
        let enc80 = HDLCVarint.encode(0x80)
        XCTAssertEqual(enc80, [0x00, 0x03])
        XCTAssertEqual(HDLCVarint.decode(enc80)?.value, 0x80)

        // Test multi-byte 0x010203
        let encMulti = HDLCVarint.encode(0x010203)
        XCTAssertEqual(encMulti, [0x06, 0x08, 0x09])
        XCTAssertEqual(HDLCVarint.decode(encMulti)?.value, 0x010203)
    }

    // MARK: - HDLC Framing & Escaping Tests

    func testHDLCFramingRoundTrip() {
        let frame = HDLCFrame(address: 0x010203, control: 0x03, data: [0x05, 0x06, 0x07, 0x7D, 0x7E, 0x7F, 0xFF])
        let encoded = HDLC.encode(frame)

        // Should start and end with flag 0x7E
        XCTAssertEqual(encoded.first, HDLC.flag)
        XCTAssertEqual(encoded.last, HDLC.flag)

        var decoder = HDLCDecoder()
        let decodedFrames = decoder.push(encoded)
        XCTAssertEqual(decodedFrames.count, 1)
        XCTAssertEqual(decodedFrames.first?.address, frame.address)
        XCTAssertEqual(decodedFrames.first?.control, frame.control)
        XCTAssertEqual(decodedFrames.first?.data, frame.data)
    }

    func testHDLCChunkedStreaming() {
        let frame1 = HDLCFrame(address: 19, control: 0x03, data: [1, 2, 3])
        let frame2 = HDLCFrame(address: 21, control: 0x03, data: [4, 5, 6, 7])

        var combined = HDLC.encode(frame1)
        combined.append(contentsOf: HDLC.encode(frame2))

        var decoder = HDLCDecoder()
        // Split data into 3-byte chunks to simulate RFCOMM packet fragmentation
        var resultFrames: [HDLCFrame] = []
        for chunk in stride(from: 0, to: combined.count, by: 3) {
            let end = min(chunk + 3, combined.count)
            let sub = Array(combined[chunk..<end])
            resultFrames.append(contentsOf: decoder.push(sub))
        }

        XCTAssertEqual(resultFrames.count, 2)
        XCTAssertEqual(resultFrames[0].data, frame1.data)
        XCTAssertEqual(resultFrames[1].data, frame2.data)
    }

    // MARK: - Pigweed RPC Hashing Tests

    func testPigweed65599Hashes() {
        XCTAssertEqual(PwHash.hash65599("maestro_pw.Maestro"), 0x7EDE_71EA)
        XCTAssertEqual(PwHash.hash65599("GetSoftwareInfo"), 0x7199_FA44)
        XCTAssertEqual(PwHash.hash65599("SubscribeToSettingsChanges"), 0x2821_ADF5)
    }

    // MARK: - Protobuf Codec Tests

    func testProtoWriterReader() {
        var writer = ProtoWriter()
        writer.field(1, varint: 42)
        writer.field(2, bool: true)
        writer.field(3, float: 3.14)
        writer.field(4, string: "PixelBuds")

        let fields = ProtoReader.fields(writer.bytes)
        XCTAssertEqual(fields[1]?.asUInt64, 42)
        XCTAssertEqual(fields[2]?.asBool, true)
        if let f = fields[3]?.asFloat {
            XCTAssertEqual(f, 3.14, accuracy: 0.001)
        } else {
            XCTFail("Missing float field 3")
        }
        XCTAssertEqual(fields[4]?.asString, "PixelBuds")
    }

    // MARK: - RpcPacket Tests

    func testRpcPacketEncodeDecode() {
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

        XCTAssertEqual(decoded.type, original.type)
        XCTAssertEqual(decoded.channelId, original.channelId)
        XCTAssertEqual(decoded.serviceId, original.serviceId)
        XCTAssertEqual(decoded.methodId, original.methodId)
        XCTAssertEqual(decoded.payload, original.payload)
        XCTAssertEqual(decoded.status, original.status)
        XCTAssertEqual(decoded.callId, original.callId)
    }

    // MARK: - Equalizer Bands Tests

    func testEqBandsEncodingDecoding() {
        let original = EqBands(lowBass: 3.0, bass: 1.5, mid: -0.5, treble: 2.0, upperTreble: 4.5)
        let encoded = original.encoded()
        let decoded = EqBands.decode(encoded)

        XCTAssertEqual(decoded.lowBass, 3.0, accuracy: 0.001)
        XCTAssertEqual(decoded.bass, 1.5, accuracy: 0.001)
        XCTAssertEqual(decoded.mid, -0.5, accuracy: 0.001)
        XCTAssertEqual(decoded.treble, 2.0, accuracy: 0.001)
        XCTAssertEqual(decoded.upperTreble, 4.5, accuracy: 0.001)
    }
}
