import Foundation
import Testing
@testable import PadbarKit

private let tvIdentity = try! ClientIdentity.generate(commonName: "atvremote/mock/mock/Mock TV/00:11:22:33:44:55")
private let macIdentity = try! ClientIdentity.generate(commonName: "Padbar")

private func pairing() throws -> Pairing {
    Pairing(identity: macIdentity, serverFingerprint: try RSAPublicKey(certificate: tvIdentity.certificate).fingerprint)
}

private func connected(to tv: MockTV, backoff: Backoff = Backoff(initial: 0.05), idleTimeout: Double = 16) async throws -> RemoteClient {
    let client = RemoteClient(host: "127.0.0.1", port: tv.port, pairing: try pairing(), backoff: backoff, idleTimeout: idleTimeout)
    try await client.waitUntilConnected()
    return client
}

@Suite struct PairingFlow {
    @Test func pairsWithTheCodeFromTheScreen() async throws {
        let tv = try await MockTV(mode: .pairing, identity: tvIdentity)
        defer { tv.stop() }
        let session = try await PairingSession.start(host: "127.0.0.1", port: tv.port, identity: macIdentity, clientName: "Test")
        let result = try await session.finish(code: tv.code.lowercased())
        #expect(result.serverFingerprint == (try pairing().serverFingerprint))
    }

    @Test func rejectsAMistypedCodeAndAllowsAnotherTry() async throws {
        let tv = try await MockTV(mode: .pairing, identity: tvIdentity)
        defer { tv.stop() }
        let session = try await PairingSession.start(host: "127.0.0.1", port: tv.port, identity: macIdentity, clientName: "Test")
        let wrongCheck = tv.code.hasPrefix("00") ? "01ABCD" : "00ABCD"
        await #expect(throws: PadbarError.wrongCode) { try await session.finish(code: wrongCheck) }
        _ = try await session.finish(code: tv.code)
    }
}

@Suite struct RemoteFlow {
    @Test func connectsAndSendsKeysTextAndLinks() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let client = try await connected(to: tv)
        #expect(await client.state.model == "Mock TV")
        #expect(await client.state.isOn == true)

        try await client.send(.home)
        try await client.send(.select, press: .down)
        try await client.sendText("héllo")
        try await client.open(link: "https://example.com")

        #expect(await eventually { tv.received.contains { $0.hasAppLinkLaunchRequest } })
        let keys = tv.received.filter(\.hasKeyInject).map(\.keyInject)
        #expect(keys.map(\.keyCode) == [3, 23])
        #expect(keys.map(\.direction) == [.short, .startLong])
        #expect(tv.received.first(where: \.hasImeBatchEdit)?.imeBatchEdit.editInfo.first?.textFieldStatus.value == "héllo")
        await client.disconnect()
    }

    @Test func answersPingsAndReportsVolume() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let client = try await connected(to: tv)

        var ping = Padbar_Remote_RemoteMessage()
        ping.pingRequest.val1 = 42
        tv.send(ping)
        var volume = Padbar_Remote_RemoteMessage()
        volume.setVolumeLevel.volumeLevel = 7
        volume.setVolumeLevel.volumeMax = 15
        tv.send(volume)

        #expect(await eventually { tv.received.contains { $0.hasPingResponse && $0.pingResponse.val1 == 42 } })
        #expect(await eventually { await client.state.volume == Volume(level: 7, maximum: 15, muted: false) })
        await client.disconnect()
    }

    @Test func reconnectsAfterTheTVDropsTheLink() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let client = try await connected(to: tv)
        tv.dropConnections()
        #expect(await eventually { tv.received.filter(\.hasConfigure).count == 2 })
        #expect(await eventually { await client.status == .connected })
        await client.disconnect()
    }

    @Test func treatsSilenceAsADeadLink() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let client = try await connected(to: tv, idleTimeout: 0.3)
        #expect(await eventually { tv.received.filter(\.hasConfigure).count >= 2 })
        await client.disconnect()
    }

    @Test func refusesAChangedServerCertificate() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let stale = Pairing(identity: macIdentity, serverFingerprint: Data(repeating: 0, count: 32))
        let client = RemoteClient(host: "127.0.0.1", port: tv.port, pairing: stale)
        await #expect(throws: PadbarError.certificateChanged) { try await client.waitUntilConnected() }
    }

    @Test func asksForPairingWhenTheTVRejectsTheClient() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity, trusted: tvIdentity.certificateDER)
        defer { tv.stop() }
        let client = RemoteClient(host: "127.0.0.1", port: tv.port, pairing: try pairing())
        await #expect(throws: PadbarError.notPaired) { try await client.waitUntilConnected() }
    }

    @Test func aTimedOutWaitLeavesOtherObserversRunning() async throws {
        let client = RemoteClient(host: "127.0.0.1", port: 1, pairing: try pairing(), backoff: Backoff(initial: 0.05))
        let other = await client.events()
        let listener = Task {
            var count = 0
            for await _ in other { count += 1 }
            return count
        }
        await #expect(throws: PadbarError.self) { try await client.waitUntilConnected(timeout: 0.3) }
        try await Task.sleep(nanoseconds: 100_000_000)
        listener.cancel()
        #expect(await listener.value > 2)
        await client.disconnect()
    }

    @Test func commandsNeedAConnection() async throws {
        let client = RemoteClient(host: "127.0.0.1", port: 1, pairing: try pairing())
        await #expect(throws: PadbarError.notConnected) { try await client.send(.home) }
    }
}

@Suite struct PairingExportFlow {
    @Test func importedPairingReconnectsWithoutPairingAgain() async throws {
        let tv = try await MockTV(mode: .remote, identity: tvIdentity)
        defer { tv.stop() }
        let imported = try Pairing(importing: try pairing().exported())
        let client = RemoteClient(host: "127.0.0.1", port: tv.port, pairing: imported, backoff: Backoff(initial: 0.05))
        try await client.waitUntilConnected()
        #expect(await client.state.model == "Mock TV")
        await client.disconnect()
    }
}
