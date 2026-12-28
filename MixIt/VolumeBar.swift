import SwiftUI

struct VolumeBar: View {
    let label: String
    @Binding var volume: Double
    var tint: Color?
    var height: CGFloat = 8
    var isBoostable = false
    var isSilenced = false
    var meter: LevelMeter?
    var appID = ""
    let onEditingChanged: (Bool) -> Void

    @State private var isDragging = false
    @State private var isBoosting = false
    @State private var isHovered = false
    @Environment(\.accessibilityReduceMotion) private var reduceMotion

    private static let gap: CGFloat = 3
    private static let notch: CGFloat = 1.5
    private static let step = 0.05

    private var activeTint: Color? {
        isSilenced ? nil : tint
    }

    private var maximum: Double {
        isBoostable ? MixerStore.maximumVolume : 1
    }

    private var thickness: CGFloat {
        isDragging || isHovered ? height + 3 : height
    }

    var body: some View {
        GeometryReader { geometry in
            let boost = isBoostable ? max(geometry.size.width * 0.2, 16) : 0
            let main = max(geometry.size.width - boost - (isBoostable ? Self.gap : 0), 1)
            HStack(spacing: Self.gap) {
                mainSegment(width: main)
                if isBoostable { boostSegment(width: boost) }
            }
            .frame(height: thickness)
            .frame(maxHeight: .infinity)
            .contentShape(.rect)
            .gesture(
                DragGesture(minimumDistance: 0)
                    .onChanged { drag in
                        if !isDragging {
                            isDragging = true
                            isBoosting = isBoostable && volume >= 1 && drag.startLocation.x > main - 10
                            onEditingChanged(true)
                        }
                        volume = value(at: drag.location.x, main: main, boost: boost)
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
        .sensoryFeedback(.alignment, trigger: volume) { _, volume in isBoostable && isDragging && volume == 1 }
        .accessibilityElement()
        .accessibilityLabel(label)
        .accessibilityValue("\(Int((volume * 100).rounded()))%\(isSilenced ? ", wyciszone" : "")")
        .accessibilityAdjustableAction { direction in
            let steps = (volume / Self.step).rounded() + (direction == .increment ? 1 : -1)
            volume = min(max(steps * Self.step, 0), maximum)
            onEditingChanged(false)
        }
    }

    private func mainSegment(width: CGFloat) -> some View {
        let filled = width * min(volume, 1)
        let shape = segment(trailing: isBoostable ? Self.notch : thickness / 2)
        return shape
            .fill(.primary.opacity(0.1))
            .overlay(alignment: .leading) {
                segment(trailing: min(max(width - filled, isBoostable ? Self.notch : thickness / 2), thickness / 2))
                    .fill(activeTint.map { AnyShapeStyle($0.gradient) } ?? AnyShapeStyle(.primary.opacity(0.32)))
                    .opacity(meter != nil && !isSilenced ? 0.5 : 1)
                    .frame(width: volume > 0 ? max(filled, thickness) : 0)
            }
            .overlay(alignment: .leading) {
                if let meter, let activeTint {
                    LevelFill(meter: meter, appID: appID, tint: activeTint, width: filled)
                }
            }
            .clipShape(shape)
            .frame(width: width)
    }

    private func boostSegment(width: CGFloat) -> some View {
        let shape = segment(leading: Self.notch)
        return shape
            .fill(.primary.opacity(0.1))
            .overlay(alignment: .leading) {
                LinearGradient(colors: isSilenced ? [.primary.opacity(0.32)] : [.orange, .red], startPoint: .leading, endPoint: .trailing)
                    .frame(width: width)
                    .mask(alignment: .leading) { Rectangle().frame(width: width * min(max(volume - 1, 0), 1)) }
            }
            .clipShape(shape)
            .frame(width: width)
            .help("Od 100% przeciągnij dalej, aby wzmocnić dźwięk do 200%")
    }

    private func segment(leading: CGFloat? = nil, trailing: CGFloat? = nil) -> UnevenRoundedRectangle {
        let leading = leading ?? thickness / 2, trailing = trailing ?? thickness / 2
        return UnevenRoundedRectangle(topLeadingRadius: leading,
                                      bottomLeadingRadius: leading,
                                      bottomTrailingRadius: trailing,
                                      topTrailingRadius: trailing)
    }

    private func value(at position: CGFloat, main: CGFloat, boost: CGFloat) -> Double {
        guard isBoosting, position > main else { return min(max(position / main, 0), 1) }
        let steps = ((position - main - Self.gap) / boost / Self.step).rounded()
        return min(max(1 + steps * Self.step, 1), maximum)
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
