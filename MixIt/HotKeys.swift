import Carbon.HIToolbox
import Combine
import Foundation

@MainActor
final class HotKeys: ObservableObject {
    enum Action: Equatable {
        case panel
        case profile(Int)
    }

    static let panelLabel = "⌃⌥M"
    static let profileLabel = "⌃⌥1–9"

    private static let key = "hotKeysEnabled"
    private static let signature: OSType = 0x4D49_5849
    private static let digits = [kVK_ANSI_1, kVK_ANSI_2, kVK_ANSI_3, kVK_ANSI_4, kVK_ANSI_5, kVK_ANSI_6, kVK_ANSI_7, kVK_ANSI_8, kVK_ANSI_9]

    @Published var isEnabled = UserDefaults.standard.object(forKey: key) as? Bool ?? true {
        didSet {
            UserDefaults.standard.set(isEnabled, forKey: Self.key)
            update()
        }
    }
    @Published private(set) var isUnavailable = false

    private var registrations: [EventHotKeyRef] = []
    private var onPress: ((Action) -> Void)?

    func start(onPress: @escaping (Action) -> Void) {
        self.onPress = onPress
        var event = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(GetApplicationEventTarget(), { _, event, context in
            var id = EventHotKeyID()
            guard let context,
                  GetEventParameter(event, EventParamName(kEventParamDirectObject), EventParamType(typeEventHotKeyID), nil,
                                    MemoryLayout<EventHotKeyID>.size, nil, &id) == noErr else { return OSStatus(eventNotHandledErr) }
            let index = Int(id.id)
            MainActor.assumeIsolated {
                Unmanaged<HotKeys>.fromOpaque(context).takeUnretainedValue().onPress?(index == 0 ? .panel : .profile(index - 1))
            }
            return noErr
        }, 1, &event, Unmanaged.passUnretained(self).toOpaque(), nil)
        update()
    }

    private func update() {
        registrations.forEach { UnregisterEventHotKey($0) }
        registrations = []
        guard isEnabled else {
            isUnavailable = false
            return
        }
        let results = ([kVK_ANSI_M] + Self.digits).enumerated().map { index, code in register(code, index: index) }
        isUnavailable = results.contains(false)
    }

    private func register(_ code: Int, index: Int) -> Bool {
        var registration: EventHotKeyRef?
        let id = EventHotKeyID(signature: Self.signature, id: UInt32(index))
        let status = RegisterEventHotKey(UInt32(code), UInt32(controlKey | optionKey), id, GetApplicationEventTarget(), 0, &registration)
        if let registration { registrations.append(registration) }
        return status == noErr
    }
}
