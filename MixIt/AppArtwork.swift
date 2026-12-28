import AppKit
import SwiftUI

struct AppArtwork {
    let icon: NSImage
    let tint: Color

    private static let side = 32

    init(icon: NSImage) {
        self.icon = icon
        tint = Self.dominantColor(of: icon) ?? Color(white: 0.55)
    }

    private static func dominantColor(of icon: NSImage) -> Color? {
        var rect = CGRect(x: 0, y: 0, width: side, height: side)
        guard let source = icon.cgImage(forProposedRect: &rect, context: nil, hints: nil),
              let space = CGColorSpace(name: CGColorSpace.sRGB),
              let context = CGContext(data: nil,
                                      width: side,
                                      height: side,
                                      bitsPerComponent: 8,
                                      bytesPerRow: side * 4,
                                      space: space,
                                      bitmapInfo: CGImageAlphaInfo.premultipliedLast.rawValue) else { return nil }
        context.draw(source, in: CGRect(x: 0, y: 0, width: side, height: side))
        guard let data = context.data else { return nil }
        let pixels = data.assumingMemoryBound(to: UInt8.self)

        var weights = [Double](repeating: 0, count: 18)
        var sums = [SIMD3<Double>](repeating: .zero, count: weights.count)
        for offset in stride(from: 0, to: side * side * 4, by: 4) where pixels[offset + 3] > 200 {
            let rgb = SIMD3(Double(pixels[offset]), Double(pixels[offset + 1]), Double(pixels[offset + 2])) / 255
            let color = NSColor(srgbRed: rgb.x, green: rgb.y, blue: rgb.z, alpha: 1)
            guard color.saturationComponent > 0.25, color.brightnessComponent > 0.25 else { continue }
            let bucket = min(Int(color.hueComponent * Double(weights.count)), weights.count - 1)
            let weight = color.saturationComponent * color.brightnessComponent
            weights[bucket] += weight
            sums[bucket] += rgb * weight
        }
        guard let best = weights.indices.max(by: { weights[$0] < weights[$1] }),
              weights[best] > Double(side * side) * 0.015 else { return nil }
        let rgb = sums[best] / weights[best]
        let color = NSColor(srgbRed: rgb.x, green: rgb.y, blue: rgb.z, alpha: 1)
        return Color(hue: color.hueComponent,
                     saturation: min(max(color.saturationComponent, 0.55), 0.85),
                     brightness: min(max(color.brightnessComponent, 0.78), 0.95))
    }
}
