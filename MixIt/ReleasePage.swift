import Foundation

struct ReleasePage {
    static let mixIt = ReleasePage(address: URL(string: "https://github.com/mikiniemikolaj/MixIt/releases/latest")!)

    let address: URL
    var longestWait = 300.0

    private static let patience = 20.0

    var file: URL { address.appending(path: "download/MixIt.dmg") }

    func newestVersion() async -> AppVersion? {
        let configuration = URLSessionConfiguration.ephemeral
        configuration.waitsForConnectivity = true
        configuration.timeoutIntervalForRequest = Self.patience
        configuration.timeoutIntervalForResource = longestWait
        let session = URLSession(configuration: configuration)
        defer { session.finishTasksAndInvalidate() }

        var request = URLRequest(url: address)
        request.httpMethod = "HEAD"
        guard let (_, response) = try? await session.data(for: request),
              (response as? HTTPURLResponse)?.statusCode == 200,
              let page = response.url, page.scheme == address.scheme, page.host() == address.host(),
              page.deletingLastPathComponent().lastPathComponent == "tag" else { return nil }
        return AppVersion(page.lastPathComponent)
    }
}
