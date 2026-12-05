import SwiftUI

/// Elegant circular battery gauge with charging icon and status badge.
public struct BatteryRingView: View {
    public let level: Int?
    public let isCharging: Bool
    public let title: String
    public let subtitle: String
    public let iconName: String

    public init(
        level: Int?,
        isCharging: Bool,
        title: String,
        subtitle: String,
        iconName: String
    ) {
        self.level = level
        self.isCharging = isCharging
        self.title = title
        self.subtitle = subtitle
        self.iconName = iconName
    }

    private var ringColor: Color {
        guard let level else { return .clear }
        if isCharging {
            return .green
        }
        if level <= 20 {
            return .red
        }
        if level <= 40 {
            return .orange
        }
        return .accentColor
    }

    public var body: some View {
        VStack(spacing: 7) {
            ZStack {
                // Background Track
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 4)
                    .frame(width: 48, height: 48)

                // Progress Ring
                Circle()
                    .trim(from: 0.0, to: CGFloat(max(0, min(100, level ?? 0))) / 100.0)
                    .stroke(
                        ringColor,
                        style: StrokeStyle(lineWidth: 4, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: 48, height: 48)
                    .animation(.easeInOut(duration: 0.4), value: level)

                // Center Icon / Charging Bolt
                VStack(spacing: 2) {
                    Image(systemName: iconName)
                        .font(.system(size: 16, weight: .medium))
                        .foregroundColor(.primary)

                    if isCharging {
                        Image(systemName: "bolt.fill")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundColor(.green)
                            .transition(.scale)
                    }
                }
            }

            // Percentage Label
            Text(level.map { "\($0)%" } ?? "—")
                .font(.system(size: 15, weight: .semibold, design: .rounded))
                .foregroundColor(.primary)

            // Title & Status
            VStack(spacing: 2) {
                Text(title)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundColor(.secondary)

                Text(subtitle)
                    .font(.system(size: 10, weight: .regular))
                    .foregroundColor(.secondary.opacity(0.8))
            }
        }
        .frame(minWidth: 80)
        .padding(.vertical, 8)
        .padding(.horizontal, 2)
    }
}
