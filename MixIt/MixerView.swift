import SwiftUI

struct MixerView: View {
    @ObservedObject var model: MixerModel
    @State private var listHeight: CGFloat = 0

    private static let maxListHeight: CGFloat = 420
    private static let settings = URL(string: "x-apple.systempreferences:com.apple.preference.security?Privacy_AudioCapture")!

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            Text("Głośność aplikacji")
                .font(.headline)
            if model.isDenied { permissionNotice }
            if model.apps.isEmpty {
                Text("Nie ma teraz uruchomionych aplikacji.")
                    .foregroundStyle(.secondary)
            } else {
                list
            }
            Divider()
            Button("Zakończ MixIt") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q")
        }
        .padding(14)
        .frame(width: 320)
        .onAppear { model.refresh() }
    }

    private var list: some View {
        ScrollView {
            VStack(spacing: 0) {
                ForEach(model.apps) { app in
                    AppRow(app: app,
                           hasFailed: model.failedApps.contains(app.id),
                           volume: Binding(get: { model.volume(of: app) },
                                           set: { model.setVolume($0, of: app) }),
                           onFinish: model.finishEditing)
                }
            }
            .background {
                GeometryReader { proxy in
                    Color.clear
                        .onAppear { listHeight = proxy.size.height }
                        .onChange(of: proxy.size.height) { _, height in listHeight = height }
                }
            }
        }
        .frame(height: min(listHeight, Self.maxListHeight))
    }

    private var permissionNotice: some View {
        VStack(alignment: .leading, spacing: 6) {
            Text("MixIt nie ma zgody na dostęp do dźwięku innych aplikacji, więc suwaki nie działają.")
                .font(.callout)
                .fixedSize(horizontal: false, vertical: true)
            Button("Otwórz Ustawienia") {
                NSWorkspace.shared.open(Self.settings)
            }
        }
    }
}
