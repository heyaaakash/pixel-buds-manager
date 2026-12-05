import Foundation
import Combine
import IOBluetooth

@MainActor
public final class PixelBudsManager: ObservableObject {
    public static let shared = PixelBudsManager()

    @Published private(set) var deviceName = "Google Pixel Buds"
    @Published private(set) var isConnected = false
    @Published private(set) var isConnecting = false
    @Published private(set) var connectionStatusText = "Disconnected"

    @Published private(set) var battery = BatteryTelemetry()
    @Published private(set) var caseBatteryLastSeen: Date?
    @Published private(set) var caseBatteryIsLastSeen = false
    @Published private(set) var placement: PlacementTelemetry?
    @Published private(set) var firmwareVersions = FirmwareVersions()
    @Published private(set) var serialNumbers = DeviceSerialNumbers()

    @Published private(set) var ancMode: AncState?
    @Published private(set) var soundSettings: [AllegroSettingId: Bool] = [:]
    @Published private(set) var settingError: String?
    @Published private(set) var isSavingSetting = false
    @Published private(set) var savedEqualizer: EqBands?
    @Published var eqBands = EqBands.balanced

    @Published var showBatteryInMenuBar = UserDefaults.standard.object(forKey: "showBatteryInMenuBar") as? Bool ?? true {
        didSet { UserDefaults.standard.set(showBatteryInMenuBar, forKey: "showBatteryInMenuBar") }
    }
    @Published var activityLogs: [String] = []

    private let client = MaestroClient()
    private var caseBatteryDeviceAddress: String?
    private var connectionTimer: Timer?
    private var connectionObserver: BluetoothConnectionObserver?
    private var manuallyDisconnectedDevice: IOBluetoothDevice?
    private var lastAutomaticAttempt: (device: IOBluetoothDevice, time: TimeInterval)?

    var selectedEqPreset: EqPreset {
        EqPreset.allCases.first { $0 != .custom && $0.bands == eqBands } ?? .custom
    }

    public init() {
        client.onLog = { [weak self] in self?.addLog($0) }
        client.onStateChange = { [weak self] in self?.updateConnection($0) }
        client.onBatteryUpdate = { [weak self] update in
            guard let self else { return }
            if let caseBattery = update.caseBattery,
               let address = self.client.connectedDevice?.addressString {
                self.caseBatteryDeviceAddress = address
                self.caseBatteryLastSeen = Date()
                self.caseBatteryIsLastSeen = false
                self.battery.caseBattery = caseBattery
            }
            self.battery = BatteryTelemetry(
                caseBattery: self.battery.caseBattery,
                leftBudBattery: update.leftBudBattery ?? self.battery.leftBudBattery,
                rightBudBattery: update.rightBudBattery ?? self.battery.rightBudBattery
            )
        }
        client.onPlacementUpdate = { [weak self] in self?.placement = $0 }
        client.onSettingChange = { [weak self] id, value in self?.receiveSetting(id, value) }
    }

    func startAutomaticConnection() {
        guard connectionTimer == nil else { return }
        let observer = BluetoothConnectionObserver { [weak self] device in
            self?.deviceDidConnect(device)
        }
        observer.start()
        connectionObserver = observer

        let timer = Timer(timeInterval: 2, repeats: true) { [weak self] _ in
            Task { @MainActor [weak self] in self?.connectToActiveBuds() }
        }
        RunLoop.main.add(timer, forMode: .common)
        connectionTimer = timer
        connectToActiveBuds()
    }

    func stopAutomaticConnection() {
        connectionTimer?.invalidate()
        connectionTimer = nil
        connectionObserver?.stop()
        connectionObserver = nil
        client.disconnect()
    }

    private func deviceDidConnect(_ device: IOBluetoothDevice) {
        guard connectionTimer != nil, device.isConnected(),
              MaestroClient.isPixelBuds(device), !isConnected, !isConnecting else { return }

        // A new Bluetooth connection starts a new automatic session, including
        // after the user disconnected the previous session in the app.
        manuallyDisconnectedDevice = nil
        lastAutomaticAttempt = (device, ProcessInfo.processInfo.systemUptime)
        connect(to: device)
    }

    private func connectToActiveBuds() {
        guard !isConnected, !isConnecting else { return }
        if manuallyDisconnectedDevice?.isConnected() == false { manuallyDisconnectedDevice = nil }
        guard let device = MaestroClient.findPairedBuds(connectedOnly: true),
              device != manuallyDisconnectedDevice else { return }

        let now = ProcessInfo.processInfo.systemUptime
        if let lastAutomaticAttempt, lastAutomaticAttempt.device == device,
           now - lastAutomaticAttempt.time < 4 { return }

        lastAutomaticAttempt = (device, now)
        connect(to: device)
    }

    func connect() {
        manuallyDisconnectedDevice = nil
        connect(to: nil)
    }

    private func connect(to device: IOBluetoothDevice?) {
        guard !isConnected, !isConnecting else { return }
        client.connect(to: device) { [weak self] result in
            if case .failure(let error) = result { self?.addLog(error.localizedDescription) }
        }
    }

    func disconnect() {
        manuallyDisconnectedDevice = client.connectedDevice
        client.disconnect()
    }

