import SwiftUI

struct MenuBarView: View {
    enum Tab: String, CaseIterable, Hashable {
        case overview = "Overview"
        case sound = "Sound"
        case settings = "Settings"
    }

    static let width: CGFloat = 360

    // Use the property wrapper directly so command-line tools can build without SwiftUI macros.
    private typealias SelectionState = State<Tab>

    @ObservedObject var manager: PixelBudsManager
    @SelectionState private var selection: Tab
    let openConnectionLog: () -> Void
    let resize: (CGFloat) -> Void

    init(manager: PixelBudsManager, initialTab: Tab = .overview, resize: @escaping (CGFloat) -> Void = { _ in }, openConnectionLog: @escaping () -> Void) {
        self.manager = manager
        _selection = State(initialValue: initialTab)
        self.openConnectionLog = openConnectionLog
        self.resize = resize
    }

    var body: some View {
        VStack(spacing: 0) {
            HStack {
                Label("Pixel Buds", systemImage: "earbuds")
                    .font(.system(size: 15, weight: .semibold))
                Spacer()
                Button("Quit") { NSApp.terminate(nil) }
                    .buttonStyle(.plain)
                    .font(.caption)
                    .foregroundStyle(.secondary)
            }
            .padding(.horizontal, 16)
            .padding(.top, 16)
            .padding(.bottom, 12)

            Picker("Menu section", selection: $selection) {
                ForEach(Tab.allCases, id: \.self) { tab in
                    Text(tab.rawValue).tag(tab)
                }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .padding(.horizontal, 16)
            .padding(.bottom, 16)

            tabContent
                .padding(.horizontal, 16)
                .padding(.bottom, 16)
                .frame(maxWidth: .infinity, alignment: .topLeading)

            if selection != .settings, let error = manager.settingError {
                Label(error, systemImage: "exclamationmark.circle")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.horizontal, 16)
                    .padding(.bottom, 14)
            }
        }
        .frame(width: Self.width)
        .fixedSize(horizontal: false, vertical: true)
        .background(GeometryReader { geometry in
            Color.clear.preference(key: MenuHeightKey.self, value: geometry.size.height)
        })
        .onPreferenceChange(MenuHeightKey.self, perform: resize)
    }

    @ViewBuilder
    private var tabContent: some View {
        switch selection {
        case .overview:
            VStack(alignment: .leading, spacing: 12) {
                DeviceStatusCard(manager: manager)
                VStack(spacing: 4) {
                    NoiseControlPicker(selection: manager.ancMode) { manager.setAnc($0) }
                        .disabled(!manager.isConnected || manager.ancMode == nil || manager.isSavingSetting)
                    if manager.placement?.leftBudInCase == true || manager.placement?.rightBudInCase == true {
                        Label("Put both earbuds in ears to engage noise cancellation", systemImage: "info.circle")
                            .font(.caption2)
                            .foregroundStyle(.secondary)
                    }
                }
                connectionMessage
            }
        case .sound:
            VStack(spacing: 10) {
                SoundControlsView(manager: manager)
                    .disabled(!manager.isConnected)
                EqualizerView(manager: manager)
                    .disabled(!manager.isConnected || manager.savedEqualizer == nil || manager.isSavingSetting)
            }
        case .settings:
            SettingsView(manager: manager, openConnectionLog: openConnectionLog)
        }
    }

    @ViewBuilder
    private var connectionMessage: some View {
        if !manager.isConnected && !manager.isConnecting {
            VStack(alignment: .leading, spacing: 7) {
                Text("Pair or wake your earbuds in Bluetooth settings to use the controls.")
                    .font(.caption)
                    .foregroundStyle(.secondary)
                Button("Open Bluetooth Settings") {
                    if let url = URL(string: "x-apple.systempreferences:com.apple.BluetoothSettings") {
                        NSWorkspace.shared.open(url)
                    }
                }
                .controlSize(.small)
            }
            .padding(.horizontal, 6)
        }
    }
}

private struct MenuHeightKey: PreferenceKey {
    static let defaultValue: CGFloat = 0
    static func reduce(value: inout CGFloat, nextValue: () -> CGFloat) { value = nextValue() }
}
