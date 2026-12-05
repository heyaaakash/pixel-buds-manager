import Foundation
import IOBluetooth

/// Client for communicating with Google Pixel Buds over Bluetooth Classic RFCOMM using the Maestro protocol.
@MainActor
public final class MaestroClient: NSObject, @preconcurrency IOBluetoothRFCOMMChannelDelegate {

    public enum ConnectionState: Equatable, Sendable {
        case disconnected
        case connecting
        case handshaking
        case connected(channelId: UInt32)
        case failed(String)
    }

    public typealias StateChangeHandler = (ConnectionState) -> Void
    public typealias BatteryUpdateHandler = (BatteryTelemetry) -> Void
    public typealias PlacementUpdateHandler = (PlacementTelemetry) -> Void
    public typealias SettingChangeHandler = (AllegroSettingId, ProtoValue) -> Void

    public var onStateChange: StateChangeHandler?
    public var onBatteryUpdate: BatteryUpdateHandler?
    public var onPlacementUpdate: PlacementUpdateHandler?
    public var onSettingChange: SettingChangeHandler?
    public var onLog: ((String) -> Void)?

    public private(set) var state: ConnectionState = .disconnected {
        didSet {
            onStateChange?(state)
        }
    }

    public private(set) var connectedDevice: IOBluetoothDevice?
    private var channel: IOBluetoothRFCOMMChannel?
    private var decoder = HDLCDecoder()
    public private(set) var rpcChannelId: UInt32?

    private var pendingUnary: [RpcKey: (Result<RpcPacket, Error>) -> Void] = [:]
    private var nextCallID: UInt32 = 0x2000
    private var connectionID = UUID()
    private var discoveryCompletion: ((IOReturn) -> Void)?
    private var openCompletion: ((Result<Void, Error>) -> Void)?

    private struct RpcKey: Hashable {
        let channel: UInt32
        let service: UInt32
        let method: UInt32
        let call: UInt32

        init(_ packet: RpcPacket) {
            channel = packet.channelId
            service = packet.serviceId
            method = packet.methodId
            call = packet.callId
        }
    }

    public override init() {
        super.init()
    }

    private func log(_ msg: String) {
        onLog?("[Maestro] \(msg)")
    }

    // MARK: - Device Discovery

    /// Scans macOS paired Bluetooth devices for any Google Pixel Buds advertising the Maestro service.
    public static func findPairedBuds(connectedOnly: Bool = false) -> IOBluetoothDevice? {
        guard let devices = IOBluetoothDevice.pairedDevices() as? [IOBluetoothDevice] else {
            return nil
        }

        let matching = devices.filter { device in
            (!connectedOnly || device.isConnected()) && isPixelBuds(device)
        }

        // Prefer currently connected device, otherwise first matching paired device
        return matching.first(where: { $0.isConnected() }) ?? matching.first
    }

    public static func isPixelBuds(_ device: IOBluetoothDevice) -> Bool {
        if device.name?.localizedCaseInsensitiveContains("pixel buds") == true { return true }
        let proUUID = IOBluetoothSDPUUID(bytes: MaestroConstants.proServiceUUIDBytes, length: 16)
        let aSeriesUUID = IOBluetoothSDPUUID(bytes: MaestroConstants.aSeriesServiceUUIDBytes, length: 16)
        return device.getServiceRecord(for: proUUID) != nil || device.getServiceRecord(for: aSeriesUUID) != nil
    }

    // MARK: - Connection Lifecycle

