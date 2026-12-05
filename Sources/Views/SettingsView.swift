import SwiftUI

struct SettingsView: View {
    @ObservedObject var manager: PixelBudsManager
    var openConnectionLog: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 16) {
            Toggle("Show earbud battery in the menu bar", isOn: $manager.showBatteryInMenuBar)

            GroupBox("Firmware and Hardware") {
                Grid(alignment: .leading, horizontalSpacing: 20, verticalSpacing: 10) {
                    GridRow {
                        Color.clear.frame(width: 1, height: 1)
                        Text("Firmware").fontWeight(.semibold)
                        Text("Serial number").fontWeight(.semibold)
                    }
                    hardwareRow("Left bud", manager.firmwareVersions.leftVersion, manager.serialNumbers.leftSerial)
                    hardwareRow("Right bud", manager.firmwareVersions.rightVersion, manager.serialNumbers.rightSerial)
                    hardwareRow("Case", manager.firmwareVersions.caseVersion, manager.serialNumbers.caseSerial)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(10)
            }

            GroupBox("Maestro Connection Log") {
                Button("View Connection Log…", action: openConnectionLog)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(10)
            }
        }
    }

    private func hardwareRow(_ name: String, _ firmware: String, _ serial: String) -> some View {
        GridRow {
            Text(name)
            Text(firmware).monospaced().foregroundStyle(.secondary)
            Text(serial).monospaced().foregroundStyle(.secondary)
        }
        .textSelection(.enabled)
    }
}

struct ConnectionLogView: View {
    @ObservedObject var manager: PixelBudsManager

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            ScrollView {
                if manager.activityLogs.isEmpty {
                    Text("Connection activity appears here.")
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity, alignment: .leading)
                } else {
                    Text(manager.activityLogs.joined(separator: "\n"))
                        .font(.system(.caption, design: .monospaced))
                        .textSelection(.enabled)
                        .frame(maxWidth: .infinity, alignment: .leading)
                }
            }
            Button("Clear Log") { manager.activityLogs.removeAll() }
                .disabled(manager.activityLogs.isEmpty)
        }
        .padding(14)
        .frame(minWidth: 360, minHeight: 230)
    }
}
