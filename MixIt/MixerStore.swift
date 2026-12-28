import Foundation

struct MixerStore {
    static let maximumVolume = 2.0
    private static let volumesKey = "volumes"
    private static let mutedKey = "muted"
    private static let outputsKey = "outputs"
    private static let profilesKey = "profiles"
    private static let duckingKey = "ducking"
    let defaults: UserDefaults

    init(defaults: UserDefaults = .standard) {
        self.defaults = defaults
    }

    var volumes: [String: Double] {
        get {
            (defaults.dictionary(forKey: Self.volumesKey) as? [String: Double] ?? [:]).mapValues { min(max($0, 0), Self.maximumVolume) }
        }
        nonmutating set {
            defaults.set(Self.adjusted(newValue), forKey: Self.volumesKey)
        }
    }

    var muted: Set<String> {
        get { Set(defaults.stringArray(forKey: Self.mutedKey) ?? []) }
        nonmutating set { defaults.set(newValue.filter(Self.isPermanent).sorted(), forKey: Self.mutedKey) }
    }

    var outputs: [String: OutputChoice] {
        get { read(Self.outputsKey) ?? [:] }
        nonmutating set { write(Self.permanent(newValue), Self.outputsKey) }
    }

    var profiles: [Profile] {
        get { read(Self.profilesKey) ?? [] }
        nonmutating set { write(newValue, Self.profilesKey) }
    }

    var ducking: Ducking {
        get { read(Self.duckingKey) ?? Ducking() }
        nonmutating set { write(newValue, Self.duckingKey) }
    }

    private func read<Value: Decodable>(_ key: String) -> Value? {
        defaults.data(forKey: key).flatMap { try? JSONDecoder().decode(Value.self, from: $0) }
    }

    private func write(_ value: some Encodable, _ key: String) {
        guard let data = try? JSONEncoder().encode(value) else { return }
        defaults.set(data, forKey: key)
    }

    static func adjusted(_ volumes: [String: Double]) -> [String: Double] {
        permanent(volumes).filter { $0.value != 1 }
    }

    static func permanent<Value>(_ values: [String: Value]) -> [String: Value] {
        values.filter { isPermanent($0.key) }
    }

    private static func isPermanent(_ id: String) -> Bool {
        !id.hasPrefix("pid.")
    }
}