    /// Connects to the given or first discovered paired Pixel Buds device.
    public func connect(to targetDevice: IOBluetoothDevice? = nil, completion: @escaping (Result<Void, Error>) -> Void) {
        switch state {
        case .connected:
            completion(.success(()))
            return
        case .connecting, .handshaking:
            completion(.failure(connectionError(14, "A connection is already in progress.")))
            return
        case .disconnected, .failed:
            break
        }

        let dev: IOBluetoothDevice
        if let target = targetDevice {
            dev = target
        } else if let found = MaestroClient.findPairedBuds() {
            dev = found
        } else {
            let err = NSError(domain: "PixelBuds", code: 1, userInfo: [NSLocalizedDescriptionKey: "No paired Google Pixel Buds found."])
            state = .failed("No paired Pixel Buds found")
            completion(.failure(err))
            return
        }

        connectedDevice = dev
        connectionID = UUID()
        let attempt = connectionID
        state = .connecting
        log("Found device: \(dev.name ?? "Pixel Buds")")

        let uuids = [
            IOBluetoothSDPUUID(bytes: MaestroConstants.proServiceUUIDBytes, length: 16),
            IOBluetoothSDPUUID(bytes: MaestroConstants.aSeriesServiceUUIDBytes, length: 16)
        ].compactMap { $0 }

        if let record = uuids.lazy.compactMap({ dev.getServiceRecord(for: $0) }).first {
            openChannel(record, on: dev, attempt: attempt, completion: completion)
            return
        }

        log("Querying Bluetooth services…")
        discoveryCompletion = { [weak self, weak dev] status in
            guard let self, let dev, self.connectionID == attempt else { return }
            guard status == kIOReturnSuccess,
                  let record = uuids.lazy.compactMap({ dev.getServiceRecord(for: $0) }).first else {
                let error = self.connectionError(2, "Maestro service unavailable. Connect your earbuds in Bluetooth settings and try again.")
                self.state = .failed(error.localizedDescription)
                completion(.failure(error))
                return
            }
            self.openChannel(record, on: dev, attempt: attempt, completion: completion)
        }
        let queryResult = dev.performSDPQuery(self, uuids: uuids)
        if queryResult != kIOReturnSuccess {
            sdpQueryComplete(dev, status: queryResult)
        } else {
            DispatchQueue.main.asyncAfter(deadline: .now() + 8) { [weak self, weak dev] in
                guard let self, let dev, self.connectionID == attempt else { return }
                self.sdpQueryComplete(dev, status: kIOReturnTimeout)
            }
        }
    }

    @objc private func sdpQueryComplete(_ device: IOBluetoothDevice, status: IOReturn) {
        guard device == connectedDevice, let completed = discoveryCompletion else { return }
        discoveryCompletion = nil
        completed(status)
    }

    private func connectionError(_ code: Int, _ message: String) -> NSError {
        NSError(domain: "PixelBuds", code: code, userInfo: [NSLocalizedDescriptionKey: message])
    }

    private func openChannel(
        _ serviceRecord: IOBluetoothSDPServiceRecord,
        on dev: IOBluetoothDevice,
        attempt: UUID,
        completion: @escaping (Result<Void, Error>) -> Void
    ) {
        var rfcommChannelID: BluetoothRFCOMMChannelID = 0
        guard serviceRecord.getRFCOMMChannelID(&rfcommChannelID) == kIOReturnSuccess else {
            let err = NSError(domain: "PixelBuds", code: 3, userInfo: [NSLocalizedDescriptionKey: "Failed to read RFCOMM channel ID from device service record."])
            state = .failed("Cannot get RFCOMM channel")
            completion(.failure(err))
            return
        }

        log("Opening RFCOMM Channel \(rfcommChannelID)...")
        decoder.reset()
        rpcChannelId = nil

        openCompletion = { [weak self] res in
            guard let self = self else { return }
            switch res {
            case .failure(let err):
                self.state = .failed(err.localizedDescription)
                completion(.failure(err))
            case .success:
                self.state = .handshaking
                self.resolveActiveRpcChannel { resolveRes in
                    guard self.connectionID == attempt else {
                        completion(.failure(self.connectionError(6, "Disconnected from Pixel Buds.")))
                        return
                    }
                    switch resolveRes {
                    case .success(let chId):
                        self.rpcChannelId = chId
                        self.state = .connected(channelId: chId)
                        self.log("Successfully connected! Active RPC channel: \(chId)")
                        self.startTelemetrySubscriptions()
                        completion(.success(()))
                    case .failure(let err):
                        self.disconnect()
                        self.state = .failed(err.localizedDescription)
                        completion(.failure(err))
                    }
                }
            }
        }

        var ch: IOBluetoothRFCOMMChannel?
        let openResult = dev.openRFCOMMChannelAsync(&ch, withChannelID: rfcommChannelID, delegate: self)
        guard openResult == kIOReturnSuccess, let validChannel = ch else {
            openCompletion = nil
            let err = NSError(domain: "PixelBuds", code: 4, userInfo: [NSLocalizedDescriptionKey: "Failed to open RFCOMM channel (error code: \(openResult))."])
            state = .failed("Failed to open channel")
            completion(.failure(err))
            return
        }
        self.channel = validChannel
        if validChannel.isOpen() {
            finishOpeningChannel(objectID: validChannel.getObjectID(), status: kIOReturnSuccess)
        }

        // Guard against hanging open requests
        DispatchQueue.main.asyncAfter(deadline: .now() + 8.0) { [weak self] in
            guard let self, self.connectionID == attempt, let cb = self.openCompletion else { return }
            self.openCompletion = nil
            self.disconnect()
            let err = NSError(domain: "PixelBuds", code: 5, userInfo: [NSLocalizedDescriptionKey: "Connection timed out. Earbuds may be in standby or another app holds the connection."])
            self.state = .failed("Connection timed out")
            cb(.failure(err))
        }
    }

