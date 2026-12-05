import Foundation

/// Constants and data models for Google Pixel Buds Maestro protocol.
public enum MaestroConstants {
    /// Bluetooth Classic RFCOMM SDP Service Class UUID for Pixel Buds Pro and Pro 2.
    /// 25E97FF7-24CE-4C4C-8951-F764A708F7B5
    public static let proServiceUUIDBytes: [UInt8] = [
        0x25, 0xE9, 0x7F, 0xF7, 0x24, 0xCE, 0x4C, 0x4C,
        0x89, 0x51, 0xF7, 0x64, 0xA7, 0x08, 0xF7, 0xB5
    ]

    /// Bluetooth Classic RFCOMM SDP Service Class UUID for Pixel Buds A-Series.
    /// 3A046F6D-24D2-7655-6534-0D7ECB759709
    public static let aSeriesServiceUUIDBytes: [UInt8] = [
        0x3A, 0x04, 0x6F, 0x6D, 0x24, 0xD2, 0x76, 0x55,
        0x65, 0x34, 0x0D, 0x7E, 0xCB, 0x75, 0x97, 0x09
    ]

    // Precomputed Pigweed 65599 method hashes
    public static let serviceId = PwHash.hash65599("maestro_pw.Maestro")
    public static let mGetSoftwareInfo = PwHash.hash65599("GetSoftwareInfo")
    public static let mGetHardwareInfo = PwHash.hash65599("GetHardwareInfo")
    public static let mSubscribeRuntimeInfo = PwHash.hash65599("SubscribeRuntimeInfo")
    public static let mReadSetting = PwHash.hash65599("ReadSetting")
    public static let mWriteSetting = PwHash.hash65599("WriteSetting")
    public static let mSubscribeToSettingsChanges = PwHash.hash65599("SubscribeToSettingsChanges")
    public static let mSubscribeToOobeActions = PwHash.hash65599("SubscribeToOobeActions")
}

/// Active Noise Cancellation modes supported by Google Pixel Buds.
public enum AncState: Int32, CaseIterable, Identifiable, Sendable {
    case off = 1
    case active = 2     // Noise Cancellation
    case aware = 3      // Transparency / Ambient
    case adaptive = 4   // Adaptive Sound (Pro 2 / newer models)

    public var id: Int32 { rawValue }

    public var title: String {
        switch self {
        case .off: return "Off"
        case .active: return "Noise Cancellation"
        case .aware: return "Transparency"
        case .adaptive: return "Adaptive"
        }
    }

    public var shortTitle: String {
        switch self {
        case .off: return "Off"
        case .active: return "ANC"
        case .aware: return "Aware"
        case .adaptive: return "Adaptive"
        }
    }

    public var iconName: String {
        switch self {
        case .off: return "headphones"
        case .active: return "waveform.path.badge.minus"
        case .aware: return "ear"
        case .adaptive: return "sparkles"
        }
    }
}

/// Known settings IDs from AllegroSettingType.
public enum AllegroSettingId: Int32, Sendable {
    case autoOtaEnable = 1
    case ohdEnable = 2                     // In-ear / On-Head Detection
    case oobeIsFinished = 3
    case gestureEnable = 4
    case diagnosticsEnable = 5
    case oobeMode = 6
    case gestureControl = 7
    case multipointEnable = 11            // Multipoint audio
    case ancrGestureLoop = 12
    case currentAncrState = 13            // ANC state
    case ottsMode = 14
    case volumeEqEnable = 15              // Volume EQ
    case currentUserEq = 16               // 5-band equalizer
    case volumeAsymmetry = 17             // Left/Right audio balance
    case lastSavedUserEq = 18
    case sumToMono = 19                   // Mono audio
    case volumeExposureNotifications = 21
    case speechDetection = 22             // Conversation detection
}

/// Battery charging state.
public enum BatteryState: Int32, Sendable {
    case unknown = 0
    case notCharging = 1
    case charging = 2

    public var isCharging: Bool {
        self == .charging
    }
}

/// Battery info for an individual device (earbud or case).
public struct DeviceBattery: Equatable, Sendable {
    public var level: Int
    public var state: BatteryState

    public init(level: Int, state: BatteryState) {
        self.level = level
        self.state = state
    }
}

