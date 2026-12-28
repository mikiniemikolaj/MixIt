import SwiftUI

@main
struct MixItApp: App {
    @StateObject private var model = MixerModel()

    var body: some Scene {
        MenuBarExtra("MixIt", systemImage: "slider.vertical.3") {
            MixerView(model: model)
        }
        .menuBarExtraStyle(.window)
    }
}
