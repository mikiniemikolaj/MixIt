import CoreAudio
import Foundation

final class AudioRoute {
    struct Source: Hashable {
        let processes: [AudioObjectID]
        let outputUID: String
        let isMonitor: Bool
    }

    let state: UnsafeMutablePointer<TapRenderer.State>
    var isNeeded = false

    private let source: Source
    private let description: CATapDescription
    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var isRunning = false

    init(_ source: Source) {
        self.source = source
        description = CATapDescription(stereoMixdownOfProcesses: source.processes)
        state = .allocate(capacity: 1)
        state.initialize(to: TapRenderer.State())
    }

    deinit {
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        stop()
        if let procID { AudioDeviceDestroyIOProcID(deviceID, procID) }
        if deviceID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(deviceID) }
        state.pointee.limiter.deallocate()
        state.deallocate()
    }

    func capture() -> Bool {
        guard tapID == kAudioObjectUnknown else { return true }
        description.name = "MixIt"
        description.isPrivate = true
        description.muteBehavior = source.isMonitor ? .unmuted : .muted
        return AudioHardwareCreateProcessTap(description, &tapID) == noErr
    }

    func build() -> Bool {
        guard procID == nil else { return true }
        var composition = Self.composition(for: source.outputUID)
        composition[kAudioAggregateDeviceNameKey] = "MixIt"
        composition[kAudioAggregateDeviceUIDKey] = OutputDevice.privateUIDPrefix + UUID().uuidString
        composition[kAudioAggregateDeviceIsPrivateKey] = 1
        composition[kAudioAggregateDeviceTapListKey] = [
            [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: 1]
        ]
        guard AudioHardwareCreateAggregateDevice(composition as CFDictionary, &deviceID) == noErr else { return false }

        let pair = AudioObject.device(withUID: source.outputUID).flatMap {
            AudioObject.read(kAudioDevicePropertyPreferredChannelsForStereo, of: $0, initial: SIMD2<UInt32>(1, 2),
                             scope: kAudioDevicePropertyScopeOutput)
        } ?? SIMD2(1, 2)
        state.pointee.leftChannel = max(Int(pair.x) - 1, 0)
        state.pointee.rightChannel = max(Int(pair.y) - 1, 0)

        let state = state
        return AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, nil) { _, input, _, output, _ in
            TapRenderer.render(input: input, output: output, state: state)
        } == noErr
    }

    func start() -> Bool {
        guard !isRunning, let procID else { return isRunning }
        state.pointee.isLive = false
        state.pointee.gain = 0
        state.pointee.limiter.reset(rate: AudioObject.read(kAudioDevicePropertyNominalSampleRate, of: deviceID, initial: 0.0) ?? 48000)
        isRunning = AudioDeviceStart(deviceID, procID) == noErr
        return isRunning
    }

    func stop() {
        guard isRunning, let procID else { return }
        AudioDeviceStop(deviceID, procID)
        isRunning = false
    }

    func waitUntilLive() -> Bool {
        let deadline = Date(timeIntervalSinceNow: 5)
        while !state.pointee.isLive, Date() < deadline { usleep(2000) }
        return state.pointee.isLive
    }

    private static func composition(for uid: String) -> [String: Any] {
        if let device = AudioObject.device(withUID: uid),
           let composition = AudioObject.readDictionary(kAudioAggregateDevicePropertyComposition, of: device),
           let parts = composition[kAudioAggregateDeviceSubDeviceListKey] as? [[String: Any]],
           let first = parts.first?[kAudioSubDeviceUIDKey] {
            return [
                kAudioAggregateDeviceMainSubDeviceKey: composition[kAudioAggregateDeviceMainSubDeviceKey] ?? first,
                kAudioAggregateDeviceIsStackedKey: composition[kAudioAggregateDeviceIsStackedKey] ?? 0,
                kAudioAggregateDeviceSubDeviceListKey: parts.map { $0.merging([kAudioSubDeviceInputChannelsKey: 0]) { $1 } }
            ]
        }
        return [
            kAudioAggregateDeviceMainSubDeviceKey: uid,
            kAudioAggregateDeviceIsStackedKey: 0,
            kAudioAggregateDeviceSubDeviceListKey: [[kAudioSubDeviceUIDKey: uid, kAudioSubDeviceInputChannelsKey: 0]]
        ]
    }
}
