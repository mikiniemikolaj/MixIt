import Foundation

struct AppVersion: Comparable {
    static let current = (Bundle.main.object(forInfoDictionaryKey: "CFBundleShortVersionString") as? String).flatMap(AppVersion.init)

    let name: String
    private let parts: [Int]

    private static let length = 4

    init?(_ text: String) {
        let name = text.hasPrefix("v") ? String(text.dropFirst()) : text
        let parts = name.split(separator: ".", omittingEmptySubsequences: false).compactMap { UInt16($0).map(Int.init) }
        guard (1...Self.length).contains(parts.count), parts.map(String.init).joined(separator: ".") == name else { return nil }
        self.name = name
        self.parts = parts + Array(repeating: 0, count: Self.length - parts.count)
    }

    static func == (left: AppVersion, right: AppVersion) -> Bool { left.parts == right.parts }

    static func < (left: AppVersion, right: AppVersion) -> Bool { left.parts.lexicographicallyPrecedes(right.parts) }
}
