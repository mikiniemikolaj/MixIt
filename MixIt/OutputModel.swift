import Combine
import CoreAudio

@MainActor
final class OutputModel: ObservableObject {
    @Published private(set) var devices: [OutputDevice] = []
    @Published private(set) var current: OutputDevice?

    private var listeners: [AudioListener] = []
    private var volumes: [AudioObjectID: DeviceVolume] = [:]

    init() {
        listeners = [kAudioHardwarePropertyDevices, kAudioHardwarePropertyDefaultOutputDevice].map { selector in
            AudioListener(selector, of: AudioObject.system) { [weak self] in self?.refresh() }
        }
        refresh()
    }

    func select(_ device: OutputDevice) {
        AudioObject.write(device.id, to: kAudioHardwarePropertyDefaultOutputDevice, of: AudioObject.system)
        refresh()
    }

    func volume(of device: OutputDevice) -> DeviceVolume {
        if let volume = volumes[device.id] { return volume }
        let volume = DeviceVolume(id: device.id)
        volumes[device.id] = volume
        return volume
    }

    func others(among uids: Set<String>) -> [OutputDevice] {
        devices.filter { $0.id != current?.id && uids.contains($0.uid) }
    }

    private func refresh() {
        let devices = OutputDevice.all()
        if self.devices != devices { self.devices = devices }
        let currentID = AudioObject.defaultOutput()
        let current = devices.first { $0.id == currentID }
        if self.current != current { self.current = current }
        volumes = volumes.filter { id, _ in devices.contains { $0.id == id } }
    }
}