    public func disconnect() {
        connectionID = UUID()
        discoveryCompletion = nil
        let opening = openCompletion
        openCompletion = nil

        let activeChannel = channel
        channel = nil
        rpcChannelId = nil
        connectedDevice = nil
        decoder.reset()
        activeChannel?.setDelegate(nil)
        activeChannel?.close()

        let callbacks = pendingUnary.values
        pendingUnary.removeAll()
        let error = connectionError(6, "Disconnected from Pixel Buds.")
        opening?(.failure(error))
        for callback in callbacks { callback(.failure(error)) }
        state = .disconnected
        log("Disconnected.")
    }

    // MARK: - Channel Handshake

    private func resolveActiveRpcChannel(completion: @escaping (Result<UInt32, Error>) -> Void) {
        log("Resolving active Maestro RPC channel...")
        var completed = false
        var remaining = MaestroAddr.candidates.count

        for chId in MaestroAddr.candidates {
            sendRpc(
                channelId: chId,
                serviceId: MaestroConstants.serviceId,
                methodId: MaestroConstants.mGetSoftwareInfo,
                payload: [],
                callId: 0xFFFF_FFFF,
                timeout: 5.0
            ) { result in
                remaining -= 1
                guard !completed else { return }

                if case .success(let pkt) = result, pkt.status == 0 {
                    completed = true
                    completion(.success(chId))
                } else if remaining == 0 {
                    completed = true
                    let err = NSError(domain: "PixelBuds", code: 7, userInfo: [NSLocalizedDescriptionKey: "No candidate RPC channel replied."])
                    completion(.failure(err))
                }
            }
        }
    }

    // MARK: - Streaming Subscriptions

    private func startTelemetrySubscriptions() {
        guard let chId = rpcChannelId else { return }

        // Subscribe to Runtime Info (Battery percentage, charging state, placement)
        log("Subscribing to Runtime Telemetry...")
        sendRpc(
            channelId: chId,
            serviceId: MaestroConstants.serviceId,
            methodId: MaestroConstants.mSubscribeRuntimeInfo,
            payload: [],
            callId: 0x1001,
            timeout: 60.0
        ) { _ in
            // Server stream stays alive
        }

        // Subscribe to Settings Changes (toggling ANC on buds, etc.)
        log("Subscribing to Settings Changes...")
        sendRpc(
            channelId: chId,
            serviceId: MaestroConstants.serviceId,
            methodId: MaestroConstants.mSubscribeToSettingsChanges,
            payload: [],
            callId: 0x1002,
            timeout: 60.0
        ) { _ in
            // Server stream stays alive
        }
    }

    // MARK: - Unary RPC Operations

