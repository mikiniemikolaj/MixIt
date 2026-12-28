import AppKit
import Combine

@MainActor
final class SleepTimer: ObservableObject {
    enum Fade: String, CaseIterable, Identifiable {
        case short, medium, full

        var id: Self { self }

        var name: String {
            switch self {
            case .short: "5 min"
            case .medium: "15 min"
            case .full: "cały czas"
            }
        }

        func length(in total: TimeInterval) -> TimeInterval {
            switch self {
            case .short: min(5 * 60, total)
            case .medium: min(15 * 60, total)
            case .full: total
            }
        }
    }

    struct Schedule: Equatable {
        let start: Date
        var end: Date
        var fade: Fade

        private static let steps = 600.0

        var fadeStart: Date {
            end.addingTimeInterval(-fadeLength)
        }

        func level(at date: Date) -> Double {
            min(max(end.timeIntervalSince(date) / fadeLength, 0), 1)
        }

        func nextStep(after date: Date) -> TimeInterval {
            let step = max(fadeStart.timeIntervalSince(date), fadeLength / Self.steps)
            return min(step, max(end.timeIntervalSince(date), 0))
        }

        private var fadeLength: TimeInterval {
            max(fade.length(in: end.timeIntervalSince(start)), 1)
        }
    }

    @Published private(set) var schedule: Schedule? {
        didSet {
            guard isRunning != (activity != nil) else { return }
            if let activity { ProcessInfo.processInfo.endActivity(activity) }
            activity = isRunning ? ProcessInfo.processInfo.beginActivity(options: .userInitiatedAllowingIdleSystemSleep,
                                                                         reason: "Wyłącznik czasowy") : nil
        }
    }
    @Published var fade = UserDefaults.standard.string(forKey: fadeKey).flatMap(Fade.init) ?? .medium {
        didSet {
            UserDefaults.standard.set(fade.rawValue, forKey: Self.fadeKey)
            schedule?.fade = fade
            update()
        }
    }

    private(set) var level = 1.0
    var isRunning: Bool { schedule != nil }
    var onChange: (() -> Void)?
    var onFinish: (() -> Void)?

    private var timer: Timer?
    private var activity: NSObjectProtocol?
    private var wakeObserver: Any?

    private static let fadeKey = "sleepFade"
    private static let glideInterval = 0.05
    private static let glideStep = 0.02
    private static let tolerance = 60.0

    init() {
        wakeObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.didWakeNotification,
                                                                         object: nil,
                                                                         queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
    }

    func start(minutes: Double) {
        let now = Date()
        schedule = Schedule(start: now, end: now.addingTimeInterval(minutes * 60), fade: fade)
        onChange?()
        update()
    }

    func extend(minutes: Double) {
        schedule?.end.addTimeInterval(minutes * 60)
        update()
    }

    func cancel() {
        schedule = nil
        onChange?()
        update()
    }

    private func update() {
        timer?.invalidate()
        timer = nil
        let now = Date()
        if let schedule, now >= schedule.end {
            finish(isOverdue: now.timeIntervalSince(schedule.end) > Self.tolerance)
            return
        }
        let target = schedule?.level(at: now) ?? 1
        let change = target - level
        let next = abs(change) > Self.glideStep ? level + copysign(Self.glideStep, change) : target
        if next != level {
            level = next
            onChange?()
        }
        if level != target {
            wait(Self.glideInterval)
        } else if let schedule {
            wait(schedule.nextStep(after: now))
        }
    }

    private func finish(isOverdue: Bool) {
        if !isOverdue { onFinish?() }
        schedule = nil
        level = 1
        onChange?()
    }

    private func wait(_ interval: TimeInterval) {
        let timer = Timer(timeInterval: interval, repeats: false) { [weak self] _ in
            MainActor.assumeIsolated { self?.update() }
        }
        RunLoop.main.add(timer, forMode: .common)
        self.timer = timer
    }
}