/// Combined telemetry received from SubscribeRuntimeInfo.
public struct BatteryTelemetry: Equatable, Sendable {
    public var caseBattery: DeviceBattery?
    public var leftBudBattery: DeviceBattery?
    public var rightBudBattery: DeviceBattery?

    /// Mean of reported earbuds outside the case, rounded to the nearest percent.
    public func averageEarbudLevel(placement: PlacementTelemetry?) -> Int? {
        let left = placement?.leftBudInCase == true ? nil : leftBudBattery?.level
        let right = placement?.rightBudInCase == true ? nil : rightBudBattery?.level
        let levels = [left, right].compactMap { $0 }
        guard !levels.isEmpty else { return nil }
        return Int((Double(levels.reduce(0, +)) / Double(levels.count)).rounded())
    }

    public init(
        caseBattery: DeviceBattery? = nil,
        leftBudBattery: DeviceBattery? = nil,
        rightBudBattery: DeviceBattery? = nil
    ) {
        self.caseBattery = caseBattery
        self.leftBudBattery = leftBudBattery
        self.rightBudBattery = rightBudBattery
    }
}

/// Earbud placement info (in-case vs in-ear).
public struct PlacementTelemetry: Equatable, Sendable {
    public var leftBudInCase: Bool
    public var rightBudInCase: Bool

    public init(leftBudInCase: Bool = false, rightBudInCase: Bool = false) {
        self.leftBudInCase = leftBudInCase
        self.rightBudInCase = rightBudInCase
    }
}

/// 5-band user equalizer settings (values from -6.0 dB to +6.0 dB).
public struct EqBands: Equatable, Sendable {
    public var lowBass: Float
    public var bass: Float
    public var mid: Float
    public var treble: Float
    public var upperTreble: Float

    public init(
        lowBass: Float = 0.0,
        bass: Float = 0.0,
        mid: Float = 0.0,
        treble: Float = 0.0,
        upperTreble: Float = 0.0
    ) {
        self.lowBass = lowBass
        self.bass = bass
        self.mid = mid
        self.treble = treble
        self.upperTreble = upperTreble
    }

    public static let balanced = EqBands(lowBass: 0, bass: 0, mid: 0, treble: 0, upperTreble: 0)
    public static let bassBoost = EqBands(lowBass: 4.5, bass: 3.0, mid: 0.0, treble: -1.0, upperTreble: -1.0)
    public static let heavyBass = EqBands(lowBass: 6.0, bass: 4.5, mid: -1.0, treble: -2.0, upperTreble: -2.0)
    public static let vocalBoost = EqBands(lowBass: -1.0, bass: -0.5, mid: 3.5, treble: 2.0, upperTreble: 1.0)
    public static let clarity = EqBands(lowBass: -1.5, bass: -0.5, mid: 1.0, treble: 4.0, upperTreble: 4.5)

    public func encoded() -> [UInt8] {
        var w = ProtoWriter()
        w.field(1, float: lowBass)
        w.field(2, float: bass)
        w.field(3, float: mid)
        w.field(4, float: treble)
        w.field(5, float: upperTreble)
        return w.bytes
    }

    public static func decode(_ bytes: [UInt8]) -> EqBands {
        let f = ProtoReader.fields(bytes)
        return EqBands(
            lowBass: f[1]?.asFloat ?? 0,
            bass: f[2]?.asFloat ?? 0,
            mid: f[3]?.asFloat ?? 0,
            treble: f[4]?.asFloat ?? 0,
            upperTreble: f[5]?.asFloat ?? 0
        )
    }
}

/// Firmware version info queried from GetSoftwareInfo.
public struct FirmwareVersions: Equatable, Sendable {
    public var caseVersion: String
    public var leftVersion: String
    public var rightVersion: String

    public init(caseVersion: String = "Unknown", leftVersion: String = "Unknown", rightVersion: String = "Unknown") {
        self.caseVersion = caseVersion
        self.leftVersion = leftVersion
        self.rightVersion = rightVersion
    }
}

/// Serial numbers queried from GetHardwareInfo.
public struct DeviceSerialNumbers: Equatable, Sendable {
    public var caseSerial: String
    public var leftSerial: String
    public var rightSerial: String

    public init(caseSerial: String = "Unknown", leftSerial: String = "Unknown", rightSerial: String = "Unknown") {
        self.caseSerial = caseSerial
        self.leftSerial = leftSerial
        self.rightSerial = rightSerial
    }
}
