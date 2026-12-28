import SwiftUI

struct OutputPicker: View {
    @ObservedObject var output: OutputModel
    let app: MixerApp
    let choice: OutputChoice?
    var tint = Color.blue
    let onSelect: (OutputDevice?) -> Void

    private var ownDevice: OutputDevice? {
        output.devices.first { $0.uid == app.ownOutputUID } ?? output.current
    }

    private var missing: OutputChoice? {
        choice.flatMap { choice in output.devices.contains { $0.uid == choice.uid } ? nil : choice }
    }

    var body: some View {
        VStack(spacing: 4) {
            DeviceRow(symbol: "speaker.wave.2.fill",
                      name: "Domyślne",
                      detail: ownDevice?.name ?? "",
                      tint: tint,
                      isSelected: choice == nil) { onSelect(nil) }
            ForEach(output.devices) { device in
                DeviceRow(symbol: device.symbol,
                          name: device.name,
                          tint: tint,
                          isSelected: device.uid == choice?.uid) { onSelect(device) }
            }
            if let missing {
                DeviceRow(symbol: missing.symbol, name: missing.name, detail: "Niepodłączone", tint: tint, isSelected: true) {}
            }
        }
        .accessibilityElement(children: .contain)
        .accessibilityLabel("Wyjście dźwięku: \(app.name)")
    }
}
