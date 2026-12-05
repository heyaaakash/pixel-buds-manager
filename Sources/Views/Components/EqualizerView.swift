import SwiftUI

/// 5-Band Equalizer view with preset selector and vertical sliders.
public struct EqualizerView: View {
    @ObservedObject public var manager: PixelBudsManager

    public init(manager: PixelBudsManager) {
        self.manager = manager
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack {
                Text("Equalizer")
                    .font(.system(size: 12, weight: .semibold))
                    .foregroundColor(.secondary)

                Spacer()

                // Preset Menu
                Menu {
                    ForEach(EqPreset.allCases.filter { $0 != .custom }) { preset in
                        Button(action: {
                            manager.eqBands = preset.bands
                        }) {
                            HStack {
                                Text(preset.rawValue)
                                if manager.selectedEqPreset == preset {
                                    Image(systemName: "checkmark")
                                }
                            }
                        }
                    }
                } label: {
                    HStack(spacing: 4) {
                        Text(manager.selectedEqPreset.rawValue)
                            .font(.system(size: 11, weight: .medium))
                        Image(systemName: "chevron.up.chevron.down")
                            .font(.system(size: 9))
                    }
                    .padding(.horizontal, 8)
                    .padding(.vertical, 3)
                    .background(
                        RoundedRectangle(cornerRadius: 6)
                            .fill(Color.primary.opacity(0.06))
                    )
                }
                .menuStyle(.borderlessButton)
            }

            // 5 Band Sliders
            HStack(spacing: 12) {
                BandSlider(
                    label: "Low Bass",
                    value: $manager.eqBands.lowBass
                )

                BandSlider(
                    label: "Bass",
                    value: $manager.eqBands.bass
                )

                BandSlider(
                    label: "Mid",
                    value: $manager.eqBands.mid
                )

                BandSlider(
                    label: "Treble",
                    value: $manager.eqBands.treble
                )

                BandSlider(
                    label: "Upper Treble",
                    value: $manager.eqBands.upperTreble
                )
            }
            .frame(height: 120)
            .padding(.top, 4)

            HStack {
                Spacer()
                Button("Apply Equalizer") { manager.saveEqualizer() }
                    .disabled(manager.eqBands == manager.savedEqualizer)
            }
        }
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: 12)
                .fill(Color.primary.opacity(0.045))
        )
    }
}

/// Vertical band slider with dB indicator.
private struct BandSlider: View {
    let label: String
    @Binding var value: Float

    var body: some View {
        VStack(spacing: 6) {
            // Value in dB
            Text(String(format: "%+.1f", value))
                .font(.system(size: 9, weight: .semibold, design: .monospaced))
                .foregroundColor(value == 0 ? .secondary : .accentColor)

            // Slider
            GeometryReader { geo in
                ZStack(alignment: .bottom) {
                    // Center zero line
                    Rectangle()
                        .fill(Color.primary.opacity(0.12))
                        .frame(height: 1)
                        .position(x: geo.size.width / 2, y: geo.size.height / 2)

                    // Vertical Slider track
                    Slider(
                        value: Binding(
                            get: { Double(value) },
                            set: { value = Float($0) }
                        ),
                        in: -6.0...6.0,
                        step: 0.5
                    )
                    .rotationEffect(.degrees(-90))
                    .frame(width: geo.size.height, height: geo.size.width)
                    .position(x: geo.size.width / 2, y: geo.size.height / 2)
                }
            }

            // Band Name
            Text(label)
                .font(.system(size: 9, weight: .medium))
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)
                .lineLimit(2)
                .frame(height: 22)
        }
    }
}
