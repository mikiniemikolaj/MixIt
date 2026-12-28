import SwiftUI

struct ProfileBar: View {
    @ObservedObject var model: MixerModel
    @State private var isNaming = false
    @State private var renamedID: UUID?
    @State private var name = ""
    @FocusState private var isFieldFocused: Bool

    var body: some View {
        Group {
            if isNaming {
                nameField
            } else {
                chips
            }
        }
        .frame(height: 30)
    }

    private var chips: some View {
        HStack(spacing: 6) {
            if model.profiles.isEmpty {
                Button { startNaming() } label: {
                    Label("Zapisz głośności jako profil", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundStyle(.secondary)
                        .frame(maxWidth: .infinity)
                        .frame(height: 30)
                        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 10))
                        .contentShape(.rect)
                }
                .buttonStyle(.press)
            } else {
                ScrollView(.horizontal) {
                    HStack(spacing: 6) {
                        ForEach(model.profiles) { profile in chip(profile) }
                    }
                }
                .scrollIndicators(.never)
                .scrollBounceBehavior(.basedOnSize)
                .clipShape(.rect(cornerRadius: 10))
                IconButton(symbol: "plus", label: "Zapisz głośności jako nowy profil") { startNaming() }
            }
        }
    }

    private func chip(_ profile: Profile) -> some View {
        let isActive = model.isActive(profile)
        return Button { model.apply(profile) } label: {
            Text(profile.name)
                .font(.system(size: 12, weight: .medium))
                .lineLimit(1)
                .foregroundStyle(isActive ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
                .padding(.horizontal, 12)
                .frame(height: 30)
                .background(isActive ? AnyShapeStyle(.blue) : AnyShapeStyle(.primary.opacity(0.08)), in: .rect(cornerRadius: 10))
                .contentShape(.rect)
        }
        .buttonStyle(.press)
        .help("Kliknij prawym przyciskiem, aby zmienić lub usunąć profil")
        .accessibilityAddTraits(isActive ? .isSelected : [])
        .contextMenu {
            Button("Zapisz tu obecne głośności") { model.update(profile) }
            Button("Zmień nazwę") { startNaming(profile) }
            Divider()
            Button("Usuń profil", role: .destructive) { model.delete(profile) }
        }
    }

    private var nameField: some View {
        HStack(spacing: 6) {
            TextField("Nazwa profilu, np. Praca", text: $name)
                .textFieldStyle(.plain)
                .font(.system(size: 12))
                .focused($isFieldFocused)
                .onSubmit(save)
                .onExitCommand(perform: stopNaming)
                .padding(.horizontal, 10)
                .frame(height: 30)
                .background(.primary.opacity(0.08), in: .rect(cornerRadius: 10))
            IconButton(symbol: "checkmark", label: "Zapisz profil", action: save)
                .disabled(trimmedName.isEmpty)
            IconButton(symbol: "xmark", label: "Anuluj", action: stopNaming)
        }
        .onAppear { isFieldFocused = true }
    }

    private var trimmedName: String {
        name.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private func startNaming(_ profile: Profile? = nil) {
        renamedID = profile?.id
        name = profile?.name ?? ""
        isNaming = true
    }

    private func stopNaming() {
        isNaming = false
        renamedID = nil
    }

    private func save() {
        guard !trimmedName.isEmpty else { return }
        if let renamedID {
            model.renameProfile(renamedID, to: trimmedName)
        } else {
            model.addProfile(named: trimmedName)
        }
        stopNaming()
    }
}
