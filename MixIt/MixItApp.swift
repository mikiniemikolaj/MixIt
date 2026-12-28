import SwiftUI

@main
struct MixItApp: App {
    var body: some Scene {
        MenuBarExtra("MixIt", systemImage: "slider.vertical.3") {
            MixerView()
        }
        .menuBarExtraStyle(.window)
    }
}
