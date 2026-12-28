import Foundation

enum AudioPermission {
    enum Status {
        case granted, denied, undetermined
    }

    private typealias Preflight = @convention(c) (CFString, CFDictionary?) -> Int
    private typealias Request = @convention(c) (CFString, CFDictionary?, @escaping @convention(block) (Bool) -> Void) -> Void

    private static let service = "kTCCServiceAudioCapture" as CFString
    private static let library = dlopen("/System/Library/PrivateFrameworks/TCC.framework/TCC", RTLD_NOW)

    private static func function<T>(_ name: String, as type: T.Type) -> T? {
        guard let library, let symbol = dlsym(library, name) else { return nil }
        return unsafeBitCast(symbol, to: type)
    }

    static var status: Status {
        guard let preflight = function("TCCAccessPreflight", as: Preflight.self) else { return .granted }
        return switch preflight(service, nil) {
        case 0: .granted
        case 1: .denied
        default: .undetermined
        }
    }

    static func request(_ completion: @escaping @MainActor () -> Void) {
        guard let request = function("TCCAccessRequest", as: Request.self) else { return }
        request(service, nil) { _ in
            DispatchQueue.main.async { completion() }
        }
    }
}
