import Foundation

public struct Device: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var host: String

    public init(id: String = UUID().uuidString, name: String, host: String) {
        self.id = id
        self.name = name
        self.host = host
    }
}

/// The saved device list.
public struct DeviceList: Codable, Equatable, Sendable {
    public private(set) var devices: [Device] = []
    public var selectedID: String?

    public init() {}

    public var selected: Device? {
        devices.first { $0.id == selectedID } ?? devices.first
    }

    /// Matches by name first, so a TV that moved to a new address is updated in place.
    @discardableResult
    public mutating func upsert(name: String, host: String) -> Device {
        if let index = devices.firstIndex(where: { $0.name == name })
            ?? devices.firstIndex(where: { $0.host == host })
        {
            devices[index].name = name
            devices[index].host = host
            return devices[index]
        }
        let device = Device(name: name, host: host)
        devices.append(device)
        if selectedID == nil { selectedID = device.id }
        return device
    }

    public mutating func remove(id: String) {
        devices.removeAll { $0.id == id }
        if selectedID == id { selectedID = devices.first?.id }
    }

    /// Finds a device by id, name or address.
    public func device(matching query: String) -> Device? {
        devices.first { $0.id == query || $0.host == query }
            ?? devices.first { $0.name.caseInsensitiveCompare(query) == .orderedSame }
    }
}

public struct DeviceStore: Sendable {
    public let url: URL

    public init(url: URL = DeviceStore.defaultURL) {
        self.url = url
    }

    public static var defaultURL: URL {
        FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask)[0]
            .appendingPathComponent("Padbar/devices.json")
    }

    public func load() throws -> DeviceList {
        guard FileManager.default.fileExists(atPath: url.path) else { return DeviceList() }
        return try JSONDecoder().decode(DeviceList.self, from: Data(contentsOf: url))
    }

    public func save(_ list: DeviceList) throws {
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try JSONEncoder().encode(list).write(to: url, options: .atomic)
    }
}
