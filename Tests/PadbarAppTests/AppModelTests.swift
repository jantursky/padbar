import Foundation
import Network
import PadbarKit
import Testing
@testable import Padbar
@testable import PadbarKit

/// Hands out canned discovery results and resolves names to addresses, without Bonjour.
final class FakeDiscovery: DiscoveryProviding {
    var browseResults: [[DiscoveredTV]] = []
    var hosts: [String: String] = [:]

    func browse() -> AsyncThrowingStream<[DiscoveredTV], Error> {
        let results = browseResults
        return AsyncThrowingStream { continuation in
            results.forEach { continuation.yield($0) }
            continuation.finish()
        }
    }

    func browseSamsung() -> AsyncStream<[DiscoveredTV]> {
        AsyncStream { $0.finish() }
    }

    func resolveHost(_ tv: DiscoveredTV) async throws -> String {
        guard let host = hosts[tv.name] else { throw PadbarError.timedOut }
        return host
    }
}

/// Stands in for a live session. Tests push events in and read back what the model did.
final class FakeRemote: RemoteProviding, @unchecked Sendable {
    let host: String
    private(set) var disconnected = false
    private(set) var sent: [RemoteKey] = []
    private let events: AsyncStream<RemoteEvent>
    private let continuation: AsyncStream<RemoteEvent>.Continuation

    init(host: String) {
        self.host = host
        (events, continuation) = AsyncStream.makeStream()
    }

    func connect() async {}

    func disconnect() async {
        disconnected = true
        continuation.finish()
    }

    func events() async -> AsyncStream<RemoteEvent> { events }

    func send(_ key: RemoteKey, press: KeyAction) async throws { sent.append(key) }
    func sendText(_ text: String, mode: TextEditMode) async throws {}
    func open(link: String) async throws {}

    func emit(_ event: RemoteEvent) { continuation.yield(event) }
}

/// Keeps every remote the model creates, in order.
final class RemoteFactory {
    private(set) var made: [FakeRemote] = []

    func make(host: String, _: Pairing) -> RemoteProviding {
        let remote = FakeRemote(host: host)
        made.append(remote)
        return remote
    }
}

/// Records the MAC addresses Wake on LAN was asked to send to.
final class WakeRecorder: @unchecked Sendable {
    private(set) var sent: [String] = []

    func send(_ mac: String) async throws {
        sent.append(mac)
    }
}

@MainActor
@Suite struct AppModelTests {
    private let shield = Device(id: "shield-id", name: "SHIELD", host: "10.0.0.2")

    /// A temporary device file holding one saved TV, and a model wired to fakes.
    private func makeModel(
        discovery: FakeDiscovery = FakeDiscovery(),
        identities: IdentityStore = MemoryIdentityStore(),
        factory: RemoteFactory = RemoteFactory()
    ) throws -> (AppModel, RemoteFactory, URL) {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("padbar-tests-\(UUID().uuidString)/devices.json")
        // Written by hand so the device id is known: upsert would pick a random one.
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        let json = #"{"devices":[{"id":"shield-id","name":"SHIELD","host":"10.0.0.2"}],"selectedID":"shield-id"}"#
        try Data(json.utf8).write(to: url)
        let store = DeviceStore(url: url)
        let model = AppModel(
            discovery: discovery,
            store: store,
            identities: identities,
            makeRemote: { host, pairing, _ in factory.make(host: host, pairing) }
        )
        model.loadDevices()
        return (model, factory, url)
    }

    private func pairing() throws -> Pairing {
        Pairing(identity: try ClientIdentity.generate(commonName: "Test"), serverFingerprint: Data([1, 2, 3]))
    }

    /// Waits for background tasks to reach a state, without waiting forever.
    private func eventually(_ condition: () -> Bool) async {
        for _ in 0..<200 where !condition() {
            try? await Task.sleep(nanoseconds: 10_000_000)
        }
    }

    @Test func connectWithoutPairingReportsNotPaired() throws {
        let (model, factory, url) = try makeModel()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        model.connect()
        #expect(model.status == .failed(.notPaired))
        #expect(factory.made.isEmpty)
    }

    @Test func connectedSessionUpdatesStatusAndState() async throws {
        let identities = MemoryIdentityStore()
        try identities.save(try pairing(), for: shield.id)
        let factory = RemoteFactory()
        let (model, _, url) = try makeModel(identities: identities, factory: factory)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.connect()
        await eventually { factory.made.count == 1 }
        #expect(factory.made.count == 1)
        guard let remote = factory.made.first else { return }
        #expect(remote.host == "10.0.0.2")

        remote.emit(.status(.connected))
        await eventually { model.status == .connected }
        #expect(model.status == .connected)
    }