    private func updateConnection(_ state: MaestroClient.ConnectionState) {
        switch state {
        case .disconnected:
            clearDevice()
            connectionStatusText = "Disconnected"
        case .connecting:
            isConnecting = true
            connectionStatusText = "Connecting…"
        case .handshaking:
            connectionStatusText = "Connecting to Maestro…"
        case .connected:
            if client.connectedDevice?.addressString != caseBatteryDeviceAddress {
                battery.caseBattery = nil
                caseBatteryLastSeen = nil
                caseBatteryIsLastSeen = false
                caseBatteryDeviceAddress = nil
            }
            deviceName = client.connectedDevice?.name ?? "Google Pixel Buds"
            isConnected = true
            isConnecting = false
            connectionStatusText = "Connected"
            readDevice()
        case .failed(let reason):
            clearDevice()
            connectionStatusText = reason
        }
    }

    private func clearDevice() {
        deviceName = "Google Pixel Buds"
        isConnected = false
        isConnecting = false
        let lastCaseBattery = battery.caseBattery
        battery = BatteryTelemetry(caseBattery: lastCaseBattery)
        caseBatteryIsLastSeen = lastCaseBattery != nil
        placement = nil
        firmwareVersions = FirmwareVersions()
        serialNumbers = DeviceSerialNumbers()
        ancMode = nil
        soundSettings = [:]
        savedEqualizer = nil
        eqBands = .balanced
        isSavingSetting = false
        settingError = nil
    }

    private func readDevice() {
        let settings: [AllegroSettingId] = [
            .currentAncrState, .speechDetection, .ohdEnable, .volumeEqEnable, .multipointEnable, .currentUserEq
        ]
        for id in settings {
            client.readSetting(id) { [weak self] result in
                if case .success(let value) = result { self?.receiveSetting(id, value) }
            }
        }
        client.getSoftwareInfo { [weak self] result in
            if case .success(let value) = result { self?.firmwareVersions = value }
        }
        client.getHardwareInfo { [weak self] result in
            if case .success(let value) = result { self?.serialNumbers = value }
        }
    }

    private func receiveSetting(_ id: AllegroSettingId, _ value: ProtoValue) {
        switch id {
        case .currentAncrState:
            ancMode = value.asInt32.flatMap(AncState.init(rawValue:))
        case .currentUserEq:
            guard let bytes = value.asBytes else { return }
            let bands = EqBands.decode(bytes)
            if savedEqualizer == nil || eqBands == savedEqualizer { eqBands = bands }
            savedEqualizer = bands
        case .speechDetection, .ohdEnable, .volumeEqEnable, .multipointEnable:
            soundSettings[id] = value.asBool
        default:
            break
        }
    }

    func setAnc(_ mode: AncState) {
        guard isConnected, !isSavingSetting, ancMode != nil, ancMode != mode else { return }
        beginSettingWrite()
        client.setAncState(mode) { [weak self] result in
            guard let self, self.finishSettingWrite(result) else { return }
            self.ancMode = mode
        }
    }

    func toggle(_ id: AllegroSettingId) {
        guard isConnected, !isSavingSetting, let current = soundSettings[id] else { return }
        beginSettingWrite()
        client.writeBoolSetting(id, value: !current) { [weak self] result in
            guard let self, self.finishSettingWrite(result) else { return }
            self.soundSettings[id] = !current
        }
    }

    func saveEqualizer() {
        guard isConnected, !isSavingSetting, let savedEqualizer, savedEqualizer != eqBands else { return }
        let bands = eqBands
        beginSettingWrite()
        client.writeEqualizer(bands: bands) { [weak self] result in
            guard let self, self.finishSettingWrite(result) else { return }
            self.savedEqualizer = bands
        }
    }

    private func beginSettingWrite() {
        settingError = nil
        isSavingSetting = true
    }

    private func finishSettingWrite(_ result: Result<Void, Error>) -> Bool {
        isSavingSetting = false
        if case .failure(let error) = result {
            settingError = "Couldn’t save the setting. \(error.localizedDescription)"
            addLog(error.localizedDescription)
            return false
        }
        return true
    }

    private func addLog(_ message: String) {
        let time = Date.now.formatted(date: .omitted, time: .standard)
        activityLogs.append("[\(time)] \(message)")
        if activityLogs.count > 50 { activityLogs.removeFirst() }
    }
}

public enum EqPreset: String, CaseIterable, Identifiable, Sendable {
    case balanced = "Balanced"
    case bassBoost = "Bass Boost"
    case heavyBass = "Heavy Bass"
    case vocalBoost = "Vocal Boost"
    case clarity = "Clarity"
    case custom = "Custom"

    public var id: String { rawValue }

    public var bands: EqBands {
        switch self {
        case .balanced: return .balanced
        case .bassBoost: return .bassBoost
        case .heavyBass: return .heavyBass
        case .vocalBoost: return .vocalBoost
        case .clarity: return .clarity
        case .custom: return .balanced
        }
    }
}

/// Receives macOS Bluetooth connection notifications for the active app session.
@MainActor
private final class BluetoothConnectionObserver: NSObject {
    private var notification: IOBluetoothUserNotification?
    private let onConnect: (IOBluetoothDevice) -> Void

    init(onConnect: @escaping (IOBluetoothDevice) -> Void) {
        self.onConnect = onConnect
    }

    func start() {
        notification = IOBluetoothDevice.register(
            forConnectNotifications: self,
            selector: #selector(deviceConnected(_:device:))
        )
    }

    func stop() {
        notification?.unregister()
        notification = nil
    }

    @objc private func deviceConnected(_ notification: IOBluetoothUserNotification, device: IOBluetoothDevice) {
        onConnect(device)
    }
}
