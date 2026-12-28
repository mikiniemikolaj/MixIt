import SwiftUI

struct DuckingCard: View {
    @ObservedObject var model: MixerModel
    @State var isOpen = false

    private static let defaultLevel = 0.3

    private var status: String {
        guard model.ducking.isEnabled else { return "Wyłączone" }
        return model.isDucking ? "Działa" : "Włączone"
    }

    var body: some View {
        ExpandableCard(title: "Auto-ściszanie",
                       icon: "waveform.badge.mic",
                       color: .orange,
                       value: status,
                       valueColor: model.isDucking ? .orange : .secondary,
                       isOpen: isOpen,
                       toggle: { isOpen.toggle() }) {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text("Ściszaj automatycznie")
                    Spacer()
                    Toggle("Ściszaj automatycznie", isOn: $model.ducking.isEnabled)
                        .labelsHidden()
                        .toggleStyle(.switch)
                        .controlSize(.mini)
                }
                Divider()
                section("Gdy ta aplikacja", excluded: model.ducking.triggers.map(\.id)) { app in
                    model.ducking.triggers.append(.init(id: app.id, name: app.name))
                }
                ForEach(model.ducking.triggers) { trigger in
                    HStack {
                        Text(trigger.name).lineLimit(1)
                        Spacer(minLength: 8)
                        removeButton(trigger.name) { model.ducking.triggers.removeAll { $0.id == trigger.id } }
                    }
                }
                Picker("Warunek", selection: $model.ducking.condition) {
                    ForEach(Ducking.Condition.allCases) { Text($0.name) }
                }
                .pickerStyle(.segmented)
                .labelsHidden()
                Divider()
                section("Ścisz te aplikacje do", excluded: model.ducking.targets.map(\.id)) { app in
                    model.ducking.targets.append(.init(id: app.id, name: app.name, level: Self.defaultLevel))
                }
                ForEach($model.ducking.targets) { $target in
                    HStack(spacing: 8) {
                        Text(target.name)
                            .lineLimit(1)
                            .frame(maxWidth: .infinity, alignment: .leading)
                        VolumeBar(label: "Poziom po ściszeniu: \(target.name)",
                                  volume: $target.level,
                                  tint: .orange,
                                  height: 6,
                                  onEditingChanged: model.setEditing)
                            .frame(width: 88)
                        Text(target.level, format: .percent.precision(.fractionLength(0)))
                            .font(.system(size: 12, weight: .semibold, design: .rounded))
                            .monospacedDigit()
                            .foregroundStyle(.secondary)
                            .frame(width: 38, alignment: .trailing)
                        removeButton(target.name) { [id = target.id] in model.ducking.targets.removeAll { $0.id == id } }
                    }
                }
            }
            .font(.system(size: 12))
        }
    }

    private func section(_ title: String, excluded: [String], add: @escaping (MixerApp) -> Void) -> some View {
        let available = model.apps.filter { !excluded.contains($0.id) }
        return HStack {
            Text(title).foregroundStyle(.secondary)
            Spacer()
            Menu("Dodaj") {
                ForEach(available) { app in
                    Button(app.name) { add(app) }
                }
            }
            .menuStyle(.borderlessButton)
            .fixedSize()
            .disabled(available.isEmpty)
            .accessibilityLabel("\(title): dodaj aplikację")
        }
    }

    private func removeButton(_ name: String, action: @escaping () -> Void) -> some View {
        Button(action: action) {
            Image(systemName: "xmark")
                .font(.system(size: 9, weight: .bold))
                .foregroundStyle(.secondary)
                .frame(width: 18, height: 18)
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .help("Usuń z listy")
        .accessibilityLabel("Usuń z listy: \(name)")
    }
}
