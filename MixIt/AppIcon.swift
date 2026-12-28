import SwiftUI

struct AppIcon: View {
    let app: MixerApp
    let side: CGFloat
    let output: OutputChoice?
    let isConnected: Bool

    var body: some View {
        Image(nsImage: app.artwork.icon)
            .resizable()
            .interpolation(.high)
            .frame(width: side, height: side)
            .overlay(alignment: .bottomTrailing) {
                if let output {
                    badge(output.symbol)
                        .transition(.scale.combined(with: .opacity))
                }
            }
            .accessibilityHidden(true)
    }

    private func badge(_ symbol: String) -> some View {
        Image(systemName: symbol)
            .resizable()
            .scaledToFit()
            .fontWeight(.bold)
            .foregroundStyle(.white)
            .padding(side * 0.09)
            .frame(width: side * 0.45, height: side * 0.45)
            .background(isConnected ? Color.blue : .gray, in: .circle)
            .shadow(color: .black.opacity(0.35), radius: 1.5, y: 0.5)
            .offset(x: side * 0.1, y: side * 0.08)
    }
}
