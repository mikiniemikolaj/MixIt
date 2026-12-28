import SwiftUI

struct SilentRow: View {
    let app: MixerApp
    @Binding var volume: Double
    let onEditingChanged: (Bool) -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: app.artwork.icon)
                .resizable()
                .interpolation(.high)
                .frame(width: 26, height: 26)
                .accessibilityHidden(true)
            Text(app.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
                .minimumScaleFactor(0.85)
                .frame(maxWidth: .infinity, alignment: .leading)
            VolumeBar(label: "Głośność: \(app.name)",
                      volume: $volume,
                      height: 6,
                      onEditingChanged: onEditingChanged)
                .frame(width: 88)
            Text(volume, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 12, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(.secondary)
                .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
    }
}
