import SwiftUI

/// Segmented noise control selector styled like macOS Control Center.
public struct NoiseControlPicker: View {
    public let selection: AncState?
    public var onSelect: (AncState) -> Void

    public init(selection: AncState?, onSelect: @escaping (AncState) -> Void) {
        self.selection = selection
        self.onSelect = onSelect
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            Text("Noise Control")
                .font(.system(size: 12, weight: .semibold))
                .foregroundColor(.secondary)

            HStack(spacing: 6) {
                ForEach(AncState.allCases) { mode in
                    let isSelected = (selection == mode)

                    Button(action: {
                        onSelect(mode)
                    }) {
                        VStack(spacing: 5) {
                            Image(systemName: mode.iconName)
                                .font(.system(size: 15, weight: isSelected ? .bold : .medium))
                                .foregroundColor(isSelected ? .white : .primary)

                            Text(mode.shortTitle)
                                .font(.system(size: 11, weight: isSelected ? .semibold : .regular))
                                .foregroundColor(isSelected ? .white : .primary)
                        }
                        .frame(maxWidth: .infinity)
                        .padding(.vertical, 10)
                        .background(
                            RoundedRectangle(cornerRadius: 8)
                                .fill(isSelected ? Color.accentColor : Color.primary.opacity(0.045))
                        )
                        .overlay(
                            RoundedRectangle(cornerRadius: 8)
                                .stroke(isSelected ? Color.clear : Color.primary.opacity(0.08), lineWidth: 1)
                        )
                        .contentShape(Rectangle())
                    }
                    .buttonStyle(.plain)
                    .accessibilityAddTraits(isSelected ? .isSelected : [])
                    .help(mode.title)
                }
            }
        }
        .padding(.top, 4)
    }
}
