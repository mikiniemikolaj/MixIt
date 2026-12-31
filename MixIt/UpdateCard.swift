import SwiftUI

struct UpdateCard: View {
    @ObservedObject var update: AppUpdate
    let version: AppVersion

    private static let warm = Color(red: 1, green: 0.55, blue: 0.36)
    private static let cool = Color(red: 0.67, green: 0.42, blue: 1)

    var body: some View {
        VStack(alignment: .leading, spacing: 10) {
            header
            if update.isDownloading {
                steps.transition(.opacity)
            }
        }
        .padding(12)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background { backdrop }
        .background(.primary.opacity(0.05))
        .clipShape(.rect(cornerRadius: 14))
        .overlay(RoundedRectangle(cornerRadius: 14).strokeBorder(Self.cool.opacity(0.3)))
    }

    private var header: some View {
        HStack(spacing: 10) {
            Image(nsImage: NSApp.applicationIconImage)
                .resizable()
                .interpolation(.high)
                .frame(width: 40, height: 40)
                .accessibilityHidden(true)
            VStack(alignment: .leading, spacing: 1) {
                Text("Nowa wersja")
                    .font(.system(size: 14, weight: .semibold))
                Text(update.version.map { "\($0.name) → \(version.name)" } ?? version.name)
                    .font(.system(size: 11, weight: .medium))
                    .monospacedDigit()
                    .foregroundStyle(.secondary)
                    .accessibilityLabel("Wersja \(version.name)")
            }
            .lineLimit(1)
            Spacer(minLength: 4)
            if !update.isDownloading {
                UpdateButton(title: "Pobierz", colors: [Self.warm, Self.cool], action: update.download)
                    .transition(.opacity)
            }
            Button(action: update.hide) {
                Image(systemName: "xmark")
                    .font(.system(size: 9, weight: .bold))
                    .foregroundStyle(.secondary)
                    .frame(width: 18, height: 28)
                    .contentShape(.rect)
            }
            .buttonStyle(.press)
            .help("Ukryj tę wersję")
            .accessibilityLabel("Ukryj tę wersję")
        }
    }

    private var steps: some View {
        HStack(spacing: 10) {
            Text("Pobieram w przeglądarce. Zakończ MixIt i przeciągnij nową wersję do Aplikacji.")
                .font(.system(size: 12))
                .foregroundStyle(.secondary)
                .fixedSize(horizontal: false, vertical: true)
                .frame(maxWidth: .infinity, alignment: .leading)
            UpdateButton(title: "Zakończ MixIt", colors: [Self.warm, Self.cool]) { NSApp.terminate(nil) }
        }
    }

    private var backdrop: some View {
        GeometryReader { geometry in
            ZStack {
                RadialGradient(colors: [Self.warm.opacity(0.4), Self.warm.opacity(0)],
                               center: UnitPoint(x: 0.05, y: 0),
                               startRadius: 0,
                               endRadius: geometry.size.width * 0.7)
                RadialGradient(colors: [Self.cool.opacity(0.42), Self.cool.opacity(0.06)],
                               center: UnitPoint(x: 1, y: 1),
                               startRadius: 0,
                               endRadius: geometry.size.width)
            }
        }
        .allowsHitTesting(false)
        .accessibilityHidden(true)
    }
}

private struct UpdateButton: View {
    let title: String
    let colors: [Color]
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(.white)
                .padding(.horizontal, 13)
                .frame(height: 28)
                .background(LinearGradient(colors: colors, startPoint: .leading, endPoint: .trailing), in: .capsule)
                .overlay(Capsule().fill(.white.opacity(isHovered ? 0.14 : 0)))
                .contentShape(.capsule)
        }
        .buttonStyle(.press)
        .fixedSize()
        .onHover { hovering in withAnimation(.easeOut(duration: 0.15)) { isHovered = hovering } }
    }
}
