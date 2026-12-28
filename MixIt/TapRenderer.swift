import CoreAudio

enum TapRenderer {
    struct State {
        var volume: Float = 0
        var isAudible = false
        var isRetired = false
        var isLive = false
        var gain: Float = 0
        var peak: Float = 0
        var leftChannel = 0
        var rightChannel = 1
        var limiter = Limiter()
    }

    static func render(input: UnsafePointer<AudioBufferList>,
                       output: UnsafeMutablePointer<AudioBufferList>,
                       state: UnsafeMutablePointer<State>) {
        let outputs = UnsafeMutableAudioBufferListPointer(output)
        for buffer in outputs {
            guard let data = buffer.mData else { continue }
            memset(data, 0, Int(buffer.mDataByteSize))
            state.pointee.isLive = true
        }
        let inputs = UnsafeMutableAudioBufferListPointer(UnsafeMutablePointer(mutating: input))
        guard let source = inputs.last, source.mNumberChannels > 0,
              let samples = source.mData?.assumingMemoryBound(to: Float.self) else { return }
        let channels = Int(source.mNumberChannels)
        let frames = Int(source.mDataByteSize) / MemoryLayout<Float>.size / channels
        guard frames > 0 else { return }

        var peak = state.pointee.peak
        for index in 0..<frames * channels { peak = max(peak, abs(samples[index])) }
        state.pointee.peak = peak

        let isAudible = state.pointee.isAudible && !state.pointee.isRetired
        let target = isAudible ? state.pointee.volume : 0
        var gain = state.pointee.gain
        let step = (target - gain) / Float(frames)
        state.pointee.gain = target
        guard gain != 0 || target != 0 || !state.pointee.limiter.isEmpty,
              let left = channel(state.pointee.leftChannel, of: outputs) else { return }
        let right = channel(state.pointee.rightChannel, of: outputs) ?? left
        let isMono = left.samples == right.samples
        let side = min(1, channels - 1)
        let ceiling = Limiter.ceiling(for: target)
        var limiter = state.pointee.limiter

        for frame in 0..<min(frames, left.frames, right.frames) {
            gain += step
            let sample = SIMD2(samples[frame * channels], samples[frame * channels + side]) * gain
            let result = limiter.process(sample, ceiling: ceiling)
            if isMono {
                left.samples[frame * left.stride] = (result.x + result.y) / 2
            } else {
                left.samples[frame * left.stride] = result.x
                right.samples[frame * right.stride] = result.y
            }
        }
        state.pointee.limiter = limiter
    }

    private struct Channel {
        let samples: UnsafeMutablePointer<Float>
        let stride: Int
        let frames: Int
    }

    private static func channel(_ index: Int, of buffers: UnsafeMutableAudioBufferListPointer) -> Channel? {
        var first = 0
        for buffer in buffers {
            let channels = Int(buffer.mNumberChannels)
            if index < first + channels, let data = buffer.mData?.assumingMemoryBound(to: Float.self) {
                return Channel(samples: data + (index - first),
                               stride: channels,
                               frames: Int(buffer.mDataByteSize) / MemoryLayout<Float>.size / channels)
            }
            first += channels
        }
        return nil
    }
}
