import AppKit

@MainActor
final class LevelMeter {
    private var levels: [String: Double] = [:]
    private let views = NSHashTable<LevelView>.weakObjects()
    private var timer: Timer?
    private var read: (() -> [String: Float])?
    private var isActive = false

    private static let interval = 1.0 / 30
    private static let floor = 50.0
    private static let decay = 0.06

    func add(_ view: LevelView) {
        views.add(view)
        view.setLevel(levels[view.appID] ?? 0, over: 0)
    }

    func remove(_ view: LevelView) {
        views.remove(view)
    }

    func start(reading read: @escaping () -> [String: Float]) {
        self.read = read
    }

    func setActive(_ isActive: Bool) {
        self.isActive = isActive
        if isActive { resume() }
    }

    private func resume() {
        guard timer == nil, read != nil else { return }
        let timer = Timer(timeInterval: Self.interval, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        timer.tolerance = Self.interval / 10
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    private func pause() {
        timer?.invalidate()
        timer = nil
    }

    func stop() {
        pause()
        isActive = false
        read = nil
        levels = [:]
        show()
    }

    private func update() {
        guard let read else { return }
        let next = read().reduce(into: [String: Double]()) { result, peak in
            result[peak.key] = max(Self.level(of: peak.value), (levels[peak.key] ?? 0) - Self.decay)
        }
        if next != levels {
            levels = next
            show()
        }
        if !isActive, next.values.allSatisfy({ $0 == 0 }) { pause() }
    }

    private func show() {
        for view in views.allObjects { view.setLevel(levels[view.appID] ?? 0, over: Self.interval) }
    }

    static func level(of peak: Float) -> Double {
        guard peak > 0 else { return 0 }
        return min(max((20 * log10(Double(peak)) + floor) / floor, 0), 1)
    }
}
