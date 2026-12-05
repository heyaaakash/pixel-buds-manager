import SwiftUI

/// Reusable settings row with icon, title, description, and toggle.
public struct SettingToggleRow: View {
    public let iconName: String
    public let iconColor: Color
    public let title: String
    public let subtitle: String
    public var isOn: Bool
    public var onToggle: () -> Void

    public init(
        iconName: String,
        iconColor: Color = .accentColor,
        title: String,
        subtitle: String,
        isOn: Bool,
        onToggle: @escaping () -> Void
    ) {
        self.iconName = iconName
        self.iconColor = iconColor
        self.title = title
        self.subtitle = subtitle
        self.isOn = isOn
        self.onToggle = onToggle
    }

    public var body: some View {
        HStack(spacing: 12) {
            ZStack {
                RoundedRectangle(cornerRadius: 7)
                    .fill(Color.primary.opacity(0.06))
                    .frame(width: 28, height: 28)

                Image(systemName: iconName)
                    .font(.system(size: 13, weight: .semibold))
                    .foregroundColor(.secondary)
            }

            VStack(alignment: .leading, spacing: 2) {
                Text(title)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.primary)

                Text(subtitle)
                    .font(.system(size: 11, weight: .regular))
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }

            Spacer()

            Toggle(title, isOn: Binding(
                get: { isOn },
                set: { newValue in
                    if newValue != isOn { onToggle() }
                }
            ))
            .toggleStyle(SwitchToggleStyle(tint: .accentColor))
            .labelsHidden()
        }
        .padding(.vertical, 4)
    }
}
