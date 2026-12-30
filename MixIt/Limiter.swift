import Foundation

struct Limiter {
    private static let maximumRate = 192_000.0
    private static let lookahead = 0.004
    private static let hold = 0.012
    private static let release = 0.09
    private static let headroom: Float = 0.89

    private var delay = Ring<SIMD2<Float>>(capacity: Self.frames(lookahead, at: maximumRate))
    private var first = MovingAverage(capacity: Self.frames(lookahead, at: maximumRate) + 1)
    private var second = MovingAverage(capacity: Self.frames(lookahead, at: maximumRate) + 1)
    private var minimum = SlidingMinimum(capacity: Self.frames(lookahead + hold, at: maximumRate) + 1)
    private var envelope: Float = 1
    private var recovery: Float = 0
    private var silence = 0
    private var calm = 0

    var isEmpty: Bool { silence >= delay.count }

    var isTransparent: Bool { calm >= first.count + second.count }

    func deallocate() {
        delay.deallocate()
        first.deallocate()
        second.deallocate()
        minimum.deallocate()
    }

    static func ceiling(for gain: Float) -> Float {
        gain > 1 ? max(headroom, 1 / gain) : 1
    }

    mutating func reset(rate: Double) {
        let rate = min(rate, Self.maximumRate)
        let count = Self.frames(Self.lookahead, at: rate)
        delay.reset(to: .zero, count: count)
        first.reset(count: count / 2 + 1)
        second.reset(count: count - count / 2 + 1)
        minimum.reset(count: Self.frames(Self.lookahead + Self.hold, at: rate) + 1)
        envelope = 1
        recovery = Float(1 - exp(-1 / (rate * Self.release)))
        silence = count
        calm = first.count + second.count
    }

    mutating func pass(_ frame: SIMD2<Float>) -> SIMD2<Float> {
        silence = frame == .zero ? silence + 1 : 0
        return delay.replace(with: frame)
    }

    mutating func skip(_ frames: Int) {
        minimum.skip(frames)
    }

    mutating func process(_ frame: SIMD2<Float>, ceiling: Float) -> SIMD2<Float> {
        let peak = max(abs(frame.x), abs(frame.y))
        silence = peak == 0 ? silence + 1 : 0
        let target = minimum.add(peak > ceiling ? ceiling / peak : 1)
        envelope += (1 - envelope) * recovery
        if envelope > 0.9999 { envelope = 1 }
        envelope = min(envelope, target)
        calm = envelope == 1 ? calm + 1 : 0
        return delay.replace(with: frame) * second.add(first.add(envelope))
    }

    private static func frames(_ time: Double, at rate: Double) -> Int {
        max(Int(rate * time), 2)
    }
}

private struct Ring<Value> {
    private let values: UnsafeMutablePointer<Value>
    private(set) var count = 1
    private var index = 0

    init(capacity: Int) {
        values = .allocate(capacity: capacity)
    }

    func deallocate() {
        values.deallocate()
    }

    mutating func reset(to value: Value, count: Int) {
        self.count = count
        index = 0
        values.initialize(repeating: value, count: count)
    }

    mutating func replace(with value: Value) -> Value {
        let oldest = values[index]
        values[index] = value
        index = index + 1 == count ? 0 : index + 1
        return oldest
    }
}

private struct MovingAverage {
    private var ring: Ring<Float>
    var count: Int { ring.count }
    private var sum = 0.0
    private var scale = 1.0

    init(capacity: Int) {
        ring = Ring(capacity: capacity)
    }

    func deallocate() {
        ring.deallocate()
    }

    mutating func reset(count: Int) {
        ring.reset(to: 1, count: count)
        sum = Double(count)
        scale = 1 / Double(count)
    }

    mutating func add(_ value: Float) -> Float {
        sum += Double(value) - Double(ring.replace(with: value))
        return Float(sum * scale)
    }
}

private struct SlidingMinimum {
    private let values: UnsafeMutablePointer<Float>
    private let times: UnsafeMutablePointer<Int>
    private var window = 1
    private var head = 0
    private var count = 0
    private var time = 0

    init(capacity: Int) {
        values = .allocate(capacity: capacity)
        times = .allocate(capacity: capacity)
    }

    func deallocate() {
        values.deallocate()
        times.deallocate()
    }

    mutating func reset(count window: Int) {
        self.window = window
        head = 0
        count = 0
        time = 0
    }

    mutating func add(_ value: Float) -> Float {
        if count > 0, times[head] <= time - window {
            head = wrap(head + 1)
            count -= 1
        }
        while count > 0, values[wrap(head + count - 1)] >= value { count -= 1 }
        let next = wrap(head + count)
        values[next] = value
        times[next] = time
        count += 1
        time += 1
        return values[head]
    }

    mutating func skip(_ frames: Int) {
        guard frames > 0 else { return }
        time += frames
        head = 0
        count = 1
        values[0] = 1
        times[0] = time - 1
    }

    private func wrap(_ index: Int) -> Int {
        index >= window ? index - window : index
    }
}
