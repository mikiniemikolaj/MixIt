struct OutputChoice: Codable, Equatable {
    let uid: String
    let name: String
    let symbol: String

    init(_ device: OutputDevice) {
        uid = device.uid
        name = device.name
        symbol = device.symbol
    }
}
