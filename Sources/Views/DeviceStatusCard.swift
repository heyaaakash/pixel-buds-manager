import SwiftUI

struct DeviceStatusCard: View {
    @ObservedObject var manager: PixelBudsManager

    var body: some View {
        VStack(spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(manager.deviceName)
                            .font(.system(size: 17, weight: .semibold))

                        Label(manager.connectionStatusText, systemImage: manager.isConnected ? "checkmark.circle.fill" : "circle")
                            .font(.caption)
                            .foregroundStyle(manager.isConnected ? Color.green : Color.secondary)
                    }
                    Spacer()
                    if manager.isConnecting {
                        ProgressView().controlSize(.small)
                            .accessibilityLabel("Connecting")
                    } else if manager.isConnected {
                        Button("Disconnect") { manager.disconnect() }
                    } else {
                        Button("Connect") { manager.connect() }
                            .buttonStyle(.borderedProminent)
                    }
                }

                HStack(spacing: 8) {
                    gauge("Left Bud", manager.battery.leftBudBattery, placementLabel(manager.placement?.leftBudInCase), "earbuds")
                    caseGauge
                    gauge("Right Bud", manager.battery.rightBudBattery, placementLabel(manager.placement?.rightBudInCase), "earbuds")
                }
        }
        .padding(16)
        .background(
            RoundedRectangle(cornerRadius: 16)
                .fill(Color.primary.opacity(0.045))
        )
    }

    private var caseGauge: some View {
        let cached = manager.caseBatteryIsLastSeen
        let battery = manager.battery.caseBattery
        let subtitle: String
        if cached, let lastSeen = manager.caseBatteryLastSeen {
            subtitle = "Last seen " + lastSeen.formatted(date: .omitted, time: .shortened)
        } else if battery?.state.isCharging == true {
            subtitle = "Charging"
        } else {
            subtitle = battery == nil ? "Unavailable" : ""
        }

        return BatteryRingView(
            level: battery?.level,
            isCharging: !cached && (battery?.state.isCharging ?? false),
            title: "Case",
            subtitle: subtitle,
            iconName: "case"
        )
        .frame(maxWidth: .infinity)
    }

    private func gauge(_ title: String, _ battery: DeviceBattery?, _ placement: String?, _ icon: String) -> some View {
        let charging = battery?.state.isCharging ?? false
        return BatteryRingView(
            level: battery?.level,
            isCharging: charging,
            title: title,
            subtitle: charging ? "Charging" : placement ?? (battery == nil ? "Unavailable" : ""),
            iconName: icon
        )
        .frame(maxWidth: .infinity)
    }

    private func placementLabel(_ inCase: Bool?) -> String? {
        inCase.map { $0 ? "In case" : "Out of case" }
    }
}
