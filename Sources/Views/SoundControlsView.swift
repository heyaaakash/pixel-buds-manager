import SwiftUI

struct SoundControlsView: View {
    @ObservedObject var manager: PixelBudsManager

    var body: some View {
        VStack(spacing: 10) {
            VStack(spacing: 3) {
                SettingToggleRow(
                    iconName: "bubble.left.and.exclamationmark.bubble.right",
                    iconColor: .purple,
                    title: "Conversation Detection",
                    subtitle: "Pauses audio when you speak",
                    isOn: manager.soundSettings[.speechDetection] ?? false,
                    onToggle: { manager.toggle(.speechDetection) }
                )
                .disabled(manager.soundSettings[.speechDetection] == nil || manager.isSavingSetting)

                Divider().opacity(0.3)

                SettingToggleRow(
                    iconName: "ear.badge.checkmark",
                    iconColor: .blue,
                    title: "In-Ear Detection",
                    subtitle: "Pauses when an earbud is removed",
                    isOn: manager.soundSettings[.ohdEnable] ?? false,
                    onToggle: { manager.toggle(.ohdEnable) }
                )
                .disabled(manager.soundSettings[.ohdEnable] == nil || manager.isSavingSetting)

                Divider().opacity(0.3)

                SettingToggleRow(
                    iconName: "slider.horizontal.2.square",
                    iconColor: .orange,
                    title: "Volume EQ",
                    subtitle: "Boosts bass and treble at low volume",
                    isOn: manager.soundSettings[.volumeEqEnable] ?? false,
                    onToggle: { manager.toggle(.volumeEqEnable) }
                )
                .disabled(manager.soundSettings[.volumeEqEnable] == nil || manager.isSavingSetting)

                Divider().opacity(0.3)

                SettingToggleRow(
                    iconName: "antenna.radiowaves.left.and.right",
                    iconColor: .green,
                    title: "Multipoint Audio",
                    subtitle: "Switches between paired devices",
                    isOn: manager.soundSettings[.multipointEnable] ?? false,
                    onToggle: { manager.toggle(.multipointEnable) }
                )
                .disabled(manager.soundSettings[.multipointEnable] == nil || manager.isSavingSetting)
            }
            .padding(12)
            .background(
                RoundedRectangle(cornerRadius: 12)
                    .fill(Color.primary.opacity(0.045))
            )
        }
    }
}
