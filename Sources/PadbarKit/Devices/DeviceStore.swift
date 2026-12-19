import Foundation

public struct Device: Codable, Hashable, Sendable, Identifiable {
    public var id: String
    public var name: String
    public var host: String
    /// The TV's network address as 12 lowercase hex digits, needed to wake it. Absent in lists saved before 1.1.
    public var mac: String?

    public init(id: String = UUID().uuidString, name: String, host: String, mac: String? = nil) {
        self.id = id
        self.name = name
        self.host = host
        self.mac = mac
    }

    /// Accepts colons, dashes, dots or spaces between pairs, or none, in any letter case.
    /// Returns 12 lowercase hex digits, or nil when the text is not a MAC address.
    public static func normalizedMAC(_ text: String) -> String? {
        let digits = text.filter { !":-. ".contains($0) }
        guard digits.count == 12, digits.allSatisfy(\.isHexDigit) else { return nil }
        return digits.lowercased()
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

    /// Sets or clears the TV's MAC address. Unknown ids are ignored.
    public mutating func setMAC(_ mac: String?, for id: String) {
        guard let index = devices.firstIndex(where: { $0.id == id }) else { return }
        devices[index].mac = mac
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
