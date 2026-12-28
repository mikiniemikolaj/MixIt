import CoreAudio

struct OutputDevice: Identifiable, Equatable {
    static let privateUIDPrefix = "pl.michal.MixIt."
    private static let headphonesSource: UInt32 = 0x6864_706E

    let id: AudioObjectID
    let uid: String
    let name: String
    let symbol: String

    static func all() -> [OutputDevice] {
        AudioObject.readIDs(kAudioHardwarePropertyDevices, of: AudioObject.system).compactMap(OutputDevice.init)
    }

    init?(id: AudioObjectID) {
        let scope = kAudioDevicePropertyScopeOutput
        guard AudioObject.read(kAudioDevicePropertyDeviceCanBeDefaultDevice, of: id, initial: UInt32(0), scope: scope) == 1,
              let uid = AudioObject.uid(of: id), !uid.hasPrefix(Self.privateUIDPrefix),
              let name = AudioObject.readString(kAudioObjectPropertyName, of: id) else { return nil }
        self.id = id
        self.uid = uid
        self.name = name
        let source = AudioObject.read(kAudioDevicePropertyDataSource, of: id, initial: UInt32(0), scope: scope)
        let transport = AudioObject.read(kAudioDevicePropertyTransportType, of: id, initial: UInt32(0))
        symbol = source == Self.headphonesSource ? "headphones" : Self.symbol(for: transport)
    }

    private static func symbol(for transport: UInt32?) -> String {
        switch transport {
        case kAudioDeviceTransportTypeBuiltIn: "laptopcomputer"
        case kAudioDeviceTransportTypeBluetooth, kAudioDeviceTransportTypeBluetoothLE: "headphones"
        case kAudioDeviceTransportTypeHDMI, kAudioDeviceTransportTypeDisplayPort: "display"
        case kAudioDeviceTransportTypeAirPlay: "airplayaudio"
        default: "hifispeaker.fill"
        }
    }
}
