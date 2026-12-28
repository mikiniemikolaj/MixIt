import SwiftUI

struct VolumeBar: View {
    let label: String
    @Binding var volume: Double
    var tint: Color?
    var height: CGFloat = 8
    var isSilenced = false
    var meter: LevelMeter?
    var appID = ""
    let onEditingChanged: (Bool) -> Void

    @State private var isDragging = false
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private var activeTint: Color? {
        isSilenced ? nil : tint
    }

    private var thickness: CGFloat {
        isDragging || isHovered ? height + 3 : height
    }

    var body: some View {
        GeometryReader { geometry in
            Capsule()
                .fill(.primary.opacity(0.1))
                .overlay(alignment: .leading) {
                    Capsule()
                        .fill(activeTint.map { AnyShapeStyle($0.gradient) } ?? AnyShapeStyle(.primary.opacity(0.32)))
                        .opacity(meter != nil && !isSilenced ? 0.5 : 1)
                        .frame(width: volume > 0 ? max(geometry.size.width * volume, thickness) : 0)
                }
                .overlay(alignment: .leading) {
                    if let meter, let activeTint {
                        LevelFill(meter: meter, appID: appID, tint: activeTint, width: geometry.size.width * volume)
                    }
                }
                .clipShape(.capsule)
                .frame(height: thickness)
                .frame(maxHeight: .infinity)
                .contentShape(.rect)
                .gesture(
                    DragGesture(minimumDistance: 0)
                        .onChanged { value in
                            if !isDragging {
                                isDragging = true
                                onEditingChanged(true)
                            }
                            guard geometry.size.width > 0 else { return }
                            volume = min(max(value.location.x / geometry.size.width, 0), 1)
                        }
                        .onEnded { _ in
                            isDragging = false
                            onEditingChanged(false)
                        }
                )
        }
        .frame(height: height + 12)
        .onHover { isHovered = $0 }
        .animation(reduceMotion ? nil : .spring(duration: 0.25, bounce: 0.2), value: thickness)
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((volume * 100).rounded()))%\(isSilenced ? ", wyciszone" : "")")
        .accessibilityAdjustableAction { direction in
            volume = min(max(volume + (direction == .increment ? 0.05 : -0.05), 0), 1)
            onEditingChanged(false)
        }
    }
}

private struct LevelFill: View {
    @ObservedObject var meter: LevelMeter
    let appID: String
    let tint: Color
    let width: CGFloat

    var body: some View {
        Capsule()
            .fill(tint)
            .brightness(0.08)
            .frame(width: width * (meter.levels[appID] ?? 0))
            .animation(.linear(duration: 1 / 30), value: meter.levels[appID])
            .allowsHitTesting(false)
            .accessibilityHidden(true)
    }
}
