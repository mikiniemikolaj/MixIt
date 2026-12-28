import SwiftUI

struct SilentRow: View {
    let app: MixerApp
    @Binding var volume: Double
    let isSilenced: Bool
    let isSolo: Bool
    let onEditingChanged: (Bool) -> Void
    let onMute: () -> Void
    let onSolo: () -> Void
    @State private var isHovered = false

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
                      isSilenced: isSilenced,
                      onEditingChanged: onEditingChanged)
                .frame(width: 88)
                .opacity(isSilenced ? 0.45 : 1)
            ZStack(alignment: .trailing) {
                Text(volume, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .opacity(showsButton ? 0 : 1)
                IconButton(symbol: isSilenced ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           label: isSilenced ? "Włącz dźwięk: \(app.name)" : "Wycisz: \(app.name)",
                           isOn: isSilenced,
                           action: onMute)
                    .opacity(showsButton ? 1 : 0)
            }
            .frame(width: 38, alignment: .trailing)
        }
        .padding(.horizontal, 10)
        .frame(height: 38)
        .contentShape(.rect)
        .onHover { isHovered = $0 }
        .contextMenu {
            Button(isSilenced ? "Włącz dźwięk" : "Wycisz", action: onMute)
            Button(isSolo ? "Przywróć pozostałe aplikacje" : "Tylko ta aplikacja", action: onSolo)
        }
    }

    private var showsButton: Bool {
        isHovered || isSilenced
    }
}
