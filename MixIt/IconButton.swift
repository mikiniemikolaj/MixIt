import SwiftUI

struct IconButton: View {
    let symbol: String
    let label: String
    var isOn = false
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            Image(systemName: symbol)
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(isOn ? AnyShapeStyle(.background) : AnyShapeStyle(.primary.opacity(0.75)))
                .frame(width: 26, height: 26)
                .background(.primary.opacity(isOn ? 0.85 : isHovered ? 0.18 : 0.1), in: .circle)
                .contentShape(.circle)
        }
        .buttonStyle(.press)
        .onHover { isHovered = $0 }
        .help(label)
        .accessibilityLabel(label)
        .accessibilityAddTraits(isOn ? .isSelected : [])
    }
}
