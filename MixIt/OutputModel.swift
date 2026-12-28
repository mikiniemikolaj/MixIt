import AudioToolbox
import Combine
import CoreAudio

@MainActor
final class OutputModel: ObservableObject {
    @Published private(set) var devices: [OutputDevice] = []
    @Published private(set) var currentID: AudioObjectID?
    @Published private(set) var volume: Double?
    @Published private(set) var isMuted = false

    private static let volumeSelector = kAudioHardwareServiceDeviceProperty_VirtualMainVolume
    private static let scope = kAudioDevicePropertyScopeOutput

    private var systemListeners: [AudioListener] = []
    private var deviceListeners: [AudioListener] = []

    var current: OutputDevice? {
        devices.first { $0.id == currentID }
    }

    init() {
        systemListeners = [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice].map { selector in
            AudioListener(selector, of: AudioObject.system) { [weak self] in self?.refresh() }
        }
        refresh()
    }

    func select(_ device: OutputDevice) {
        AudioObject.write(device.id, to: kAudioHardwarePropertyDefaultOutputDevice, of: AudioObject.system)
        refresh()
    }

    func setVolume(_ value: Double) {
        guard let currentID, volume != nil else { return }
        AudioObject.write(Float32(min(max(value, 0), 1)), to: Self.volumeSelector, of: currentID, scope: Self.scope)
        if isMuted, value > 0 { setMuted(false) }
        refreshVolume()
    }

    func toggleMute() {
        setMuted(!isMuted)
        refreshVolume()
    }

    private func setMuted(_ muted: Bool) {
        guard let currentID, AudioObject.isSettable(kAudioDevicePropertyMute, of: currentID, scope: Self.scope) else { return }
        AudioObject.write(UInt32(muted ? 1 : 0), to: kAudioDevicePropertyMute, of: currentID, scope: Self.scope)
    }

    private func refresh() {
        let devices = OutputDevice.all()
        if self.devices != devices { self.devices = devices }
        let id = AudioObject.defaultOutput()
        if currentID != id {
            currentID = id
            deviceListeners = id.map { id in
                [Self.volumeSelector, kAudioDevicePropertyMute].map { selector in
                    AudioListener(selector, of: id, scope: Self.scope) { [weak self] in self?.refreshVolume() }
                }
            } ?? []
        }
        refreshVolume()
    }

    private func refreshVolume() {
        var volume: Double?
        var isMuted = false
        if let currentID {
            if AudioObject.isSettable(Self.volumeSelector, of: currentID, scope: Self.scope) {
                volume = AudioObject.read(Self.volumeSelector, of: currentID, initial: Float32(0), scope: Self.scope).map(Double.init)
            }
            isMuted = AudioObject.read(kAudioDevicePropertyMute, of: currentID, initial: UInt32(0), scope: Self.scope) == 1
        }
        if self.volume != volume { self.volume = volume }
        if self.isMuted != isMuted { self.isMuted = isMuted }
    }
}
