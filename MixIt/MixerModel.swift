import AppKit
import Combine
import CoreAudio

struct MixerApp: Identifiable, Equatable {
    let id: String
    let name: String
    let artwork: AppArtwork
    let processes: [AudioObjectID]
    let isPlaying: Bool
    let ownOutputUID: String?

    static func == (left: MixerApp, right: MixerApp) -> Bool {
        left.id == right.id && left.name == right.name && left.processes == right.processes
            && left.isPlaying == right.isPlaying && left.ownOutputUID == right.ownOutputUID
    }
}

@MainActor
final class MixerModel: ObservableObject {
    @Published private(set) var apps: [MixerApp] = []
    @Published private(set) var volumes: [String: Double] = [:]
    @Published private(set) var muted: Set<String> = []
    @Published private(set) var outputs: [String: OutputChoice] = [:]
    @Published private(set) var profiles: [Profile] = []
    @Published var ducking = Ducking() {
        didSet {
            guard ducking != oldValue else { return }
            store.ducking = ducking
            isEditing ? updateTaps() : update()
        }
    }
    @Published private(set) var isDucking = false
    @Published private(set) var soloID: String?
    @Published private(set) var isDenied = false
    @Published private(set) var failedApps: Set<String> = []

    let meter = LevelMeter()
    let sleepTimer = SleepTimer()
    @Published private(set) var isFading = false
    @Published private var asleep: Set<String> = []
    private let store = MixerStore()
    private var taps: [String: AppTap] = [:]
    private var systemListeners: [AudioListener] = []
    private var processListeners: [AudioObjectID: [AudioListener]] = [:]
    private var audioProcesses: [AudioObjectID: AudioProcess] = [:]
    private var owners: [AudioObjectID: String] = [:]
    private var changedProcesses: Set<AudioObjectID> = []
    private var defaultOutput: (id: AudioObjectID, uid: String)?
    private var workspaceObserver: NSKeyValueObservation?
    private var screenObserver: Any?
    private var artworks: [String: AppArtwork] = [:]
    private var running: [RunningApp] = []
    private var processes: [String: [AudioProcess]] = [:]
    private var ownOutputUIDs: [String: String] = [:]
    @Published private var connectedUIDs: Set<String> = []
    private var failures: Set<AudioRoute.Source> = []
    private var isRequesting = false
    private var isEditing = false
    private var isMetering = false
    private var playing: Set<String> = []
    private var lastPlayed: [String: Date] = [:]
    private var asleepSince = Date.distantPast

    private static let nightLength = 4 * 3600.0
    private static let autoplayGap = 5 * 60.0
    private static let handsOnTime = 5.0

