import AppKit

enum MenuBarIcon {
    private static let dotSize: CGFloat = 5
    private static let gap: CGFloat = 1.25
    private static let margin = NSSize(width: 1, height: 1)

    static func image(newVersion: AppVersion?) -> NSImage? {
        let hint = hint(newVersion: newVersion)
        guard let symbol = NSImage(systemSymbolName: "slider.vertical.3", accessibilityDescription: hint) else { return nil }
        guard newVersion != nil else { return symbol }
        let size = symbol.size
        let image = NSImage(size: NSSize(width: size.width + 2 * margin.width, height: size.height + 2 * margin.height), flipped: false) { area in
            symbol.draw(in: NSRect(origin: NSPoint(x: margin.width, y: margin.height), size: size))
            let dot = NSRect(x: area.maxX - dotSize, y: area.maxY - dotSize, width: dotSize, height: dotSize)
            NSGraphicsContext.current?.compositingOperation = .destinationOut
            NSBezierPath(ovalIn: dot.insetBy(dx: -gap, dy: -gap)).fill()
            NSGraphicsContext.current?.compositingOperation = .sourceOver
            NSBezierPath(ovalIn: dot).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = hint
        return image
    }

    static func hint(newVersion: AppVersion?) -> String {
        newVersion.map { "MixIt: jest nowa wersja \($0.name)" } ?? "MixIt"
    }
}
