import Accelerate
import CoreAudio

enum TapRenderer {
    private static let margin: Float = 0.9999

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

        var peak: Float = 0
        vDSP_maxmgv(samples, 1, &peak, vDSP_Length(frames * channels))
        state.pointee.peak = max(state.pointee.peak, peak)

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
        let count = min(frames, left.frames, right.frames)

        func write(_ process: (SIMD2<Float>) -> SIMD2<Float>) {
            for frame in 0..<count {
                gain += step
                let result = process(SIMD2(samples[frame * channels], samples[frame * channels + side]) * gain)
                if isMono {
                    left.samples[frame * left.stride] = (result.x + result.y) / 2
                } else {
                    left.samples[frame * left.stride] = result.x
                    right.samples[frame * right.stride] = result.y
                }
            }
        }

        if limiter.isTransparent, peak * max(gain, target) < ceiling * Self.margin {
            write { limiter.pass($0) }
            limiter.skip(count)
        } else {
            write { limiter.process($0, ceiling: ceiling) }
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
