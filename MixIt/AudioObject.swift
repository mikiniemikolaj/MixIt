import CoreAudio
import Foundation

enum AudioObject {
    static let system = AudioObjectID(kAudioObjectSystemObject)

    static func address(_ selector: AudioObjectPropertySelector,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> AudioObjectPropertyAddress {
        AudioObjectPropertyAddress(mSelector: selector,
                                   mScope: scope,
                                   mElement: kAudioObjectPropertyElementMain)
    }

    static func read<Value: BitwiseCopyable>(_ selector: AudioObjectPropertySelector, of id: AudioObjectID, initial: Value,
                                             scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> Value? {
        var property = address(selector, scope: scope)
        var value = initial
        var size = UInt32(MemoryLayout<Value>.size)
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value
    }

    static func readString(_ selector: AudioObjectPropertySelector, of id: AudioObjectID) -> String? {
        var property = address(selector)
        var value: Unmanaged<CFString>?
        var size = UInt32(MemoryLayout<Unmanaged<CFString>?>.size)
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as String?
    }

    static func readDictionary(_ selector: AudioObjectPropertySelector, of id: AudioObjectID) -> [String: Any]? {
        var property = address(selector)
        var value: Unmanaged<CFDictionary>?
        var size = UInt32(MemoryLayout<Unmanaged<CFDictionary>?>.size)
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &value) == noErr else { return nil }
        return value?.takeRetainedValue() as? [String: Any]
    }

    static func readIDs(_ selector: AudioObjectPropertySelector, of id: AudioObjectID,
                        scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> [AudioObjectID] {
        var property = address(selector, scope: scope)
        var size: UInt32 = 0
        guard AudioObjectGetPropertyDataSize(id, &property, 0, nil, &size) == noErr, size > 0 else { return [] }
        var ids = [AudioObjectID](repeating: 0, count: Int(size) / MemoryLayout<AudioObjectID>.size)
        guard AudioObjectGetPropertyData(id, &property, 0, nil, &size, &ids) == noErr else { return [] }
        return Array(ids.prefix(Int(size) / MemoryLayout<AudioObjectID>.size))
    }

    @discardableResult
    static func write<Value: BitwiseCopyable>(_ value: Value, to selector: AudioObjectPropertySelector, of id: AudioObjectID,
                                              scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal) -> Bool {
        var property = address(selector, scope: scope)
        var value = value
        return AudioObjectSetPropertyData(id, &property, 0, nil, UInt32(MemoryLayout<Value>.size), &value) == noErr
    }

    static func isSettable(_ selector: AudioObjectPropertySelector, of id: AudioObjectID, scope: AudioObjectPropertyScope) -> Bool {
        var property = address(selector, scope: scope)
        var settable: DarwinBoolean = false
        return AudioObjectHasProperty(id, &property)
            && AudioObjectIsPropertySettable(id, &property, &settable) == noErr
            && settable.boolValue
    }

    static func defaultOutput() -> AudioObjectID? {
        let id = read(kAudioHardwarePropertyDefaultOutputDevice, of: system, initial: AudioObjectID(kAudioObjectUnknown))
        return id == kAudioObjectUnknown ? nil : id
    }

    static func defaultOutputUID() -> String? {
        defaultOutput().flatMap(uid)
    }

    static func uid(of device: AudioObjectID) -> String? {
        readString(kAudioDevicePropertyDeviceUID, of: device)
    }

    static func device(withUID uid: String) -> AudioObjectID? {
        var property = address(kAudioHardwarePropertyTranslateUIDToDevice)
        var uid = uid as CFString
        var id = AudioObjectID(kAudioObjectUnknown)
        var size = UInt32(MemoryLayout<AudioObjectID>.size)
        let status = withUnsafePointer(to: &uid) {
            AudioObjectGetPropertyData(system, &property, UInt32(MemoryLayout<CFString>.size), $0, &size, &id)
        }
        return status == noErr && id != kAudioObjectUnknown ? id : nil
    }
}

final class AudioListener {
    private let id: AudioObjectID
    private var property: AudioObjectPropertyAddress
    private let block: AudioObjectPropertyListenerBlock

    init(_ selector: AudioObjectPropertySelector, of id: AudioObjectID,
         scope: AudioObjectPropertyScope = kAudioObjectPropertyScopeGlobal, onChange: @escaping @MainActor () -> Void) {
        self.id = id
        property = AudioObject.address(selector, scope: scope)
        block = { _, _ in MainActor.assumeIsolated { onChange() } }
        AudioObjectAddPropertyListenerBlock(id, &property, .main, block)
    }

    deinit {
        AudioObjectRemovePropertyListenerBlock(id, &property, .main, block)
    }
}
