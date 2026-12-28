import AppKit
import CoreAudio

struct AudioProcess: Equatable {
    let id: AudioObjectID
    let pid: pid_t
    let isPlaying: Bool
    let isRecording: Bool

    static func all() -> [AudioProcess] {
        AudioObject.readIDs(kAudioHardwarePropertyProcessObjectList, of: AudioObject.system).compactMap { id in
            guard let pid = AudioObject.read(kAudioProcessPropertyPID, of: id, initial: pid_t(-1)),
                  pid > 0, pid != getpid() else { return nil }
            let isPlaying = AudioObject.read(kAudioProcessPropertyIsRunningOutput, of: id, initial: UInt32(0)) == 1
            let isRecording = AudioObject.read(kAudioProcessPropertyIsRunningInput, of: id, initial: UInt32(0)) == 1
            return AudioProcess(id: id, pid: pid, isPlaying: isPlaying, isRecording: isRecording)
        }
    }

    func owner(among apps: [NSRunningApplication]) -> NSRunningApplication? {
        let path = Self.path(of: pid)
        let responsible = Self.responsiblePID(for: pid)
        let candidates = [
            apps.first { $0.processIdentifier == pid },
            apps.first { app in
                guard let path, let bundle = app.bundleURL?.path else { return false }
                return path.hasPrefix(bundle + "/")
            },
            apps.first { app in
                guard let path, app.activationPolicy == .regular, let bundle = app.bundleURL?.path else { return false }
                return path.hasPrefix(bundle + "/")
            },
            apps.first { $0.processIdentifier == responsible }
        ].compactMap { $0 }
        return candidates.first { $0.activationPolicy == .regular } ?? candidates.first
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
