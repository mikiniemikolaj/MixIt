import AppKit
import SwiftUI

struct LevelFill: NSViewRepresentable {
    let meter: LevelMeter
    let appID: String
    let tint: Color
    let width: CGFloat

    func makeNSView(context: Context) -> LevelView {
        LevelView()
    }

    func updateNSView(_ view: LevelView, context: Context) {
        view.show(appID, from: meter, tint: tint.resolve(in: context.environment), width: width)
    }

    static func dismantleNSView(_ view: LevelView, coordinator: ()) {
        view.stop()
    }
}

final class LevelView: NSView {
    private static let glow: Float = 0.08

    private let bar = CALayer()
    private weak var meter: LevelMeter?
    private(set) var appID = ""
    private var tint: Color.Resolved?
    private var fullWidth: CGFloat = 0
    private var level = 0.0

    init() {
        super.init(frame: .zero)
        wantsLayer = true
        bar.anchorPoint = .zero
        layer?.addSublayer(bar)
        setAccessibilityElement(false)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) { nil }

    override func hitTest(_ point: NSPoint) -> NSView? { nil }

    override func layout() {
        super.layout()
        place()
    }

    func show(_ appID: String, from meter: LevelMeter, tint: Color.Resolved, width: CGFloat) {
        if self.tint != tint {
            self.tint = tint
            bar.backgroundColor = CGColor(srgbRed: Self.brighter(tint.red),
                                          green: Self.brighter(tint.green),
                                          blue: Self.brighter(tint.blue),
                                          alpha: CGFloat(tint.opacity))
        }
        if self.meter !== meter || self.appID != appID {
            stop()
            self.meter = meter
            self.appID = appID
            meter.add(self)
        }
        if fullWidth != width {
            fullWidth = width
            place()
        }
    }

    func stop() {
        meter?.remove(self)
        meter = nil
    }

    func setLevel(_ level: Double, over duration: TimeInterval) {
        guard level != self.level else { return }
        self.level = level
        let old = bar.presentation() ?? bar
        let bounds = old.bounds, radius = old.cornerRadius
        place()
        bar.add(Self.glide("bounds", from: bounds, over: duration), forKey: "bounds")
        bar.add(Self.glide("cornerRadius", from: radius, over: duration), forKey: "cornerRadius")
    }

    private func place() {
        let size = CGSize(width: fullWidth * level, height: bounds.height)
        CATransaction.begin()
        CATransaction.setDisableActions(true)
        bar.bounds = CGRect(origin: .zero, size: size)
        bar.cornerRadius = min(size.width, size.height) / 2
        CATransaction.commit()
    }

    private static func glide(_ keyPath: String, from value: Any, over duration: TimeInterval) -> CABasicAnimation {
        let animation = CABasicAnimation(keyPath: keyPath)
        animation.fromValue = value
        animation.duration = duration
        animation.timingFunction = CAMediaTimingFunction(name: .linear)
        return animation
    }

    private static func brighter(_ component: Float) -> CGFloat {
        CGFloat(min(component + glow, 1))
    }
}
