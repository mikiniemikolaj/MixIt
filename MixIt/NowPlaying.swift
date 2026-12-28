import Foundation

enum NowPlaying {
    private typealias SendCommand = @convention(c) (UInt32, CFDictionary?) -> Bool

    private static let pauseCommand: UInt32 = 1
    private static let sendCommand: SendCommand? = {
        guard let library = dlopen("/System/Library/PrivateFrameworks/MediaRemote.framework/MediaRemote", RTLD_NOW),
              let symbol = dlsym(library, "MRMediaRemoteSendCommand") else { return nil }
        return unsafeBitCast(symbol, to: SendCommand.self)
    }()

    static func pause() {
        _ = sendCommand?(pauseCommand, nil)
    }
}
