import Foundation

struct MixerStore {
    private static let volumesKey = "volumes"
    private static let mutedKey = "muted"
    private static let profilesKey = "profiles"
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var volumes: [String: Double] {
        get {
            (defaults.dictionary(forKey: Self.volumesKey) as? [String: Double] ?? [:]).mapValues { min(max($0, 0), 1) }
        }
        nonmutating set {
            defaults.set(Self.adjusted(newValue), forKey: Self.volumesKey)
        }
    }

    var muted: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.mutedKey) ?? []) }
        nonmutating set { defaults.set(newValue.filter(Self.isPermanent).sorted(), forKey: Self.mutedKey) }
    }

    var profiles: [Profile] {
        get {
            guard let data = defaults.data(forKey: Self.profilesKey) else { return [] }
            return (try? JSONDecoder().decode([Profile].self, from: data)) ?? []
        }
        nonmutating set {
            guard let data = try? JSONEncoder().encode(newValue) else { return }
            defaults.set(data, forKey: Self.profilesKey)
        }
    }

    static func adjusted(_ volumes: [String: Double]) -> [String: Double] {
        volumes.filter { $0.value < 1 && isPermanent($0.key) }
    }

    private static func isPermanent(_ id: String) -> Bool {
        !id.hasPrefix("pid.")
    }
}
