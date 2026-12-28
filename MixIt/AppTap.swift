import Foundation

final class AppTap {
    let source: AudioRoute.Source

    private let route: AudioRoute
    private let queue = DispatchQueue(label: "pl.michal.MixIt.tap", qos: .userInitiated)
    private let onFailure: (AppTap) -> Void
    private var isPlaying: Bool?
    private var replaced: [AppTap] = []

    private static let fade: useconds_t = 40_000
    private static let idleTime = 3.0

    init(_ source: AudioRoute.Source, replacing previous: AppTap?, onFailure: @escaping (AppTap) -> Void) {
        self.source = source
        self.onFailure = onFailure
        route = AudioRoute(source)
        if let previous { replaced = [previous] + previous.replaced }
    }

    deinit {
        queue.async { [route] in withExtendedLifetime(route) {} }
    }

    func setVolume(_ volume: Double) {
        route.state.pointee.volume = Float(volume * volume)
        replaced.forEach { $0.setVolume(volume) }
    }

    func takePeak() -> Float {
        let peak = route.state.pointee.peak
        route.state.pointee.peak = 0
        return peak
    }

    func setPlaying(_ isPlaying: Bool) {
        guard isPlaying != self.isPlaying else { return }
        self.isPlaying = isPlaying
        queue.async { [route, source, replaced, weak self] in
            let isReady = Self.prepare(route, source, isPlaying: isPlaying, replacing: replaced)
            if isReady, !source.isMonitor, !replaced.isEmpty {
                replaced.forEach { $0.route.state.pointee.isRetired = true }
                usleep(Self.fade)
            }
            DispatchQueue.main.async {
                guard let self else { return }
                if isReady {
                    self.replaced.removeAll { tap in replaced.contains { $0 === tap } }
                } else {
                    self.onFailure(self)
                }
            }
        }
        guard !isPlaying else { return }
        queue.asyncAfter(deadline: .now() + Self.idleTime) { [weak route] in
            if let route, !route.isNeeded { route.stop() }
        }
    }

    private static func prepare(_ route: AudioRoute, _ source: AudioRoute.Source, isPlaying: Bool, replacing replaced: [AppTap]) -> Bool {
        route.isNeeded = isPlaying
        guard route.capture() else { return false }
        if !source.isMonitor, let previous = replaced.first, previous.source.isMonitor {
            previous.route.state.pointee.isAudible = true
        }
        guard route.build() else { return false }
        if replaced.isEmpty { route.state.pointee.isAudible = !source.isMonitor }
        guard !isPlaying || (route.start() && route.waitUntilLive()) else { return false }
        route.state.pointee.isAudible = !source.isMonitor
        return true
    }
}
