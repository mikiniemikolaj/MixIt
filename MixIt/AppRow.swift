import SwiftUI

struct AppRow: View {
    let app: MixerApp
    let hasFailed: Bool
    @Binding var volume: Double
    let onFinish: () -> Void

    var body: some View {
        HStack(spacing: 10) {
            Image(nsImage: app.icon)
                .resizable()
                .frame(width: 28, height: 28)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 2) {
                HStack(spacing: 6) {
                    Text(app.name)
                        .lineLimit(1)
                    if app.isPlaying {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.caption2)
                            .foregroundStyle(.tint)
                            .accessibilityLabel("Odtwarza dźwięk")
                    }
                    Spacer(minLength: 8)
                    Text(volume, format: .percent.precision(.fractionLength(0)))
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }
                Slider(value: $volume, in: 0...1) { isEditing in
                    if !isEditing { onFinish() }
                }
                .controlSize(.small)
                .accessibilityLabel("Głośność: \(app.name)")
                if hasFailed {
                    Text("Nie udało się zmienić głośności tej aplikacji.")
                        .font(.caption)
                        .foregroundStyle(.secondary)
                }
            }
        }
        .padding(.vertical, 5)
    }
}
