import SwiftUI

struct OutputCard: View {
    @ObservedObject var output: OutputModel
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var volume: Binding<Double> {
        Binding(get: { output.volume ?? 0 }, set: { output.setVolume($0) })
    }

    var body: some View {
        VStack(spacing: 0) {
            Button {
                withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.22)) { isOpen.toggle() }
            } label: {
                header
            }
            .buttonStyle(.plain)
            .accessibilityHint("Wybór wyjścia dźwięku")
            .accessibilityValue(isOpen ? "rozwinięte" : "zwinięte")
            controls
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
            if isOpen {
                VStack(spacing: 4) {
                    ForEach(output.devices) { device in
                        DeviceRow(device: device, isSelected: device.id == output.currentID) { output.select(device) }
                    }
                }
                .padding([.horizontal, .bottom], 10)
                .transition(.opacity)
            }
        }
        .background(.primary.opacity(isOpen || isHovered ? 0.09 : 0.05))
        .clipShape(.rect(cornerRadius: 14))
        .onHover { hovering in withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering } }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: output.current?.symbol ?? "speaker.slash.fill")
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.blue)
                .frame(width: 28, height: 28)
                .background(.blue.opacity(0.16), in: .rect(cornerRadius: 8))
            Text(output.current?.name ?? "Brak wyjścia dźwięku")
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 8)
            if let volume = output.volume {
                Text(volume, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .opacity(output.isMuted ? 0.4 : 1)
            }
            Image(systemName: "chevron.right")
                .font(.system(size: 10, weight: .bold))
                .foregroundStyle(.tertiary)
                .rotationEffect(.degrees(isOpen ? 90 : 0))
        }
        .padding(10)
        .contentShape(.rect)
    }

    @ViewBuilder private var controls: some View {
        if output.volume != nil {
            HStack(spacing: 8) {
                IconButton(symbol: output.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           label: output.isMuted ? "Włącz dźwięk Maca" : "Wycisz Maca",
                           isOn: output.isMuted,
                           action: output.toggleMute)
                VolumeBar(label: "Głośność Maca",
                          volume: volume,
                          tint: .blue,
                          height: 10,
                          isSilenced: output.isMuted,
                          onEditingChanged: { _ in })
            }
        } else if output.current != nil {
            Text("Głośność tego wyjścia zmienisz tylko na samym urządzeniu.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}

private struct DeviceRow: View {
    let device: OutputDevice
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: device.symbol)
                    .frame(width: 18)
                Text(device.name)
                    .lineLimit(1)
                Spacer(minLength: 0)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(isSelected ? AnyShapeStyle(.blue) : AnyShapeStyle(.primary.opacity(isHovered ? 0.14 : 0.07)), in: .rect(cornerRadius: 9))
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