    public func sendRpc(
        channelId chId: UInt32,
        serviceId: UInt32,
        methodId: UInt32,
        payload: [UInt8],
        callId: UInt32? = nil,
        timeout: TimeInterval = 4.0,
        completion: @escaping (Result<RpcPacket, Error>) -> Void
    ) {
        guard let ch = channel, let address = MaestroAddr.addressForChannel(chId) else {
            completion(.failure(NSError(domain: "PixelBuds", code: 8, userInfo: [NSLocalizedDescriptionKey: "Not connected"])))
            return
        }

        nextCallID &+= 1
        let attempt = connectionID
        let packet = RpcPacket(
            type: PacketType.request.rawValue,
            channelId: chId,
            serviceId: serviceId,
            methodId: methodId,
            payload: payload,
            status: 0,
            callId: callId ?? nextCallID
        )

        let frame = HDLCFrame(address: address, control: 0x03, data: packet.encoded())
        var wireBytes = HDLC.encode(frame)

        let key = RpcKey(packet)
        pendingUnary[key] = completion

        let writeResult: IOReturn = wireBytes.withUnsafeMutableBytes { buf in
            guard let ptr = buf.baseAddress else { return kIOReturnBadArgument }
            return ch.writeAsync(ptr, length: UInt16(buf.count), refcon: nil)
        }

        guard writeResult == kIOReturnSuccess else {
            pendingUnary[key] = nil
            completion(.failure(NSError(domain: "PixelBuds", code: 9, userInfo: [NSLocalizedDescriptionKey: "Failed to write data to RFCOMM channel (code: \(writeResult))."])))
            return
        }

        if timeout > 0 {
            DispatchQueue.main.asyncAfter(deadline: .now() + timeout) { [weak self] in
                guard let self, self.connectionID == attempt,
                      let cb = self.pendingUnary.removeValue(forKey: key) else { return }
                cb(.failure(NSError(domain: "PixelBuds", code: 10, userInfo: [NSLocalizedDescriptionKey: "RPC call timed out."])))
            }
        }
    }

    private func callMaestro(
        methodId: UInt32,
        payload: [UInt8],
        timeout: TimeInterval = 4.0,
        completion: @escaping (Result<RpcPacket, Error>) -> Void
    ) {
        guard let chId = rpcChannelId else {
            completion(.failure(NSError(domain: "PixelBuds", code: 11, userInfo: [NSLocalizedDescriptionKey: "No active RPC channel"])))
            return
        }
        sendRpc(channelId: chId, serviceId: MaestroConstants.serviceId, methodId: methodId, payload: payload, timeout: timeout, completion: completion)
    }

    // MARK: - High-Level Controls (ANC, Equalizer, Smart Features)

    /// Sets the Active Noise Cancellation state.
    public func setAncState(_ ancState: AncState, completion: @escaping (Result<Void, Error>) -> Void) {
        log("Setting ANC Mode: \(ancState.title)...")
        var inner = ProtoWriter()
        inner.field(Int(AllegroSettingId.currentAncrState.rawValue), int32: ancState.rawValue)

        var outer = ProtoWriter()
        outer.field(4, bytes: inner.bytes)

        callMaestro(methodId: MaestroConstants.mWriteSetting, payload: outer.bytes) { result in
            switch result {
            case .failure(let err): completion(.failure(err))
            case .success(let pkt):
                if pkt.status == 0 {
                    completion(.success(()))
                } else {
                    completion(.failure(NSError(domain: "PixelBuds", code: Int(pkt.status), userInfo: [NSLocalizedDescriptionKey: "Earbuds returned error status \(pkt.status)"])))
                }
            }
        }
    }

    public func readSetting(_ settingId: AllegroSettingId, completion: @escaping (Result<ProtoValue, Error>) -> Void) {
        var request = ProtoWriter()
        request.field(4, int32: settingId.rawValue)

        callMaestro(methodId: MaestroConstants.mReadSetting, payload: request.bytes) { [weak self] result in
            guard let self else { return }
            switch result {
            case .failure(let error):
                completion(.failure(error))
            case .success(let packet):
                guard packet.status == 0 else {
                    completion(.failure(self.connectionError(Int(packet.status), "Read setting failed (status \(packet.status)).")))
                    return
                }
                let outer = ProtoReader.fields(packet.payload)
                guard let inner = outer[4]?.asBytes,
                      let value = ProtoReader.fields(inner)[Int(settingId.rawValue)] else {
                    completion(.failure(self.connectionError(13, "The earbuds did not return this setting.")))
                    return
                }
                completion(.success(value))
            }
        }
    }

