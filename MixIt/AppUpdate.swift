import AppKit
import Combine

@MainActor
final class AppUpdate: ObservableObject {
    @Published private(set) var newVersion: AppVersion?
    @Published private(set) var isDownloading = false
    @Published private var hiddenName: String?
    @Published var isOn: Bool {
        didSet {
            guard isOn != oldValue else { return }
            defaults.set(isOn, forKey: Self.key)
            isOn ? start() : stop()
        }
    }

    let version: AppVersion?
    private let page: ReleasePage
    private let defaults: UserDefaults
    private var schedule: NSBackgroundActivityScheduler?
    private var checkedAt = Date.distantPast
    private var isChecking = false

    private static let key = "checksForUpdates"
    private static let hiddenKey = "hiddenUpdate"
    private static let interval = 6 * 3600.0
    private static let tolerance = 3600.0
    private static let freshness = 3600.0

    init(version: AppVersion? = .current, page: ReleasePage = .mixIt, defaults: UserDefaults = .standard) {
        self.version = version
        self.page = page
        self.defaults = defaults
        isOn = defaults.object(forKey: Self.key) as? Bool ?? true
        hiddenName = defaults.string(forKey: Self.hiddenKey)
    }

    var announcedVersion: AppVersion? {
        Self.announced(newVersion, hiddenName)
    }

    var announcement: AnyPublisher<AppVersion?, Never> {
        $newVersion.combineLatest($hiddenName).map(Self.announced).removeDuplicates().eraseToAnyPublisher()
    }

    private nonisolated static func announced(_ version: AppVersion?, _ hiddenName: String?) -> AppVersion? {
        version?.name == hiddenName ? nil : version
    }

    func start() {
        guard isOn, schedule == nil else { return }
        let schedule = NSBackgroundActivityScheduler(identifier: "pl.michal.MixIt.updates")
        schedule.repeats = true
        schedule.interval = Self.interval
        schedule.tolerance = Self.tolerance
        schedule.qualityOfService = .background
        schedule.schedule { [weak self] completion in
            Task { @MainActor in
                await self?.check()
                completion(.finished)
            }
        }
        self.schedule = schedule
        Task { await check() }
    }

    func refresh() {
        guard Date().timeIntervalSince(checkedAt) > Self.freshness else { return }
        Task { await check() }
    }

    func check() async {
        guard isOn, !isChecking else { return }
        isChecking = true
        defer { isChecking = false }
        guard let version, let newest = await page.newestVersion(), isOn else { return }
        checkedAt = Date()
        let newVersion = newest > version ? newest : nil
        guard newVersion != self.newVersion else { return }
        isDownloading = false
        self.newVersion = newVersion
    }

    func download() {
        guard NSWorkspace.shared.open(page.file) else { return }
        setHidden(nil)
        isDownloading = true
    }

    func hide() {
        setHidden(newVersion?.name)
        isDownloading = false
    }

    private func setHidden(_ name: String?) {
        hiddenName = name
        defaults.set(name, forKey: Self.hiddenKey)
    }

    private func stop() {
        schedule?.invalidate()
        schedule = nil
        checkedAt = .distantPast
        newVersion = nil
        isDownloading = false
    }
}
