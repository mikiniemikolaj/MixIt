import SwiftUI

struct OutputCard: View {
    @ObservedObject var output: OutputModel
    let routedUIDs: Set<String>
    @State private var isOpen = false
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    var body: some View {
        VStack(spacing: 0) {
            if let device = output.current {
                DeviceVolumeView(device: device, volume: output.volume(of: device), isOpen: isOpen, toggle: toggle)
                    .id(device.id)
            } else {
                Text("Brak wyjścia dźwięku")
                    .font(.system(size: 13, weight: .medium))
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(12)
            }
            if isOpen {
                VStack(spacing: 4) {
                    ForEach(output.devices) { device in
                        DeviceRow(symbol: device.symbol, name: device.name, isSelected: device.id == output.current?.id) {
                            output.select(device)
                        }
                    }
                }
                .padding([.horizontal, .bottom], 10)
                .transition(.opacity)
            }
            ForEach(output.others(among: routedUIDs)) { device in
                Divider().padding(.horizontal, 10)
                DeviceVolumeView(device: device, volume: output.volume(of: device))
                    .transition(.opacity)
            }
        }
        .background(.primary.opacity(isOpen || isHovered ? 0.09 : 0.05))
        .clipShape(.rect(cornerRadius: 14))
        .onHover { hovering in withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering } }
    }

    private func toggle() {
        withAnimation(reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.22)) { isOpen.toggle() }
    }
}

private struct DeviceVolumeView: View {
    let device: OutputDevice
    @ObservedObject var volume: DeviceVolume
    var isOpen = false
    var toggle: (() -> Void)?

    var body: some View {
        VStack(spacing: 0) {
            if let toggle {
                Button(action: toggle) { header }
                    .buttonStyle(.plain)
                    .accessibilityHint("Wybór wyjścia dźwięku")
                    .accessibilityValue(isOpen ? "rozwinięte" : "zwinięte")
            } else {
                header
            }
            controls
                .padding(.horizontal, 10)
                .padding(.bottom, 8)
        }
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(systemName: device.symbol)
                .font(.system(size: 14, weight: .semibold))
                .foregroundStyle(.blue)
                .frame(width: 28, height: 28)
                .background(.blue.opacity(0.16), in: .rect(cornerRadius: 8))
            Text(device.name)
                .font(.system(size: 13, weight: .medium))
                .lineLimit(1)
            Spacer(minLength: 8)
            if let level = volume.level {
                Text(level, format: .percent.precision(.fractionLength(0)))
                    .font(.system(size: 14, weight: .semibold, design: .rounded))
                    .monospacedDigit()
                    .opacity(volume.isMuted ? 0.4 : 1)
            }
            if toggle != nil {
                Image(systemName: "chevron.right")
                    .font(.system(size: 10, weight: .bold))
                    .foregroundStyle(.tertiary)
                    .rotationEffect(.degrees(isOpen ? 90 : 0))
            }
        }
        .padding(10)
        .contentShape(.rect)
    }

    @ViewBuilder private var controls: some View {
        if volume.level != nil {
            HStack(spacing: 8) {
                IconButton(symbol: volume.isMuted ? "speaker.slash.fill" : "speaker.wave.2.fill",
                           label: volume.isMuted ? "Włącz dźwięk: \(device.name)" : "Wycisz: \(device.name)",
                           isOn: volume.isMuted,
                           action: volume.toggleMute)
                VolumeBar(label: "Głośność: \(device.name)",
                          volume: Binding(get: { volume.level ?? 0 }, set: volume.setLevel),
                          tint: .blue,
                          height: 10,
                          isSilenced: volume.isMuted,
                          onEditingChanged: { _ in })
            }
        } else {
            Text("Głośność tego wyjścia zmienisz tylko na samym urządzeniu.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .frame(maxWidth: .infinity, alignment: .leading)
        }
    }
}
