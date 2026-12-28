import CoreAudio
import Foundation

final class AppTap {
    let processes: [AudioObjectID]
    let outputUID: String
    let isMonitor: Bool

    private var tapID = AudioObjectID(kAudioObjectUnknown)
    private var deviceID = AudioObjectID(kAudioObjectUnknown)
    private var procID: AudioDeviceIOProcID?
    private var isRunning = false
    private let gain: UnsafeMutablePointer<Float>

    init?(processes: [AudioObjectID], outputUID: String, volume: Double, isMonitor: Bool) {
        self.processes = processes
        self.outputUID = outputUID
        self.isMonitor = isMonitor
        gain = .allocate(capacity: 3)
        gain[0] = Self.gain(for: volume)
        gain[1] = gain[0]
        gain[2] = 0
        guard build() else { return nil }
    }

    deinit {
        setRunning(false)
        if let procID { AudioDeviceDestroyIOProcID(deviceID, procID) }
        if deviceID != kAudioObjectUnknown { AudioHardwareDestroyAggregateDevice(deviceID) }
        if tapID != kAudioObjectUnknown { AudioHardwareDestroyProcessTap(tapID) }
        gain.deallocate()
    }

    func setVolume(_ volume: Double) {
        gain[0] = Self.gain(for: volume)
    }

    func takePeak() -> Float {
        let peak = gain[2]
        gain[2] = 0
        return peak
    }

    @discardableResult
    func setRunning(_ running: Bool) -> Bool {
        guard running != isRunning, let procID else { return true }
        let status = running ? AudioDeviceStart(deviceID, procID) : AudioDeviceStop(deviceID, procID)
        guard status == noErr else { return false }
        isRunning = running
        return true
    }

    private static func gain(for volume: Double) -> Float {
        Float(volume * volume)
    }

    private func build() -> Bool {
        let description = CATapDescription(stereoMixdownOfProcesses: processes)
        description.name = "MixIt"
        description.isPrivate = true
        description.muteBehavior = isMonitor ? .unmuted : .muted
        guard AudioHardwareCreateProcessTap(description, &tapID) == noErr else { return false }

        let composition: [String: Any] = [
            kAudioAggregateDeviceNameKey: "MixIt",
            kAudioAggregateDeviceUIDKey: OutputDevice.privateUIDPrefix + UUID().uuidString,
            kAudioAggregateDeviceMainSubDeviceKey: outputUID,
            kAudioAggregateDeviceIsPrivateKey: true,
            kAudioAggregateDeviceIsStackedKey: false,
            kAudioAggregateDeviceSubDeviceListKey: [
                [kAudioSubDeviceUIDKey: outputUID, kAudioSubDeviceInputChannelsKey: 0]
            ],
            kAudioAggregateDeviceTapListKey: [
                [kAudioSubTapUIDKey: description.uuid.uuidString, kAudioSubTapDriftCompensationKey: true]
            ]
        ]
        guard AudioHardwareCreateAggregateDevice(composition as CFDictionary, &deviceID) == noErr else { return false }

        let gain = gain
        let isMonitor = isMonitor
        let status = AudioDeviceCreateIOProcIDWithBlock(&procID, deviceID, nil) { _, input, _, output, _ in
            Self.render(input: input, output: output, gain: gain, isMonitor: isMonitor)
        }
        return status == noErr
    }

    private static func render(input: UnsafePointer<AudioBufferList>,
                               output: UnsafeMutablePointer<AudioBufferList>,
                               gain: UnsafeMutablePointer<Float>,
                               isMonitor: Bool) {
        let outputs = UnsafeMutableAudioBufferListPointer(output)
        for buffer in outputs {
            if let data = buffer.mData { memset(data, 0, Int(buffer.mDataByteSize)) }
        }
        let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let source = inputs.last,
              source.mNumberChannels > 0,
              let samples = source.mData?.assumingMemoryBound(to: Float.self) else { return }

        let sourceChannels = Int(source.mNumberChannels)
        let frames = Int(source.mDataByteSize) / MemoryLayout<Float>.size / sourceChannels
        guard frames > 0 else { return }
        var peak = gain[2]
        for index in 0..<frames * sourceChannels {
            peak = max(peak, abs(samples[index]))
        }
        gain[2] = peak
        guard !isMonitor else { return }

        let start = gain[1]
        let target = gain[0]
        let step = (target - start) / Float(frames)
        gain[1] = target

        let totalChannels = outputs.reduce(0) { $0 + Int($1.mNumberChannels) }
        var firstChannel = 0
        for buffer in outputs {
            let channels = Int(buffer.mNumberChannels)
            defer { firstChannel += channels }
            guard channels > 0, let data = buffer.mData?.assumingMemoryBound(to: Float.self) else { continue }
            let count = min(frames, Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / channels)
            for channel in 0..<channels where firstChannel + channel < 2 {
                let side = min(firstChannel + channel, sourceChannels - 1)
                for frame in 0..<count {
                    var sample = samples[frame * sourceChannels + side]
                    if totalChannels == 1, sourceChannels > 1 {
                        sample = (sample + samples[frame * sourceChannels + 1]) / 2
                    }
                    data[frame * channels + channel] = sample * (start + step * Float(frame + 1))
                }
            }
        }
    }
}
