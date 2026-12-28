import ServiceManagement
import SwiftUI

struct SettingsCard: View {
    @ObservedObject var hotKeys: HotKeys
    @StateObject private var loginItem = LoginItem()
    @State var isOpen = false

    private var needsAttention: Bool {
        hotKeys.isUnavailable || loginItem.needsApproval || loginItem.error != nil
    }

    var body: some View {
        ExpandableCard(title: "Ustawienia",
                       icon: "gearshape.fill",
                       color: .gray,
                       value: needsAttention ? "Wymaga uwagi" : "",
                       valueColor: .orange,
                       isOpen: isOpen,
                       toggle: { isOpen.toggle() }) {
            VStack(alignment: .leading, spacing: 10) {
                switchRow("Skróty klawiszowe", isOn: $hotKeys.isEnabled)
                if hotKeys.isEnabled {
                    shortcutRow("Otwórz MixIt", HotKeys.panelLabel)
                    shortcutRow("Włącz profil o tym numerze", HotKeys.profileLabel)
                }
                if hotKeys.isUnavailable {
                    Text("Część skrótów zajęła inna aplikacja.").foregroundStyle(.orange)
                }
                Divider()
                switchRow("Uruchamiaj razem z macOS", isOn: Binding(get: { loginItem.isEnabled }, set: loginItem.set))
                if loginItem.needsApproval {
                    Button("macOS czeka na zgodę. Otwórz Ustawienia") { SMAppService.openSystemSettingsLoginItems() }
                        .buttonStyle(.plain)
                        .foregroundStyle(.orange)
                } else if let error = loginItem.error {
                    Text(error).foregroundStyle(.orange)
                }
            }
            .font(.system(size: 12))
        }
        .onAppear(perform: loginItem.refresh)
    }

    private func switchRow(_ title: String, isOn: Binding<Bool>) -> some View {
        HStack {
            Text(title)
            Spacer()
            Toggle(title, isOn: isOn)
                .labelsHidden()
                .toggleStyle(.switch)
                .controlSize(.mini)
        }
    }

    private func shortcutRow(_ title: String, _ shortcut: String) -> some View {
        HStack {
            Text(title)
            Spacer()
            Text(shortcut)
        }
        .foregroundStyle(.secondary)
    }
}
