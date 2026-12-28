import AudioToolbox
import Combine
import CoreAudio

@MainActor
final class DeviceVolume: ObservableObject {
    @Published private(set) var level: Double?
    @Published private(set) var isMuted = false

    private static let levelSelector = kAudioHardwareServiceDeviceProperty_VirtualMainVolume
    private static let scope = kAudioDevicePropertyScopeOutput

    private let id: AudioObjectID
    private var listeners: [AudioListener] = []

    init(id: AudioObjectID) {
        self.id = id
        listeners = [Self.levelSelector, kAudioDevicePropertyMute].map { selector in
            AudioListener(selector, of: id, scope: Self.scope) { [weak self] in self?.refresh() }
        }
        refresh()
    }

    func setLevel(_ value: Double) {
        guard level != nil else { return }
        AudioObject.write(Float32(min(max(value, 0), 1)), to: Self.levelSelector, of: id, scope: Self.scope)
        if isMuted, value > 0 { setMuted(false) }
        refresh()
    }

    func toggleMute() {
        setMuted(!isMuted)
        refresh()
    }

    private func setMuted(_ muted: Bool) {
        guard AudioObject.isSettable(kAudioDevicePropertyMute, of: id, scope: Self.scope) else { return }
        AudioObject.write(UInt32(muted ? 1 : 0), to: kAudioDevicePropertyMute, of: id, scope: Self.scope)
    }

    private func refresh() {
        var level: Double?
        if AudioObject.isSettable(Self.levelSelector, of: id, scope: Self.scope) {
            level = AudioObject.read(Self.levelSelector, of: id, initial: Float32(0), scope: Self.scope).map(Double.init)
        }
        let isMuted = AudioObject.read(kAudioDevicePropertyMute, of: id, initial: UInt32(0), scope: Self.scope) == 1
        if self.level != level { self.level = level }
        if self.isMuted != isMuted { self.isMuted = isMuted }
    }
}
