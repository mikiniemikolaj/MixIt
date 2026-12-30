import SwiftUI

struct PlayingCard: View {
    let app: MixerApp
    let meter: LevelMeter
    let output: OutputModel
    let volume: Double
    let isSilenced: Bool
    let isSolo: Bool
    let note: String?
    let choice: OutputChoice?
    let isConnected: Bool
    let isOpen: Bool
    let toggle: () -> Void
    let onVolume: (Double) -> Void
    let onEditingChanged: (Bool) -> Void
    let onMute: () -> Void
    let onSolo: () -> Void
    let onOutput: (OutputDevice?) -> Void

    private var status: String {
        if isSolo { return "Tylko ta aplikacja" }
        if let note { return note }
        guard let choice else { return "Gra teraz" }
        return isConnected ? choice.name : "\(choice.name): niepodłączone"
    }

    var body: some View {
        VStack(spacing: 6) {
            Button(action: toggle) { header }
                .buttonStyle(.plain)
                .accessibilityHint("Wybór wyjścia dźwięku")
                .accessibilityValue(isOpen ? "rozwinięte" : "zwinięte")
            HStack(spacing: 8) {
                IconButton(symbol: isSilenced ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           label: isSilenced ? "Włącz dźwięk: \(app.name)" : "Wycisz: \(app.name)",
                           isOn: isSilenced,
                           action: onMute)
                VolumeBar(label: "Głośność: \(app.name)",
                          volume: Binding(get: { volume }, set: onVolume),
                          tint: app.artwork.tint,
                          height: 10,
                          isBoostable: true,
                          isSilenced: isSilenced,
                          meter: meter,
                          appID: app.id,
                          onEditingChanged: onEditingChanged)
                IconButton(symbol: "scope",
                           label: isSolo ? "Przywróć pozostałe aplikacje" : "Tylko ta aplikacja: \(app.name)",
                           isOn: isSolo,
                           action: onSolo)
            }
            if isOpen {
                OutputPicker(output: output, app: app, choice: choice, tint: app.artwork.tint, onSelect: onOutput)
                    .padding(.top, 2)
                    .padding(.bottom, 4)
                    .transition(.opacity)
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

    private var header: some View {
        HStack(spacing: 10) {
            AppIcon(app: app, side: 40, output: choice, isConnected: isConnected)
            VStack(alignment: .leading, spacing: 1) {
                Text(app.name)
                    .font(.system(size: 14, weight: .semibold))
                Text(status)
                    .font(.system(size: 11, weight: .medium))
                    .foregroundStyle(.secondary)
            }
            .lineLimit(1)
            Spacer(minLength: 8)
            Text(volume, format: .percent.precision(.fractionLength(0)))
                .font(.system(size: 22, weight: .semibold, design: .rounded))
                .monospacedDigit()
                .foregroundStyle(volume > 1 ? AnyShapeStyle(.orange) : AnyShapeStyle(.primary))
                .opacity(isSilenced ? 0.4 : 1)
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
        }
        .contentShape(.rect)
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

extension PlayingCard: Equatable {
    nonisolated static func == (left: PlayingCard, right: PlayingCard) -> Bool {
        left.app == right.app
            && left.volume == right.volume
            && left.isSilenced == right.isSilenced
            && left.isSolo == right.isSolo
            && left.note == right.note
            && left.choice == right.choice
            && left.isConnected == right.isConnected
            && left.isOpen == right.isOpen
    }
}