    /// Writes a boolean setting to the device (e.g. Conversation Detection, In-Ear Detection, Volume EQ, Multipoint).
    public func writeBoolSetting(_ settingId: AllegroSettingId, value: Bool, completion: @escaping (Result<Void, Error>) -> Void) {
        log("Writing setting \(settingId): \(value)...")
        var inner = ProtoWriter()
        inner.field(Int(settingId.rawValue), bool: value)

        var outer = ProtoWriter()
        outer.field(4, bytes: inner.bytes)

        callMaestro(methodId: MaestroConstants.mWriteSetting, payload: outer.bytes) { result in
            switch result {
            case .failure(let err): completion(.failure(err))
            case .success(let pkt):
                if pkt.status == 0 {
                    completion(.success(()))
                } else {
                    completion(.failure(NSError(domain: "PixelBuds", code: Int(pkt.status), userInfo: [NSLocalizedDescriptionKey: "Write setting failed (status \(pkt.status))"])))
                }
            }
        }
    }

    /// Writes 5-band user equalizer settings.
    public func writeEqualizer(bands: EqBands, completion: @escaping (Result<Void, Error>) -> Void) {
        log("Writing 5-band Equalizer settings...")
        var eqMsg = ProtoWriter()
        eqMsg.field(1, float: bands.lowBass)
        eqMsg.field(2, float: bands.bass)
        eqMsg.field(3, float: bands.mid)
        eqMsg.field(4, float: bands.treble)
        eqMsg.field(5, float: bands.upperTreble)

        var inner = ProtoWriter()
        inner.field(Int(AllegroSettingId.currentUserEq.rawValue), bytes: eqMsg.bytes)

        var outer = ProtoWriter()
        outer.field(4, bytes: inner.bytes)

        callMaestro(methodId: MaestroConstants.mWriteSetting, payload: outer.bytes) { result in
            switch result {
            case .failure(let err): completion(.failure(err))
            case .success(let pkt):
                if pkt.status == 0 {
                    completion(.success(()))
                } else {
                    completion(.failure(NSError(domain: "PixelBuds", code: Int(pkt.status), userInfo: [NSLocalizedDescriptionKey: "Write EQ failed (status \(pkt.status))"])))
                }
            }
        }
    }

    /// Queries device firmware versions.
    public func getSoftwareInfo(completion: @escaping (Result<FirmwareVersions, Error>) -> Void) {
        callMaestro(methodId: MaestroConstants.mGetSoftwareInfo, payload: []) { result in
            switch result {
            case .failure(let err): completion(.failure(err))
            case .success(let pkt):
                let fields = ProtoReader.fields(pkt.payload)
                guard let fwBytes = fields[4]?.asBytes else {
                    completion(.success(FirmwareVersions()))
                    return
                }
                let fwFields = ProtoReader.fields(fwBytes)

                func parseVersion(_ bytes: [UInt8]?) -> String {
                    guard let b = bytes else { return "Unknown" }
                    return ProtoReader.fields(b)[2]?.asString ?? "Unknown"
                }

                let caseVer = parseVersion(fwFields[1]?.asBytes)
                let rightVer = parseVersion(fwFields[2]?.asBytes)
                let leftVer = parseVersion(fwFields[3]?.asBytes)

                completion(.success(FirmwareVersions(caseVersion: caseVer, leftVersion: leftVer, rightVersion: rightVer)))
            }
        }
    }

    /// Queries device serial numbers.
    public func getHardwareInfo(completion: @escaping (Result<DeviceSerialNumbers, Error>) -> Void) {
        callMaestro(methodId: MaestroConstants.mGetHardwareInfo, payload: []) { result in
            switch result {
            case .failure(let err): completion(.failure(err))
            case .success(let pkt):
                let fields = ProtoReader.fields(pkt.payload)
                guard let snBytes = fields[7]?.asBytes else {
                    completion(.success(DeviceSerialNumbers()))
                    return
                }
                let snFields = ProtoReader.fields(snBytes)
                let caseSn = snFields[1]?.asString ?? "Unknown"
                let rightSn = snFields[2]?.asString ?? "Unknown"
                let leftSn = snFields[3]?.asString ?? "Unknown"
                completion(.success(DeviceSerialNumbers(caseSerial: caseSn, leftSerial: leftSn, rightSerial: rightSn)))
            }
        }
    }

    // MARK: - Incoming Telemetry Decoding

    private func handleServerStreamPacket(_ pkt: RpcPacket) {
        if pkt.methodId == MaestroConstants.mSubscribeRuntimeInfo {
            parseRuntimeInfo(pkt.payload)
        } else if pkt.methodId == MaestroConstants.mSubscribeToSettingsChanges {
            parseSettingsChange(pkt.payload)
        }
    }

