import SwiftUI

struct PlayingCard: View {
    let app: MixerApp
    let meter: LevelMeter
    @Binding var volume: Double
    let isSilenced: Bool
    let isSolo: Bool
    let isDucked: Bool
    let onEditingChanged: (Bool) -> Void
    let onMute: () -> Void
    let onSolo: () -> Void

    var body: some View {
        VStack(spacing: 6) {
            HStack(spacing: 10) {
                Image(nsImage: app.artwork.icon)
                    .resizable()
                    .interpolation(.high)
                    .frame(width: 40, height: 40)
                    .accessibilityHidden(true)
                VStack(alignment: .leading, spacing: 1) {
                    Text(app.name)
                        .font(.system(size: 14, weight: .semibold))
                    Text(isSolo ? "Tylko ta aplikacja" : isSilenced ? "Wyciszone" : isDucked ? "Ściszone automatycznie" : "Gra teraz")
                        .font(.system(size: 11, weight: .medium))
                        .foregroundStyle(.secondary)
                }
                .lineLimit(1)
                Spacer(minLength: 8)
                Text(volume, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 22, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .opacity(isSilenced ? 0.4 : 1)
            }
            HStack(spacing: 8) {
                IconButton(symbol: isSilenced ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           label: isSilenced ? "Włącz dźwięk: \(app.name)" : "Wycisz: \(app.name)",
                           isOn: isSilenced,
                           action: onMute)
                VolumeBar(label: "Głośność: \(app.name)",
                          volume: $volume,
                          tint: app.artwork.tint,
                          height: 10,
                          isSilenced: isSilenced,
                          meter: meter,
                          appID: app.id,
                          onEditingChanged: onEditingChanged)
                IconButton(symbol: "scope",
                           label: isSolo ? "Przywróć pozostałe aplikacje" : "Tylko ta aplikacja: \(app.name)",
                           isOn: isSolo,
                           action: onSolo)
            }
        }
        .padding(.horizontal, 12)
        .padding(.top, 12)
        .padding(.bottom, 8)
        .background { backdrop }
        .background(.primary.opacity(0.05))
        .clipShape(.rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(app.artwork.tint.opacity(0.25)))
    }

    private var backdrop: some View {
        GeometryReader { geometry in
            RadialGradient(colors: [app.artwork.tint.opacity(0.42), app.artwork.tint.opacity(0.14), app.artwork.tint.opacity(0.04)],
                           center: UnitPoint(x: 0.1, y: 0),
                           startRadius: 0,
                           endRadius: geometry.size.width)
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}
