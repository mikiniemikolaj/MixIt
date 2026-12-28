import Combine
import Foundation

@MainActor
final class LevelMeter: ObservableObject {
    @Published private(set) var levels: [String: Double] = [:]

    private var timer: Timer?
    private var read: (() -> [String: Float])?

    private static let floor = 50.0
    private static let decay = 0.06

    func start(reading read: @escaping () -> [String: Float]) {
        self.read = read
        guard timer == nil else { return }
        let timer = Timer(timeInterval: 1 / 30, repeats: true) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }

    func stop() {
        timer?.invalidate()
        timer = nil
        read = nil
        levels = [:]
    }

    private func update() {
        guard let read else { return }
        let next = read().reduce(into: [String: Double]()) { result, peak in
            result[peak.key] = max(Self.level(of: peak.value), (levels[peak.key] ?? 0) - Self.decay)
        }
        if next != levels { levels = next }
    }

    static func level(of peak: Float) -> Double {
        guard peak > 0 else { return 0 }
        return min(max((20 * log10(Double(peak)) + floor) / floor, 0), 1)
    }
}
