import SwiftUI

struct DeviceRow: View {
    let symbol: String
    let name: String
    var detail = ""
    var tint = Color.blue
    let isSelected: Bool
    let action: () -> Void
    @State private var isHovered = false

    var body: some View {
        Button(action: action) {
            HStack(spacing: 8) {
                Image(systemName: symbol)
                    .frame(width: 18)
                Text(name)
                    .lineLimit(1)
                    .layoutPriority(1)
                Spacer(minLength: 0)
                Text(detail)
                    .lineLimit(1)
                    .truncationMode(.middle)
                    .opacity(0.65)
                if isSelected {
                    Image(systemName: "checkmark")
                        .font(.system(size: 10, weight: .bold))
                }
            }
            .font(.system(size: 12, weight: .medium))
            .foregroundStyle(isSelected ? AnyShapeStyle(.white) : AnyShapeStyle(.primary))
            .padding(.horizontal, 9)
            .frame(height: 30)
            .background(isSelected ? AnyShapeStyle(tint) : AnyShapeStyle(.primary.opacity(isHovered ? 0.14 : 0.07)), in: .rect(cornerRadius: 9))
            .contentShape(.rect)
        }
        .buttonStyle(.press)
        .onHover { isHovered = $0 }
        .accessibilityAddTraits(isSelected ? .isSelected : [])
    }
}
