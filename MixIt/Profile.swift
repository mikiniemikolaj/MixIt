import Foundation

struct Profile: Codable, Identifiable, Equatable {
    var id = UUID()
    var name: String
    var volumes: [String: Double]
    var muted: Set<String>
    var outputs: [String: OutputChoice]?
}
