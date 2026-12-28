import SwiftUI

struct MixerView: View {
    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("MixIt")
                .font(.headline)
            Divider()
            Button("Zakończ MixIt") {
                NSApplication.shared.terminate(nil)
            }
            .buttonStyle(.plain)
            .keyboardShortcut("q")
        }
        .padding(14)
        .frame(width: 320)
    }
}
