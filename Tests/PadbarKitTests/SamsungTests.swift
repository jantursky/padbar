import Foundation
import Network
import Testing

@testable import PadbarKit

/// A plain WebSocket server that greets like a Samsung TV and records what it receives.
private final class MockSamsung: @unchecked Sendable {
    private let lock = NSLock()
    private var messages: [String] = []
    private var connections: [NWConnection] = []
    private let listener: NWListener
    private let greeting: String

    init(greeting: String) throws {
        self.greeting = greeting
        let parameters = NWParameters.tcp
        parameters.defaultProtocolStack.applicationProtocols.insert(NWProtocolWebSocket.Options(), at: 0)
        listener = try NWListener(using: parameters, on: .any)
    }

    var received: [String] { lock.withLock { messages } }

    func start() async throws -> UInt16 {
        listener.newConnectionHandler = { [weak self] connection in self?.accept(connection) }
        listener.start(queue: .global())
        while listener.port == nil || listener.port?.rawValue == 0 {
            try await Task.sleep(nanoseconds: 10_000_000)
        }
        return listener.port!.rawValue
    }

    func drop() {
        lock.withLock { connections }.forEach { $0.cancel() }
    }

    func stop() {
        drop()
        listener.cancel()
    }

    private func accept(_ connection: NWConnection) {
        lock.withLock { connections.append(connection) }
        connection.stateUpdateHandler = { [weak self] state in
            guard case .ready = state, let self else { return }
            let context = NWConnection.ContentContext(
                identifier: "text", metadata: [NWProtocolWebSocket.Metadata(opcode: .text)])
            connection.send(
                content: Data(self.greeting.utf8), contentContext: context, completion: .idempotent)
            self.receive(connection)
        }
        connection.start(queue: .global())
    }

    private func receive(_ connection: NWConnection) {
        connection.receiveMessage { [weak self] data, _, _, error in
            guard let self, error == nil, let data, !data.isEmpty else { return }
            lock.withLock { self.messages.append(String(decoding: data, as: UTF8.self)) }
            self.receive(connection)
        }
    }
}

private func remote(port: UInt16, token: String? = nil) -> SamsungRemote {
    SamsungRemote(credentials: SamsungCredentials(token: token), timeout: 5) { _ in
        URL(string: "ws://127.0.0.1:\(port)/")
    }
}

private func wait(for count: Int, on tv: MockSamsung) async throws {
    for _ in 0..<200 where tv.received.count < count {
        try await Task.sleep(nanoseconds: 10_000_000)
    }
}

@Suite struct SamsungTests {
    @Test func buildsTheAddressWithNameAndToken() throws {
        let url = try #require(SamsungMessages.url(host: "10.0.0.2", token: "42"))
        #expect(
            url.absoluteString
                == "wss://10.0.0.2:8002/api/v2/channels/samsung.remote.control?name=UGFkYmFy&token=42")
        #expect(SamsungMessages.url(host: "10.0.0.2", token: nil)?.query == "name=UGFkYmFy")
    }

    @Test func readsTheGreeting() {
        let accepted = #"{"event":"ms.channel.connect","data":{"token":"7"}}"#
        #expect(SamsungMessages.reply(accepted) == .accepted(token: "7"))
        #expect(SamsungMessages.reply(#"{"event":"ms.channel.unauthorized"}"#) == .refused)
        #expect(SamsungMessages.reply(#"{"event":"ed.edenTV.update"}"#) == .other)
        #expect(SamsungMessages.reply("junk") == .other)
    }

    @Test func mapsOnlyVolumeKeys() {
        #expect(SamsungMessages.key(.volumeUp, press: .short)?.contains("\"Click\"") == true)
        #expect(SamsungMessages.key(.volumeDown, press: .down)?.contains("KEY_VOLDOWN") == true)
        #expect(SamsungMessages.key(.mute, press: .up)?.contains("\"Release\"") == true)
        #expect(SamsungMessages.key(.home, press: .short) == nil)
    }

    @Test func sendsKeysAfterTheTVAllowsAndReconnects() async throws {
        let tv = try MockSamsung(greeting: #"{"event":"ms.channel.connect","data":{"token":"99"}}"#)
        let samsung = remote(port: try await tv.start())
        defer { tv.stop() }

        try await samsung.connect()
        #expect(await samsung.credentials.token == "99")
        try await samsung.send(.volumeUp)
        try await samsung.send(.home)
        try await wait(for: 1, on: tv)
        #expect(tv.received.count == 1)

        await samsung.disconnect()
        try await samsung.send(.mute)
        try await wait(for: 2, on: tv)
        #expect(tv.received.last?.contains("KEY_MUTE") == true)
        await samsung.disconnect()
    }

    @Test func reportsARefusal() async throws {
        let tv = try MockSamsung(greeting: #"{"event":"ms.channel.unauthorized"}"#)
        let samsung = remote(port: try await tv.start(), token: "old")
        defer { tv.stop() }

        await #expect(throws: PadbarError.volumeRefused) { try await samsung.send(.volumeUp) }
    }

    @Test func reportsAnUnreachableTV() async {
        let samsung = remote(port: 1)
        await #expect(throws: PadbarError.self) { try await samsung.connect() }
    }

    @Test func pinsTheFirstCertificate() {
        let trust = PinnedTrust(nil)
        #expect(trust.accepts(Data([1])))
        #expect(trust.accepts(Data([1])))
        #expect(!trust.accepts(Data([2])))
        #expect(trust.fingerprint?.count == 32)
    }
}