    init() {
        volumes = store.volumes
        muted = store.muted
        outputs = store.outputs
        profiles = store.profiles
        ducking = store.ducking
        systemListeners.append(AudioListener(kAudioHardwarePropertyProcessObjectList, of: AudioObject.system) { [weak self] in
            self?.refresh()
        })
        systemListeners.append(AudioListener(kAudioHardwarePropertyDefaultOutputDevice, of: AudioObject.system) { [weak self] in
            self?.refreshDefaultOutput()
            self?.refreshAll()
        })
        systemListeners.append(AudioListener(kAudioHardwarePropertyServiceRestarted, of: AudioObject.system) { [weak self] in
            self?.forgetProcesses()
            self?.refreshDevices()
            self?.refreshDefaultOutput()
            self?.refresh()
        })
        systemListeners.append(AudioListener(kAudioHardwarePropertyDevices, of: AudioObject.system) { [weak self] in
            if self?.refreshDevices() == true { self?.refreshAll() }
        })
        workspaceObserver = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refresh() }
        }
        screenObserver = NSWorkspace.shared.notificationCenter.addObserver(forName: NSWorkspace.screensDidWakeNotification,
                                                                           object: nil,
                                                                           queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.wakeUp() }
        }
        sleepTimer.onChange = { [weak self] in self?.fade() }
        sleepTimer.onFinish = { [weak self] in self?.fallAsleep() }
        refreshDevices()
        refreshDefaultOutput()
        refresh()
    }

    func volume(of app: MixerApp) -> Double {
        volumes[app.id] ?? 1
    }

    func isSilenced(_ app: MixerApp) -> Bool {
        isSilenced(app.id) || (app.isPlaying && asleep.contains(app.id))
    }

    func note(for app: MixerApp) -> String? {
        if asleep.contains(app.id) { return "Uśpione przez wyłącznik" }
        if isSilenced(app) { return "Wyciszone" }
        if isDucking, ducking.level(for: app.id) < 1 { return "Ściszone automatycznie" }
        return isFading ? "Ściszane przed snem" : nil
    }

    func output(of app: MixerApp) -> OutputChoice? {
        outputs[app.id]
    }

    var routedUIDs: Set<String> {
        Set(apps.compactMap { outputs[$0.id]?.uid })
    }

    func isOutputConnected(_ app: MixerApp) -> Bool {
        chosenUID(for: app.id) != nil
    }

    func setOutput(_ device: OutputDevice?, of app: MixerApp) {
        outputs[app.id] = device.map(OutputChoice.init)
        store.outputs = outputs
        retry(app)
        update()
    }

    func toggleMute(_ app: MixerApp) {
        retry(app)
        if isSilenced(app) {
            unsilence(app)
        } else {
            muted.insert(app.id)
            if soloID == app.id { soloID = nil }
        }
        store.muted = muted
        update()
    }

    func toggleSolo(_ app: MixerApp) {
        retryAll()
        soloID = soloID == app.id ? nil : app.id
        if soloID != nil {
            muted.remove(app.id)
            asleep.remove(app.id)
        }
        store.muted = muted
        update()
    }

    func setVolume(_ volume: Double, of app: MixerApp) {
        if isSilenced(app.id) || asleep.contains(app.id) {
            unsilence(app)
            updateTaps()
        }
        volumes[app.id] = min(max(volume, 0), MixerStore.maximumVolume)
        retry(app)
        if let tap = taps[app.id], !tap.source.isMonitor {
            tap.setVolume(outputVolume(of: app.id))
        } else {
            updateTaps()
        }
    }

    func isActive(_ profile: Profile) -> Bool {
        soloID == nil && muted == profile.muted && MixerStore.adjusted(volumes) == profile.volumes
            && (profile.outputs == nil || profile.outputs == MixerStore.permanent(outputs))
    }

    func apply(_ profile: Profile) {
        volumes = profile.volumes
        muted = profile.muted
        outputs = profile.outputs ?? outputs
        soloID = nil
        asleep = []
        retryAll()
        store.volumes = volumes
        store.muted = muted
        store.outputs = outputs
        update()
    }

    func addProfile(named name: String) {
        profiles.append(Profile(name: name,
                                volumes: MixerStore.adjusted(volumes),
                                muted: muted,
                                outputs: MixerStore.permanent(outputs)))
        store.profiles = profiles
    }

    func update(_ profile: Profile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index].volumes = MixerStore.adjusted(volumes)
        profiles[index].muted = muted
        profiles[index].outputs = MixerStore.permanent(outputs)
        store.profiles = profiles
    }

    func renameProfile(_ id: UUID, to name: String) {
        guard let index = profiles.firstIndex(where: { $0.id == id }) else { return }
        profiles[index].name = name
        store.profiles = profiles
    }

    func delete(_ profile: Profile) {
        profiles.removeAll { $0.id == profile.id }
        store.profiles = profiles
    }

    func setMetering(_ isMetering: Bool) {
        guard isMetering != self.isMetering else { return }
        self.isMetering = isMetering
        if isMetering {
            meter.start { [weak self] in self?.taps.mapValues { $0.takePeak() } ?? [:] }
        } else {
            meter.stop()
        }
        updateTaps()
    }

    func setEditing(_ isEditing: Bool) {
        self.isEditing = isEditing
        guard !isEditing else { return }
        store.volumes = volumes
        store.muted = muted
        refresh()
    }

    func refresh() {
        guard !isEditing else { return }
        running = RunningApp.all()
        let ids = Set(AudioProcess.ids())
        for id in audioProcesses.keys where !ids.contains(id) {
            audioProcesses[id] = nil
            processListeners[id] = nil
        }
        for id in ids where audioProcesses[id] == nil { audioProcesses[id] = observedProcess(id) }
        owners = audioProcesses.compactMapValues { $0.owner(among: running)?.id }
        refreshChangedProcesses()
    }

    func recheck() {
        let processes = Array(audioProcesses.values)
        DispatchQueue.global(qos: .userInitiated).async { [weak self] in
            let fresh = processes.map { $0.refreshed() }
            DispatchQueue.main.async {
                guard let self else { return }
                for process in fresh where self.audioProcesses[process.id]?.isInSameState(as: process) == false {
                    self.processChanged(process.id)
                }
            }
        }
    }

    private func refreshAll() {
        changedProcesses.formUnion(audioProcesses.keys)
        refresh()
    }

    private func forgetProcesses() {
        audioProcesses = [:]
        processListeners = [:]
    }

    private func refreshChangedProcesses() {
        guard !isEditing else { return }
        for id in changedProcesses { audioProcesses[id]?.refresh() }
        changedProcesses = []
        processes = [:]
        for process in audioProcesses.values.sorted(by: { $0.id < $1.id }) {
            guard let owner = owners[process.id] else { continue }
            processes[owner, default: []].append(process)
        }
        update()
    }

    private func processChanged(_ id: AudioObjectID) {
        if changedProcesses.isEmpty {
            DispatchQueue.main.async { [weak self] in self?.refreshChangedProcesses() }
        }
        changedProcesses.insert(id)
    }

    private func observedProcess(_ id: AudioObjectID) -> AudioProcess? {
        guard let process = AudioProcess(id: id) else { return nil }
        processListeners[id] = [(kAudioProcessPropertyIsRunningOutput, kAudioObjectPropertyScopeGlobal),
                                (kAudioProcessPropertyIsRunningInput, kAudioObjectPropertyScopeGlobal),
                                (kAudioProcessPropertyDevices, kAudioObjectPropertyScopeOutput)].map { selector, scope in
            AudioListener(selector, of: id, scope: scope) { [weak self] in self?.processChanged(id) }
        }
        return process.refreshed()
    }

    private func refreshDefaultOutput() {
        defaultOutput = AudioObject.defaultOutput().flatMap { id in AudioObject.uid(of: id).map { (id, $0) } }
    }

    private func update() {
        track(playing: Set(processes.filter { $0.value.contains(where: \.isPlaying) }.keys))
        let isDucking = ducking.isTriggered(playing: playing,
                                            recording: Set(processes.filter { $0.value.contains(where: \.isRecording) }.keys))
        if self.isDucking != isDucking { self.isDucking = isDucking }

        var seen: Set<String> = []
        var apps: [MixerApp] = []
        for runningApp in running {
            let id = runningApp.id, app = runningApp.app
            let processes = processes[id] ?? []
            let isPlaying = playing.contains(id)
            let isAdjusted = ((volumes[id] ?? 1) != 1 || muted.contains(id) || outputs[id] != nil || asleep.contains(id))
                && !processes.isEmpty
            guard runningApp.isRegular || isPlaying || isAdjusted, seen.insert(id).inserted else { continue }
            apps.append(MixerApp(id: id,
                                 name: app.localizedName ?? id,
                                 artwork: artwork(for: app, id: id),
                                 processes: processes.map(\.id).sorted(),
                                 isPlaying: isPlaying,
                                 ownOutputUID: ownOutputUID(of: id, playingOn: processes.flatMap(\.outputs))))
        }
        apps.sort {
            $0.isPlaying != $1.isPlaying ? $0.isPlaying : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        if self.apps != apps { self.apps = apps }
        if let soloID, !seen.contains(soloID) { self.soloID = nil }
        updateTaps()
    }

    private func track(playing: Set<String>) {
        for id in playing.subtracting(self.playing) where asleep.contains(id) {
            let pause = Date().timeIntervalSince(lastPlayed[id] ?? .distantPast)
            if pause > Self.autoplayGap || Self.idleTime < Self.handsOnTime { asleep.remove(id) }
        }
        for id in playing.union(self.playing) { lastPlayed[id] = Date() }
        self.playing = playing
    }

    private func fade() {
        let isFading = sleepTimer.level < 1
        if self.isFading != isFading { self.isFading = isFading }
        updateTaps()
    }

    private func fallAsleep() {
        let limit = Date(timeIntervalSinceNow: -Self.autoplayGap)
        asleep = playing.union(lastPlayed.filter { $0.value > limit }.keys)
        asleepSince = Date()
        NowPlaying.pause()
    }

    private func wakeUp() {
        guard !asleep.isEmpty, Date().timeIntervalSince(asleepSince) > Self.nightLength else { return }
        asleep = []
        update()
    }

    @discardableResult
    private func refreshDevices() -> Bool {
        let connectedUIDs = Set(OutputDevice.all().map(\.uid))
        guard self.connectedUIDs != connectedUIDs else { return false }
        self.connectedUIDs = connectedUIDs
        retryAll()
        return true
    }

    private func artwork(for app: NSRunningApplication, id: String) -> AppArtwork {
        if let artwork = artworks[id] { return artwork }
        let artwork = AppArtwork(icon: app.icon ?? NSWorkspace.shared.icon(for: .application))
        artworks[id] = artwork
        return artwork
    }

    private func ownOutputUID(of id: String, playingOn devices: [AudioObjectID]) -> String? {
        if !devices.isEmpty {
            let isDefault = defaultOutput.map { devices.contains($0.id) } ?? false
            ownOutputUIDs[id] = isDefault ? nil : AudioObject.uid(of: devices[0])
        }
        return ownOutputUIDs[id].flatMap { AudioObject.device(withUID: $0) == nil ? nil : $0 }
    }

    private func updateTaps() {
        var sources: [String: AudioRoute.Source] = [:]
        for app in apps where !app.processes.isEmpty {
            guard let ownUID = app.ownOutputUID ?? defaultOutput?.uid else { continue }
            sources[app.id] = activeSource(for: app, ownUID: ownUID) ?? monitorSource(for: app, ownUID: ownUID)
        }
        let needsAccess = sources.values.contains { !$0.isMonitor }
        if !needsAccess { isDenied = false }
        if !sources.isEmpty, needsAccess ? !isAllowed() : AudioPermission.status != .granted { sources = [:] }

        for id in taps.keys where sources[id] == nil { taps[id] = nil }
        for app in apps {
            guard let source = sources[app.id] else { continue }
            let current = taps[app.id]
            let tap = current?.source == source ? current : nil
            let next = tap ?? AppTap(source, replacing: current) { [weak self] in self?.handleFailure(of: $0, id: app.id) }
            taps[app.id] = next
            next.setVolume(outputVolume(of: app.id))
            next.setPlaying(app.isPlaying)
        }
        if isMetering { meter.setActive(apps.contains { $0.isPlaying && taps[$0.id] != nil }) }
    }

    private func activeSource(for app: MixerApp, ownUID: String) -> AudioRoute.Source? {
        let chosenUID = chosenUID(for: app.id)
        guard sleepTimer.isRunning || outputVolume(of: app.id) != 1 || (chosenUID ?? ownUID) != ownUID else { return nil }
        return [chosenUID, ownUID].compactMap { $0 }
            .map { AudioRoute.Source(processes: app.processes, outputUID: $0, isMonitor: false) }
            .first { !failures.contains($0) }
    }

    private func monitorSource(for app: MixerApp, ownUID: String) -> AudioRoute.Source? {
        guard isMetering, app.isPlaying else { return nil }
        return AudioRoute.Source(processes: app.processes, outputUID: ownUID, isMonitor: true)
    }

    private func chosenUID(for id: String) -> String? {
        outputs[id].flatMap { connectedUIDs.contains($0.uid) ? $0.uid : nil }
    }

    private func handleFailure(of tap: AppTap, id: String) {
        guard taps[id] === tap else { return }
        failures.insert(tap.source)
        if !tap.source.isMonitor { failedApps.insert(id) }
        updateTaps()
    }

    private func retry(_ app: MixerApp) {
        failedApps.remove(app.id)
        failures = failures.filter { $0.processes != app.processes }
    }

    private func retryAll() {
        failedApps.removeAll()
        failures.removeAll()
    }

    private func isSilenced(_ id: String) -> Bool {
        muted.contains(id) || (soloID != nil && soloID != id)
    }

    private func unsilence(_ app: MixerApp) {
        muted.remove(app.id)
        asleep.remove(app.id)
        if soloID != app.id { soloID = nil }
    }

    private func outputVolume(of id: String) -> Double {
        guard !isSilenced(id), !asleep.contains(id) else { return 0 }
        return (volumes[id] ?? 1) * (isDucking ? ducking.level(for: id) : 1) * sleepTimer.level
    }

    private static var idleTime: TimeInterval {
        CGEventType(rawValue: ~0).map { CGEventSource.secondsSinceLastEventType(.combinedSessionState, eventType: $0) } ?? 0
    }

    private func isAllowed() -> Bool {
        let status = AudioPermission.status
        isDenied = status == .denied
        if status == .undetermined, !isRequesting {
            isRequesting = true
            AudioPermission.request { [weak self] in
                self?.isRequesting = false
                self?.updateTaps()
            }
        }
        return status == .granted
    }
}
