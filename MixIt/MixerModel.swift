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
    @Published private(set) var isDenied = false
    @Published private(set) var failedApps: Set<String> = []

    private let store = MixerStore()
    private var taps: [String: AppTap] = [:]
    private var systemListeners: [AudioListener] = []
    private var processListeners: [AudioObjectID: AudioListener] = [:]
    private var workspaceObserver: NSKeyValueObservation?
    private var artworks: [String: AppArtwork] = [:]
    private var isRequesting = false
    private var isEditing = false

    init() {
        volumes = store.volumes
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

    func setVolume(_ volume: Double, of app: MixerApp) {
        volumes[app.id] = min(max(volume, 0), 1)
        failedApps.remove(app.id)
        if let tap = taps[app.id] {
            tap.setVolume(volume)
        } else {
            updateTaps()
        }
    }

    func setEditing(_ isEditing: Bool) {
        self.isEditing = isEditing
        guard !isEditing else { return }
        store.volumes = volumes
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

        var seen: Set<String> = []
        var apps: [MixerApp] = []
        for app in running {
            let id = Self.id(of: app)
            let processes = owned[id] ?? []
            let isPlaying = processes.contains(where: \.isPlaying)
            let isAdjusted = (volumes[id] ?? 1) < 1 && !processes.isEmpty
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
        updateTaps()
    }

    private func artwork(for app: NSRunningApplication, id: String) -> AppArtwork {
        if let artwork = artworks[id] { return artwork }
        let artwork = AppArtwork(icon: app.icon ?? NSWorkspace.shared.icon(for: .application))
        artworks[id] = artwork
        return artwork
    }

    private func updateTaps() {
        let adjusted = apps.filter { volume(of: $0) < 1 && !$0.processes.isEmpty }
        let adjustedIDs = Set(adjusted.map(\.id))
        for id in taps.keys where !adjustedIDs.contains(id) { taps[id] = nil }
        guard !adjusted.isEmpty else {
            isDenied = false
            return
        }
        guard isAllowed(), let output = AudioObject.defaultOutputUID() else {
            taps.removeAll()
            return
        }
        for app in adjusted where !failedApps.contains(app.id) {
            if let tap = taps[app.id], tap.processes != app.processes || tap.outputUID != output {
                taps[app.id] = nil
            }
            let tap = taps[app.id] ?? AppTap(processes: app.processes, outputUID: output, volume: volume(of: app))
            if let tap, tap.setRunning(app.isPlaying) {
                taps[app.id] = tap
            } else {
                taps[app.id] = nil
                failedApps.insert(app.id)
            }
        }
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
            processListeners[id] = AudioListener(kAudioProcessPropertyIsRunningOutput, of: id) { [weak self] in self?.refresh() }
        }
    }

    private static func id(of app: NSRunningApplication) -> String {
        app.bundleIdentifier ?? "pid.\(app.processIdentifier)"
    }
}