    private func parseRuntimeInfo(_ payload: [UInt8]) {
        let root = ProtoReader.fields(payload)

        // Field 6: BatteryInfo
        if let batBytes = root[6]?.asBytes {
            let batFields = ProtoReader.fields(batBytes)

            func parseDeviceBattery(_ bytes: [UInt8]?) -> DeviceBattery? {
                guard let b = bytes else { return nil }
                let f = ProtoReader.fields(b)
                let level = Int(f[1]?.asInt32 ?? 0)
                let stateRaw = f[2]?.asInt32 ?? 0
                let state = BatteryState(rawValue: stateRaw) ?? .unknown
                return DeviceBattery(level: level, state: state)
            }

            let caseBat = parseDeviceBattery(batFields[1]?.asBytes)
            let leftBat = parseDeviceBattery(batFields[2]?.asBytes)
            let rightBat = parseDeviceBattery(batFields[3]?.asBytes)

            let telemetry = BatteryTelemetry(
                caseBattery: caseBat,
                leftBudBattery: leftBat,
                rightBudBattery: rightBat
            )
            onBatteryUpdate?(telemetry)
        }

        // Field 7: PlacementInfo
        if let placeBytes = root[7]?.asBytes {
            let placeFields = ProtoReader.fields(placeBytes)
            let rightInCase = placeFields[1]?.asBool ?? false
            let leftInCase = placeFields[2]?.asBool ?? false
            let placement = PlacementTelemetry(leftBudInCase: leftInCase, rightBudInCase: rightInCase)
            onPlacementUpdate?(placement)
        }
    }

    private func parseSettingsChange(_ payload: [UInt8]) {
        let outer = ProtoReader.fields(payload)
        guard let innerBytes = outer[4]?.asBytes else { return }
        let fields = ProtoReader.fields(innerBytes)

        for (fieldNumber, val) in fields {
            if let settingId = AllegroSettingId(rawValue: Int32(fieldNumber)) {
                onSettingChange?(settingId, val)
            }
        }
    }

    // MARK: - IOBluetoothRFCOMMChannelDelegate

    public func rfcommChannelOpenComplete(_ rfcommChannel: IOBluetoothRFCOMMChannel!, status error: IOReturn) {
        guard let objectID = rfcommChannel?.getObjectID() else { return }
        // IOBluetooth can call the delegate before openRFCOMMChannelAsync returns the channel.
        DispatchQueue.main.async { [weak self] in
            self?.finishOpeningChannel(objectID: objectID, status: error)
        }
    }

    private func finishOpeningChannel(objectID: IOBluetoothObjectID, status error: IOReturn) {
        guard channel?.getObjectID() == objectID, let cb = openCompletion else { return }
        openCompletion = nil

        if error == kIOReturnSuccess {
            log("RFCOMM channel open succeeded.")
            cb(.success(()))
        } else {
            log("RFCOMM channel open failed with error: \(error)")
            let err = NSError(domain: "PixelBuds", code: Int(error), userInfo: [NSLocalizedDescriptionKey: "Failed to open RFCOMM channel (code: \(error))."])
            cb(.failure(err))
        }
    }

    public func rfcommChannelData(
        _ rfcommChannel: IOBluetoothRFCOMMChannel!,
        data dataPointer: UnsafeMutableRawPointer!,
        length dataLength: Int
    ) {
        guard rfcommChannel == channel, dataLength > 0, let dataPointer else { return }
        let chunk = Array(UnsafeRawBufferPointer(start: dataPointer, count: dataLength))

        let completedFrames = decoder.push(chunk)
        for frame in completedFrames {
            guard frame.control == 0x03 else { continue }
            let pkt = RpcPacket.decode(frame.data)

            // Streaming server packet
            if pkt.type == PacketType.serverStream.rawValue {
                handleServerStreamPacket(pkt)
                continue
            }

            // Unary response
            guard pkt.type == PacketType.response.rawValue || pkt.type == PacketType.serverError.rawValue else { continue }
            pendingUnary.removeValue(forKey: RpcKey(pkt))?(.success(pkt))
        }
    }

    public func rfcommChannelClosed(_ rfcommChannel: IOBluetoothRFCOMMChannel!) {
        guard rfcommChannel == channel else { return }
        log("RFCOMM channel closed by remote.")
        disconnect()
    }
}
