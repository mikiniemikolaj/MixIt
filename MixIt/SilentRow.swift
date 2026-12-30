import SwiftUI

struct SilentRow: View {
    let app: MixerApp
    let output: OutputModel
    let volume: Double
    let isSilenced: Bool
    let isSolo: Bool
    let choice: OutputChoice?
    let isConnected: Bool
    let isOpen: Bool
    let toggle: () -> Void
    let onVolume: (Double) -> Void
    let onEditingChanged: (Bool) -> Void
    let onMute: () -> Void
    let onSolo: () -> Void
    let onOutput: (OutputDevice?) -> Void
    @State private var isHovered = false
    @State private var isEditing = false

    var body: some View {
        VStack(spacing: 0) {
            row
            if isOpen {
                OutputPicker(output: output, app: app, choice: choice, onSelect: onOutput)
                    .padding(.horizontal, 10)
                    .padding(.top, 2)
                    .padding(.bottom, 8)
                    .transition(.opacity)
            }
        }
    }

    private var row: some View {
        HStack(spacing: 10) {
            Button(action: toggle) { title }
                .buttonStyle(.plain)
                .accessibilityHint("Wybór wyjścia dźwięku")
                .accessibilityValue(isOpen ? "rozwinięte" : "zwinięte")
            VolumeBar(label: "Głośność: \(app.name)",
                      volume: Binding(get: { volume }, set: onVolume),
                      height: 6,
                      isBoostable: true,
                      isSilenced: isSilenced,
                      onEditingChanged: edit)
                .frame(width: 88)
                .opacity(isSilenced ? 0.45 : 1)
            ZStack(alignment: .trailing) {
                Text(volume, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 12, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .foregroundStyle(volume > 1 ? AnyShapeStyle(.orange) : AnyShapeStyle(.secondary))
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

    private var title: some View {
        HStack(spacing: 10) {
            AppIcon(app: app, side: 26, output: choice, isConnected: isConnected)
            HStack(spacing: 5) {
                Text(app.name)
                    .font(.system(size: 13, weight: .medium))
                    .lineLimit(1)
                    .minimumScaleFactor(0.85)
                Image(systemName: "chevron.right")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
                    .opacity(isHovered || isOpen ? 1 : 0)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
        .contentShape(.rect)
    }

    private var showsButton: Bool {
        isSilenced || (isHovered && !isEditing)
    }

    private func edit(_ isEditing: Bool) {
        self.isEditing = isEditing
        onEditingChanged(isEditing)
    }
}

extension SilentRow: Equatable {
    nonisolated static func == (left: SilentRow, right: SilentRow) -> Bool {
        left.app == right.app
            && left.volume == right.volume
            && left.isSilenced == right.isSilenced
            && left.isSolo == right.isSolo
            && left.choice == right.choice
            && left.isConnected == right.isConnected
            && left.isOpen == right.isOpen
    }
}
