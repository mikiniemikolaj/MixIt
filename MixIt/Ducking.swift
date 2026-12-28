import Foundation

struct Ducking: Codable, Equatable {
    enum Condition: String, Codable, CaseIterable, Identifiable {
        case conversation, sound

        var id: Self { self }

        var name: String {
            switch self {
            case .conversation: "używa mikrofonu"
            case .sound: "gra dźwięk"
            }
        }
    }

    struct Trigger: Codable, Equatable, Identifiable {
        let id: String
        let name: String
    }

    struct Target: Codable, Equatable, Identifiable {
        let id: String
        let name: String
        var level: Double
    }

    var isEnabled = false
    var condition = Condition.conversation
    var triggers: [Trigger] = []
    var targets: [Target] = []

    func level(for id: String) -> Double {
        guard !triggers.contains(where: { $0.id == id }) else { return 1 }
        return targets.first { $0.id == id }?.level ?? 1
    }

    func isTriggered(playing: Set<String>, recording: Set<String>) -> Bool {
        let active = condition == .conversation ? recording : playing
        return isEnabled && triggers.contains { active.contains($0.id) }
    }
}