    @Test func reconnectAfterWakeDropsTheOldLink() async throws {
        let identities = MemoryIdentityStore()
        try identities.save(try pairing(), for: shield.id)
        let factory = RemoteFactory()
        let (model, _, url) = try makeModel(identities: identities, factory: factory)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.connect()
        await eventually { factory.made.count == 1 }
        model.connect()
        await eventually { factory.made.count == 2 }

        #expect(factory.made.count == 2)
        guard factory.made.count == 2 else { return }
        let (old, new) = (factory.made[0], factory.made[1])
        await eventually { old.disconnected }
        #expect(old.disconnected)
        #expect(!new.disconnected)
    }

    @Test func movedTVIsUpdatedInPlaceWhenFound() async throws {
        let discovery = FakeDiscovery()
        discovery.browseResults = [[DiscoveredTV(name: "SHIELD", endpoint: .hostPort(host: NWEndpoint.Host("10.0.0.9"), port: 6466))]]
        discovery.hosts = ["SHIELD": "10.0.0.9"]
        let (model, _, url) = try makeModel(discovery: discovery)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.browse()
        await eventually { model.selected?.host == "10.0.0.9" }

        #expect(model.selected?.id == shield.id)
        #expect(model.selected?.host == "10.0.0.9")
        #expect(model.list.devices.count == 1)
    }

    @Test func unpairedListLeavesOutSavedTVs() async throws {
        let discovery = FakeDiscovery()
        let endpoint = NWEndpoint.hostPort(host: NWEndpoint.Host("10.0.0.5"), port: 6466)
        discovery.browseResults = [
            [
                DiscoveredTV(name: "SHIELD", endpoint: endpoint),
                DiscoveredTV(name: "Bedroom", endpoint: endpoint),
            ]
        ]
        let (model, _, url) = try makeModel(discovery: discovery)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.browse()
        await eventually { model.discovered.count == 2 }

        #expect(model.unpaired.map(\.name) == ["Bedroom"])
    }

    @Test func wakeWithoutAMACSendsNothing() throws {
        let recorder = WakeRecorder()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("padbar-tests-\(UUID().uuidString)/devices.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"devices":[{"id":"shield-id","name":"SHIELD","host":"10.0.0.2"}],"selectedID":"shield-id"}"#.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = AppModel(
            discovery: FakeDiscovery(),
            store: DeviceStore(url: url),
            identities: MemoryIdentityStore(),
            makeRemote: { host, pairing, _ in RemoteFactory().make(host: host, pairing) },
            wakeSender: { try await recorder.send($0) }
        )
        model.loadDevices()

        model.wakeSelected()
        #expect(model.errorMessage != nil)
        #expect(recorder.sent.isEmpty)
    }

    @Test func urlCommandsWaitForTheConnectionAndKeepTheirOrder() async throws {
        let identities = MemoryIdentityStore()
        try identities.save(try pairing(), for: shield.id)
        let factory = RemoteFactory()
        let (model, _, url) = try makeModel(identities: identities, factory: factory)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        // Arrives before the app has connected, as when the URL launches it.
        model.open(try #require(URL(string: "padbar://key/volume-up")))
        model.open(try #require(URL(string: "padbar://key/mute")))
        model.connect()
        await eventually { factory.made.count == 1 }
        let remote = try #require(factory.made.first)
        #expect(remote.sent.isEmpty)

        remote.emit(.status(.connected))
        await eventually { remote.sent.count == 2 }
        #expect(remote.sent == [.volumeUp, .mute])
    }

    @Test func urlCommandGivesUpWithoutAConnection() async throws {
        let (model, _, url) = try makeModel()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.open(try #require(URL(string: "padbar://key/home")), timeout: 0.1)
        await eventually { model.errorMessage != nil }
        #expect(model.errorMessage == PadbarError.notConnected.localizedDescription)
    }

    @Test func unknownURLIsReported() throws {
        let (model, _, url) = try makeModel()
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }

        model.open(try #require(URL(string: "padbar://key/louder")))
        #expect(model.errorMessage?.contains("padbar://key/louder") == true)
    }

    @Test func wakeSendsTheSavedMAC() async throws {
        let recorder = WakeRecorder()
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("padbar-tests-\(UUID().uuidString)/devices.json")
        try FileManager.default.createDirectory(at: url.deletingLastPathComponent(), withIntermediateDirectories: true)
        try Data(#"{"devices":[{"id":"shield-id","name":"SHIELD","host":"10.0.0.2"}],"selectedID":"shield-id"}"#.utf8).write(to: url)
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let model = AppModel(
            discovery: FakeDiscovery(),
            store: DeviceStore(url: url),
            identities: MemoryIdentityStore(),
            makeRemote: { host, pairing, _ in RemoteFactory().make(host: host, pairing) },
            wakeSender: { try await recorder.send($0) }
        )
        model.loadDevices()
        model.setMAC("aabbccddeeff", for: "shield-id")

        model.wakeSelected()
        await eventually { !recorder.sent.isEmpty }
        #expect(recorder.sent == ["aabbccddeeff"])
    }
}
