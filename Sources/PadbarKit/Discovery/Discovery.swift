import Foundation
import Network

public struct DiscoveredTV: Hashable, Sendable, Identifiable {
    /// The Bonjour instance name, which the TV keeps across address changes.
    public let name: String
    public let endpoint: NWEndpoint

    public var id: String { name }
}

public enum Discovery {
    public static let serviceType = "_androidtvremote2._tcp"

    /// Keeps the Bonjour services and sorts them by name, the order the list shows.
    static func services(_ endpoints: [NWEndpoint]) -> [DiscoveredTV] {
        endpoints.compactMap { endpoint -> DiscoveredTV? in
            guard case .service(let name, _, _, _) = endpoint else { return nil }
            return DiscoveredTV(name: name, endpoint: endpoint)
        }
        .sorted { $0.name < $1.name }
    }

    /// Keeps the AirPlay services whose record names Samsung as the maker.
    static func samsungServices(_ entries: [(endpoint: NWEndpoint, manufacturer: String?)]) -> [DiscoveredTV] {
        services(entries.filter { $0.manufacturer == "Samsung" }.map(\.endpoint))
    }
}
