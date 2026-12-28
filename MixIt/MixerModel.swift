import AppKit
import Combine
import CoreAudio

struct MixerApp: Identifiable, Equatable {
    let id: String
    let name: String
    let artwork: AppArtwork
    let processes: [AudioObjectID]
    let isPlaying: Bool

    static func == (left: MixerApp, right: MixerApp) -> Bool {
        left.id == right.id && left.name == right.name
            && left.processes == right.processes && left.isPlaying == right.isPlaying
    }
}

@MainActor
final class MixerModel: ObservableObject {
    @Published private(set) var apps: [MixerApp] = []
    @Published private(set) var volumes: [String: Double] = [:]
    @Published private(set) var muted: Set<String> = []
    @Published private(set) var profiles: [Profile] = []
    @Published var ducking = Ducking() {
        didSet {
            guard ducking != oldValue else { return }
            store.ducking = ducking
            isEditing ? updateTaps() : refresh()
        }
    }
    @Published private(set) var isDucking = false
    @Published private(set) var soloID: String?
    @Published private(set) var isDenied = false
    @Published private(set) var failedApps: Set<String> = []

    let meter = LevelMeter()
    private let store = MixerStore()
    private var taps: [String: AppTap] = [:]
    private var systemListeners: [AudioListener] = []
    private var processListeners: [AudioObjectID: [AudioListener]] = [:]
    private var workspaceObserver: NSKeyValueObservation?
    private var artworks: [String: AppArtwork] = [:]
    private var isRequesting = false
    private var isEditing = false
    private var isMetering = false

    init() {
        volumes = store.volumes
        muted = store.muted
        profiles = store.profiles
        ducking = store.ducking
        for selector in [kAudioHardwarePropertyProcessObjectList, kAudioHardwarePropertyDefaultOutputDevice] {
            systemListeners.append(AudioListener(selector, of: AudioObject.system) { [weak self] in self?.refresh() })
        }
        workspaceObserver = NSWorkspace.shared.observe(\.runningApplications) { [weak self] _, _ in
            DispatchQueue.main.async { self?.refresh() }
        }
        refresh()
    }

    func volume(of app: MixerApp) -> Double {
        volumes[app.id] ?? 1
    }

    func isSilenced(_ app: MixerApp) -> Bool {
        isSilenced(app.id)
    }

    func isDucked(_ app: MixerApp) -> Bool {
        isDucking && !isSilenced(app) && ducking.level(for: app.id) < 1
    }

    func toggleMute(_ app: MixerApp) {
        failedApps.remove(app.id)
        if isSilenced(app) {
            unsilence(app)
        } else {
            muted.insert(app.id)
            if soloID == app.id { soloID = nil }
        }
        store.muted = muted
        refresh()
    }

    func toggleSolo(_ app: MixerApp) {
        failedApps.removeAll()
        soloID = soloID == app.id ? nil : app.id
        if soloID != nil { muted.remove(app.id) }
        store.muted = muted
        refresh()
    }

    func setVolume(_ volume: Double, of app: MixerApp) {
        if isSilenced(app) {
            unsilence(app)
            updateTaps()
        }
        volumes[app.id] = min(max(volume, 0), 1)
        failedApps.remove(app.id)
        if let tap = taps[app.id], !tap.isMonitor {
            tap.setVolume(volume)
        } else {
            updateTaps()
        }
    }

    func isActive(_ profile: Profile) -> Bool {
        soloID == nil && muted == profile.muted && MixerStore.adjusted(volumes) == profile.volumes
    }

    func apply(_ profile: Profile) {
        volumes = profile.volumes
        muted = profile.muted
        soloID = nil
        failedApps.removeAll()
        store.volumes = volumes
        store.muted = muted
        refresh()
    }

    func addProfile(named name: String) {
        profiles.append(Profile(name: name, volumes: MixerStore.adjusted(volumes), muted: muted))
        store.profiles = profiles
    }

