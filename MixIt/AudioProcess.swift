import AppKit
import CoreAudio

struct RunningApp {
    let app: NSRunningApplication
    let id: String
    let pid: pid_t
    let folder: String?
    let isRegular: Bool

    static func all() -> [RunningApp] {
        NSWorkspace.shared.runningApplications.filter { $0.processIdentifier != getpid() }.map(RunningApp.init)
    }

    private init(_ app: NSRunningApplication) {
        self.app = app
        pid = app.processIdentifier
        id = app.bundleIdentifier ?? "pid.\(pid)"
        folder = app.bundleURL.map { $0.path + "/" }
        isRegular = app.activationPolicy == .regular
    }
}

struct AudioProcess {
    let id: AudioObjectID
    let pid: pid_t
    private(set) var isPlaying = false
    private(set) var isRecording = false
    private(set) var outputs: [AudioObjectID] = []
    private let path: String?
    private let responsible: pid_t?

    static func ids() -> [AudioObjectID] {
        AudioObject.readIDs(kAudioHardwarePropertyProcessObjectList, of: AudioObject.system)
    }

    init?(id: AudioObjectID) {
        guard let pid = AudioObject.read(kAudioProcessPropertyPID, of: id, initial: pid_t(-1)),
              pid > 0, pid != getpid() else { return nil }
        self.id = id
        self.pid = pid
        path = Self.path(of: pid)
        responsible = Self.responsiblePID(for: pid)
    }

    mutating func refresh() {
        isPlaying = AudioObject.read(kAudioProcessPropertyIsRunningOutput, of: id, initial: UInt32(0)) == 1
        isRecording = AudioObject.read(kAudioProcessPropertyIsRunningInput, of: id, initial: UInt32(0)) == 1
        outputs = isPlaying
            ? AudioObject.readIDs(kAudioProcessPropertyDevices, of: id, scope: kAudioObjectPropertyScopeOutput)
            : []
    }

    func refreshed() -> AudioProcess {
        var process = self
        process.refresh()
        return process
    }

    func isInSameState(as other: AudioProcess) -> Bool {
        isPlaying == other.isPlaying && isRecording == other.isRecording && outputs == other.outputs
    }

    func owner(among apps: [RunningApp]) -> RunningApp? {
        func contains(_ app: RunningApp) -> Bool {
            guard let path, let folder = app.folder else { return false }
            return path.hasPrefix(folder)
        }
        let candidates = [
            apps.first { $0.pid == pid },
            apps.first(where: contains),
            apps.first { $0.isRegular && contains($0) },
            apps.first { $0.pid == responsible }
        ].compactMap { $0 }
        return candidates.first(where: \.isRegular) ?? candidates.first
    }

    private static func path(of pid: pid_t) -> String? {
        var buffer = [CChar](repeating: 0, count: 4 * Int(MAXPATHLEN))
        guard proc_pidpath(pid, &buffer, UInt32(buffer.count)) > 0 else { return nil }
        return String(cString: buffer)
    }

    private typealias ResponsiblePID = @convention(c) (pid_t) -> pid_t

    private static let responsibleFunction: ResponsiblePID? = {
        guard let symbol = dlsym(UnsafeMutableRawPointer(bitPattern: -2), "responsibility_get_pid_responsible_for_pid") else { return nil }
        return unsafeBitCast(symbol, to: ResponsiblePID.self)
    }()

    private static func responsiblePID(for pid: pid_t) -> pid_t? {
        guard let result = responsibleFunction?(pid), result > 0, result != pid else { return nil }
        return result
    }
}
