import Foundation

struct MixerStore {
    private static let volumesKey = "volumes"
    private static let mutedKey = "muted"
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var volumes: [String: Double] {
        get {
            (defaults.dictionary(forKey: Self.volumesKey) as? [String: Double] ?? [:]).mapValues { min(max($0, 0), 1) }
        }
        nonmutating set {
            defaults.set(newValue.filter { $0.value < 1 && Self.isPermanent($0.key) }, forKey: Self.volumesKey)
        }
    }

    var muted: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.mutedKey) ?? []) }
        nonmutating set { defaults.set(newValue.filter(Self.isPermanent).sorted(), forKey: Self.mutedKey) }
    }

    private static func isPermanent(_ id: String) -> Bool {
        !id.hasPrefix("pid.")
    }
}