    func update(_ profile: Profile) {
        guard let index = profiles.firstIndex(where: { $0.id == profile.id }) else { return }
        profiles[index].volumes = MixerStore.adjusted(volumes)
        profiles[index].muted = muted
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
        let running = NSWorkspace.shared.runningApplications.filter { $0.processIdentifier != getpid() }
        let processes = AudioProcess.all()
        observe(processes)

        var owned: [String: [AudioProcess]] = [:]
        for process in processes {
            guard let owner = process.owner(among: running) else { continue }
            owned[Self.id(of: owner), default: []].append(process)
        }

        let isDucking = ducking.isTriggered(playing: Set(owned.filter { $0.value.contains(where: \.isPlaying) }.keys),
                                            recording: Set(owned.filter { $0.value.contains(where: \.isRecording) }.keys))
        if self.isDucking != isDucking { self.isDucking = isDucking }

        var seen: Set<String> = []
        var apps: [MixerApp] = []
        for app in running {
            let id = Self.id(of: app)
            let processes = owned[id] ?? []
            let isPlaying = processes.contains(where: \.isPlaying)
            let isAdjusted = ((volumes[id] ?? 1) < 1 || muted.contains(id)) && !processes.isEmpty
            guard app.activationPolicy == .regular || isPlaying || isAdjusted, seen.insert(id).inserted else { continue }
            apps.append(MixerApp(id: id,
                                 name: app.localizedName ?? id,
                                 artwork: artwork(for: app, id: id),
                                 processes: processes.map(\.id).sorted(),
                                 isPlaying: isPlaying))
        }
        apps.sort {
            $0.isPlaying != $1.isPlaying ? $0.isPlaying : $0.name.localizedStandardCompare($1.name) == .orderedAscending
        }
        if self.apps != apps { self.apps = apps }
        if let soloID, !seen.contains(soloID) { self.soloID = nil }
        updateTaps()
    }

    private func artwork(for app: NSRunningApplication, id: String) -> AppArtwork {
        if let artwork = artworks[id] { return artwork }
        let artwork = AppArtwork(icon: app.icon ?? NSWorkspace.shared.icon(for: .application))
        artworks[id] = artwork
        return artwork
    }

    private func updateTaps() {
        let adjusted = apps.filter { outputVolume(of: $0.id) < 1 && !$0.processes.isEmpty }
        let adjustedIDs = Set(adjusted.map(\.id))
        let monitored = isMetering && AudioPermission.status == .granted
            ? apps.filter { $0.isPlaying && !adjustedIDs.contains($0.id) }
            : []
        let tappedIDs = adjustedIDs.union(monitored.map(\.id))
        for id in taps.keys where !tappedIDs.contains(id) { taps[id] = nil }
        if adjusted.isEmpty { isDenied = false }
        guard !tappedIDs.isEmpty else { return }
        guard isAllowed(), let output = AudioObject.defaultOutputUID() else {
            taps.removeAll()
            return
        }
        for app in adjusted + monitored where !failedApps.contains(app.id) {
            let isMonitor = !adjustedIDs.contains(app.id)
            if let tap = taps[app.id], tap.processes != app.processes || tap.outputUID != output || tap.isMonitor != isMonitor {
                taps[app.id] = nil
            }
            let volume = outputVolume(of: app.id)
            let tap = taps[app.id] ?? AppTap(processes: app.processes, outputUID: output, volume: volume, isMonitor: isMonitor)
            tap?.setVolume(volume)
            if let tap, tap.setRunning(app.isPlaying) {
                taps[app.id] = tap
            } else {
                taps[app.id] = nil
                if !isMonitor { failedApps.insert(app.id) }
            }
        }
    }

    private func isSilenced(_ id: String) -> Bool {
        muted.contains(id) || (soloID != nil && soloID != id)
    }

    private func unsilence(_ app: MixerApp) {
        muted.remove(app.id)
        if soloID != app.id { soloID = nil }
    }

    private func outputVolume(of id: String) -> Double {
        isSilenced(id) ? 0 : (volumes[id] ?? 1) * (isDucking ? ducking.level(for: id) : 1)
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

    private func observe(_ processes: [AudioProcess]) {
        let ids = Set(processes.map(\.id))
        for id in processListeners.keys where !ids.contains(id) { processListeners[id] = nil }
        for id in ids where processListeners[id] == nil {
            processListeners[id] = [kAudioProcessPropertyIsRunningOutput, kAudioProcessPropertyIsRunningInput].map { selector in
                AudioListener(selector, of: id) { [weak self] in self?.refresh() }
            }
        }
    }

    private static func id(of app: NSRunningApplication) -> String {
        app.bundleIdentifier ?? "pid.\(app.processIdentifier)"
    }
}
