import PadbarKit

/// Where `AppModel` finds TVs. The live value forwards to PadbarKit's Bonjour browser.
protocol DiscoveryProviding {
    func browse() -> AsyncThrowingStream<[DiscoveredTV], Error>
    func browseSamsung() -> AsyncStream<[DiscoveredTV]>
    func resolveHost(_ tv: DiscoveredTV) async throws -> String
}

/// The remote session `AppModel` drives. `RemoteClient` conforms as it is.
protocol RemoteProviding: AnyObject, Sendable {
    func connect() async
    func disconnect() async
    func events() async -> AsyncStream<RemoteEvent>
    func send(_ key: RemoteKey, press: KeyAction) async throws
    func sendText(_ text: String, mode: TextEditMode) async throws
    func open(link: String) async throws
}

extension RemoteClient: RemoteProviding {}

/// Forwards to PadbarKit's `Discovery`.
struct LiveDiscovery: DiscoveryProviding {
    func browse() -> AsyncThrowingStream<[DiscoveredTV], Error> { Discovery.browse() }
    func browseSamsung() -> AsyncStream<[DiscoveredTV]> { Discovery.browseSamsung() }
    func resolveHost(_ tv: DiscoveredTV) async throws -> String { try await Discovery.resolveHost(tv) }
}
