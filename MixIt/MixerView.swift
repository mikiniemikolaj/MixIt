import SwiftUI

struct MixerView: View {
    @ObservedObject var model: MixerModel
    let output: OutputModel
    let hotKeys: HotKeys
    @ObservedObject var update: AppUpdate
    @ObservedObject var panel: PanelState
    let availableHeight: CGFloat
    @State private var contentHeight: CGFloat = 0
    @State private var openID: String?
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    static let width: CGFloat = 340 + 2 * margin
    private static let margin: CGFloat = 24
    private static let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!

    private var playing: [MixerApp] { model.apps.filter(\.isPlaying) }
    private var silent: [MixerApp] { model.apps.filter { !$0.isPlaying } }

    var body: some View {
        VStack(spacing: 8) {
            ScrollView {
                VStack(spacing: 8) {
                    if let version = update.announcedVersion {
                        UpdateCard(update: update, version: version)
                            .entrance(0, isShown: panel.isShown)
                            .transition(.blurReplace)
                    }
                    if model.isDenied { permissionNotice }
                    if !failedNames.isEmpty { failureNotice }
                    OutputCard(output: output, routedUIDs: model.routedUIDs)
                        .entrance(0, isShown: panel.isShown)
                    ProfileBar(model: model)
                        .entrance(1, isShown: panel.isShown)
                    ForEach(playing) { app in
                        PlayingCard(app: app,
                                    meter: model.meter,
                                    output: output,
                                    volume: model.volume(of: app),
                                    isSilenced: model.isSilenced(app),
                                    isSolo: model.soloID == app.id,
                                    note: model.note(for: app),
                                    choice: model.output(of: app),
                                    isConnected: model.isOutputConnected(app),
                                    isOpen: openID == app.id,
                                    toggle: { toggle(app) },
                                    onVolume: { model.setVolume($0, of: app) },
                                    onEditingChanged: model.setEditing,
                                    onMute: { model.toggleMute(app) },
                                    onSolo: { model.toggleSolo(app) },
                                    onOutput: { select($0, for: app) })
                            .equatable()
                            .transition(.blurReplace)
                    }
                    .entrance(2, isShown: panel.isShown)
                    if !silent.isEmpty {
                        silentCard
                            .entrance(3, isShown: panel.isShown)
                    }
                    DuckingCard(model: model)
                        .entrance(4, isShown: panel.isShown)
                    SleepCard(timer: model.sleepTimer)
                        .entrance(5, isShown: panel.isShown)
                    SettingsCard(hotKeys: hotKeys, update: update)
                        .entrance(6, isShown: panel.isShown)
                    if model.apps.isEmpty {
                        notice { Text("Otwórz aplikację, a pojawi się tu jej suwak.").foregroundStyle(.secondary) }
                    }
                }
                .animation(reduceMotion ? nil : .spring(duration: 0.42, bounce: 0.18), value: playing.map(\.id))
                .animation(spring, value: update.announcedVersion)
                .animation(spring, value: update.isDownloading)
                .onGeometryChange(for: CGFloat.self, of: \.size.height) { contentHeight = $0 }
            }
            .scrollIndicators(.never)
            .scrollBounceBehavior(.basedOnSize)
            .frame(height: min(contentHeight, max(availableHeight - 90, 200)))
            footer
                .entrance(7, isShown: panel.isShown)
        }
        .padding(12)
        .frame(width: 340)
        .background(PanelBackground())
        .clipShape(.rect(cornerRadius: 20))
        .overlay(RoundedRectangle(cornerRadius: 20).strokeBorder(.primary.opacity(0.12)))
        .shadow(color: .black.opacity(0.25), radius: 12, y: 5)
        .panelTransition(isShown: panel.isShown)
        .padding(.horizontal, Self.margin)
        .padding(.top, 6)
        .frame(maxHeight: .infinity, alignment: .top)
    }

    private var silentCard: some View {
        VStack(spacing: 0) {
            ForEach(silent) { app in
                SilentRow(app: app,
                          output: output,
                          volume: model.volume(of: app),
                          isSilenced: model.isSilenced(app),
                          isSolo: model.soloID == app.id,
                          choice: model.output(of: app),
                          isConnected: model.isOutputConnected(app),
                          isOpen: openID == app.id,
                          toggle: { toggle(app) },
                          onVolume: { model.setVolume($0, of: app) },
                          onEditingChanged: model.setEditing,
                          onMute: { model.toggleMute(app) },
                          onSolo: { model.toggleSolo(app) },
                          onOutput: { select($0, for: app) })
                    .equatable()
            }
        }
        .padding(.vertical, 4)
        .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
    }

    private var footer: some View {
        HStack {
            if playing.isEmpty { Text("Nic teraz nie gra") }
            Spacer()
            Button("Zakończ") { NSApp.terminate(nil) }
                .buttonStyle(.press)
                .keyboardShortcut("q")
        }
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
        .padding(.horizontal, 6)
        .padding(.top, 2)
    }

    private var permissionNotice: some View {
        notice {
            Text("MixIt nie ma dostępu do dźwięku innych aplikacji, więc suwaki nie działają.")
            Button("Otwórz Ustawienia") { NSWorkspace.shared.open(Self.settings) }
        }
    }

    private var failureNotice: some View {
        notice { Text("Nie udało się zmienić dźwięku: \(failedNames). Przesuń suwak albo wybierz wyjście jeszcze raz.") }
    }

    private func notice(@ViewBuilder content: () -> some View) -> some View {
        VStack(alignment: .leading, spacing: 8, content: content)
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(12)
            .background(.primary.opacity(0.05), in: .rect(cornerRadius: 14))
    }

    private var failedNames: String {
        model.apps.filter { model.failedApps.contains($0.id) }.map(\.name).formatted(.list(type: .and))
    }

    private var spring: Animation {
        reduceMotion ? .easeInOut(duration: 0.2) : .spring(duration: 0.42, bounce: 0.22)
    }

    private func toggle(_ app: MixerApp) {
        withAnimation(spring) { openID = openID == app.id ? nil : app.id }
    }

    private func select(_ device: OutputDevice?, for app: MixerApp) {
        withAnimation(spring) { model.setOutput(device, of: app) }
    }
}

private struct PanelBackground: NSViewRepresentable {
    func makeNSView(context: Context) -> NSVisualEffectView {
        let view = NSVisualEffectView()
        view.material = .popover
        view.blendingMode = .behindWindow
        view.state = .active
        return view
    }

    func updateNSView(_ view: NSVisualEffectView, context: Context) {}
}
