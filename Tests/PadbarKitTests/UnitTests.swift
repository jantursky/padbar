import CryptoKit
import Foundation
import Network
import Testing
@testable import PadbarKit

@Suite struct FramingTests {
    @Test(arguments: [0, 1, 127, 128, 16_384])
    func roundTripsHoweverChunksArrive(length: Int) throws {
        let payload = Data(repeating: 7, count: length)
        let stream = Framing.frame(payload) + Framing.frame(Data([1]))
        var decoder = Framing.Decoder()
        var messages: [Data] = []
        for byte in stream { messages += try decoder.append(Data([byte])) }
        #expect(messages == [payload, Data([1])])
    }

    @Test func rejectsAbsurdLengths() {
        var decoder = Framing.Decoder()
        #expect(throws: PadbarError.malformedMessage) { try decoder.append(Data([0xFF, 0xFF, 0xFF, 0xFF, 0x7F])) }
    }
}

@Suite struct ProtobufTests {
    @Test func encodesAKeyPressAsTheTVExpects() throws {
        let data = try RemoteProtocolHandler.key(.home, press: .short).serializedData()
        // field 10 { key_code: 3, direction: SHORT }
        #expect([UInt8](data) == [0x52, 0x04, 0x08, 0x03, 0x10, 0x03])
    }

    @Test func decodesAPingRequest() throws {
        let message = try Padbar_Remote_RemoteMessage(serializedBytes: Data([0x42, 0x02, 0x08, 0x19]))
        #expect(message.pingRequest.val1 == 25)
    }
}

@Suite struct PairingSecretTests {
    private let client = RSAPublicKey(modulus: Data([0xC1, 0x02]), exponent: Data([1, 0, 1]))
    private let server = RSAPublicKey(modulus: Data([0xD3, 0x04]), exponent: Data([1, 0, 1]))

    @Test func hashesBothKeysAndTheNonce() throws {
        let input = Data([0xC1, 0x02, 1, 0, 1, 0xD3, 0x04, 1, 0, 1, 0x12, 0x34])
        let expected = Data(SHA256.hash(data: input))
        let code = String(format: "%02x1234", expected.first!)
        #expect(try PairingSecret.make(code: code, client: client, server: server) == expected)
    }

    @Test(arguments: ["", "12345", "1234567", "zzzzzz", "+12345"])
    func rejectsMalformedCodes(code: String) {
        #expect(throws: PadbarError.wrongCode) { try PairingSecret.make(code: code, client: client, server: server) }
    }

    @Test func readsModulusAndExponentWithoutSignBytes() throws {
        let der = Data([0x30, 0x0A, 0x02, 0x03, 0x00, 0xC1, 0x02, 0x02, 0x03, 0x01, 0x00, 0x01])
        #expect(try RSAPublicKey(pkcs1: der) == client)
        #expect(throws: PadbarError.self) { try RSAPublicKey(pkcs1: Data([0x30, 0x0A, 0x02])) }
    }
}

@Suite struct ProtocolHandlerTests {
    private func configure(features: Int32) -> Padbar_Remote_RemoteMessage {
        var message = Padbar_Remote_RemoteMessage()
        message.configure.code1 = features
        return message
    }

    @Test func offersOnlyFeaturesTheTVHas() {
        var handler = RemoteProtocolHandler()
        #expect(handler.handle(configure(features: 1 | 2))?.configure.code1 == 3)
    }

    @Test func withoutTextInputTheKeyboardFeatureIsNotOffered() {
        var handler = RemoteProtocolHandler(textInput: false)
        #expect(handler.handle(configure(features: 1 | 2 | 4))?.configure.code1 == 3)
    }

    @Test func typesIntoTheFocusedField() {
        var handler = RemoteProtocolHandler()
        var inject = Padbar_Remote_RemoteMessage()
        inject.imeKeyInject.appInfo.counter = 4
        inject.imeKeyInject.appInfo.appPackage = "com.example"
        inject.imeKeyInject.textFieldStatus.counterField = 9
        _ = handler.handle(inject)
        let edit = handler.text("ab😀").imeBatchEdit
        #expect(edit.imeCounter == 4)
        #expect(edit.fieldCounter == 9)
        #expect(edit.editInfo.first?.textFieldStatus.end == 4)
        #expect(handler.state.currentApp == "com.example")
    }

    @Test func isReadyOnlyAfterStart() {
        var handler = RemoteProtocolHandler()
        #expect(!handler.isReady)
        var start = Padbar_Remote_RemoteMessage()
        start.start = .init()
        _ = handler.handle(start)
        #expect(handler.isReady)
        #expect(handler.state.isOn == false)
    }
}

@Suite struct KeyMappingTests {
    @Test func mapsTheStandardKeys() {
        let mapping = KeyMapping.standard
        #expect(mapping.key(for: 126) == .up)
        #expect(mapping.key(for: 36) == .select)
        #expect(mapping.key(for: 53) == .back)
        #expect(mapping.key(for: 49) == .playPause)
        #expect(mapping.key(for: 0) == nil)
    }

    @Test func canBeChangedAndSaved() throws {
        var mapping = KeyMapping.standard
        mapping.bind(0, to: .home)
        mapping.bind(49, to: nil)
        let copy = try JSONDecoder().decode(KeyMapping.self, from: JSONEncoder().encode(mapping))
        #expect(copy == mapping)
    }

    @Test func keyNamesRoundTrip() {
        for key in RemoteKey.allCases { #expect(RemoteKey(name: key.name) == key) }
        #expect(RemoteKey.fastForward.name == "fast-forward")
    }
}

@Suite struct DeviceTests {
    @Test func updatesAMovedTVInPlaceAndSelectsTheFirst() {
        var list = DeviceList()
        let first = list.upsert(name: "Living room", host: "10.0.0.2")
        list.upsert(name: "Bedroom", host: "10.0.0.3")
        list.upsert(name: "Living room", host: "10.0.0.9")
        #expect(list.devices.count == 2)
        #expect(list.selected?.id == first.id)
        #expect(list.device(matching: "living ROOM")?.host == "10.0.0.9")
        list.remove(id: first.id)
        #expect(list.selected?.name == "Bedroom")
    }

    @Test func savesAndLoads() throws {
        let url = FileManager.default.temporaryDirectory.appendingPathComponent("padbar-\(UUID()).json")
        defer { try? FileManager.default.removeItem(at: url) }
        let store = DeviceStore(url: url)
        #expect(try store.load() == DeviceList())
        var list = DeviceList()
        list.upsert(name: "TV", host: "10.0.0.2")
        try store.save(list)
        #expect(try store.load() == list)
    }

    @Test func turnsPackageNamesIntoStoreLinks() {
        #expect(AppShortcut.url(for: " org.xbmc.kodi ") == "market://launch?id=org.xbmc.kodi")
        #expect(AppShortcut.url(for: "https://www.youtube.com") == "https://www.youtube.com")
    }
}

@Suite struct BackoffTests {
    @Test func doublesUpToTheCap() {
        let backoff = Backoff(initial: 0.5, maximum: 30)
        #expect((0..<4).map(backoff.delay) == [0.5, 1, 2, 4])
        #expect(backoff.delay(attempt: 100) == 30)
    }
}

@Suite struct DescriptionTests {
    @Test func everyErrorSaysWhatHappened() {
        let errors: [PadbarError] = [
            .unreachable("x"), .notPaired, .certificateChanged, .wrongCode, .pairingRejected,
            .timedOut, .connectionClosed, .notConnected, .malformedMessage, .security("x"),
        ]
        #expect(errors.allSatisfy { $0.errorDescription?.isEmpty == false })
    }

    @Test func defaultAppsResolveToLinks() {
        #expect(AppShortcut.defaults.allSatisfy { $0.url.contains("://") })
    }
}

@Suite struct DiscoveryMappingTests {
    private func service(_ name: String) -> NWEndpoint {
        .service(name: name, type: Discovery.serviceType, domain: "local.", interface: nil)
    }

    @Test func sortsServicesByName() {
        let found = Discovery.services([service("SHIELD"), service("Bedroom"), service("Den")])
        #expect(found.map(\.name) == ["Bedroom", "Den", "SHIELD"])
    }

    @Test func dropsEndpointsThatAreNotServices() {
        let address = NWEndpoint.hostPort(host: NWEndpoint.Host("10.0.0.2"), port: 6466)
        #expect(Discovery.services([address, service("SHIELD")]).map(\.name) == ["SHIELD"])
    }

    @Test func emptyInputGivesEmptyList() {
        #expect(Discovery.services([]).isEmpty)
    }

    @Test func keepsOnlySamsungRecordsForTheVolumePath() {
        let entries: [(endpoint: NWEndpoint, manufacturer: String?)] = [
            (service("Q80"), "Samsung"),
            (service("Apple TV"), "Apple"),
            (service("Untagged"), nil),
        ]
        #expect(Discovery.samsungServices(entries).map(\.name) == ["Q80"])
    }

    @Test func namesTheDiscoveredTVAfterItsService() {
        let tv = Discovery.services([service("SHIELD")]).first
        #expect(tv?.id == "SHIELD")
    }
}

@Suite struct DeviceMACTests {
    @Test(arguments: [
        ("AA:BB:CC:DD:EE:FF", "aabbccddeeff"),
        ("aa-bb-cc-dd-ee-ff", "aabbccddeeff"),
        ("aabb.ccdd.eeff", "aabbccddeeff"),
        ("AABBCCDDEEFF", "aabbccddeeff"),
        ("  aa bb cc dd ee ff ", "aabbccddeeff"),
    ])
    func acceptsCommonFormats(text: String, expected: String) {
        #expect(Device.normalizedMAC(text) == expected)
    }

    @Test(arguments: ["", "aa:bb:cc:dd:ee", "aa:bb:cc:dd:ee:ff:00", "gg:bb:cc:dd:ee:ff", "aa:bb:cc:dd:ee:f"])
    func rejectsWhatIsNotAMAC(text: String) {
        #expect(Device.normalizedMAC(text) == nil)
    }

    @Test func oldListDecodesWithoutAMAC() throws {
        let json = #"{"devices":[{"id":"a","name":"SHIELD","host":"10.0.0.2"}],"selectedID":"a"}"#
        let list = try JSONDecoder().decode(DeviceList.self, from: Data(json.utf8))
        #expect(list.devices.first?.mac == nil)
        #expect(list.devices.first?.name == "SHIELD")
    }

    @Test func macRoundTripsThroughTheStore() throws {
        let url = FileManager.default.temporaryDirectory
            .appendingPathComponent("padbar-mac-\(UUID().uuidString)/devices.json")
        defer { try? FileManager.default.removeItem(at: url.deletingLastPathComponent()) }
        let json = #"{"devices":[{"id":"a","name":"SHIELD","host":"10.0.0.2","mac":"aabbccddeeff"}],"selectedID":"a"}"#
        let list = try JSONDecoder().decode(DeviceList.self, from: Data(json.utf8))
        let store = DeviceStore(url: url)
        try store.save(list)
        #expect(try store.load().devices.first?.mac == "aabbccddeeff")
    }
}

@Suite struct WakeOnLANTests {
    @Test func packetIsSixFFThenTheAddressSixteenTimes() throws {
        let packet = try WakeOnLAN.magicPacket(mac: "AA:BB:CC:DD:EE:FF")
        let address: [UInt8] = [0xAA, 0xBB, 0xCC, 0xDD, 0xEE, 0xFF]
        #expect(packet.count == 6 + 16 * 6)
        #expect(Array(packet.prefix(6)) == [UInt8](repeating: 0xFF, count: 6))
        for repeatIndex in 0..<16 {
            let start = 6 + repeatIndex * 6
            #expect(Array(packet[start..<start + 6]) == address)
        }
    }

    @Test func refusesAnInvalidAddressWithoutSending() async {
        await #expect(throws: WakeOnLAN.Failure.invalidMAC) {
            try await WakeOnLAN.send(mac: "not-a-mac", to: "127.0.0.1", port: 9)
        }
    }

    @Test func sendsThePacketAsUDP() async throws {
        let port = UInt16.random(in: 49_152..<60_000)
        let listener = try NWListener(using: .udp, on: NWEndpoint.Port(rawValue: port)!)
        let (received, continuation) = AsyncStream<Data>.makeStream()
        listener.newConnectionHandler = { connection in
            connection.start(queue: .global())
            connection.receiveMessage { data, _, _, _ in
                if let data { continuation.yield(data) }
            }
        }
        listener.start(queue: .global())
        defer { listener.cancel() }

        try await WakeOnLAN.send(mac: "aa:bb:cc:dd:ee:ff", to: "127.0.0.1", port: port)
        var iterator = received.makeAsyncIterator()
        let packet = await iterator.next()
        #expect(packet == (try WakeOnLAN.magicPacket(mac: "aa:bb:cc:dd:ee:ff")))
    }
}

@Suite struct DeviceMACSetterTests {
    @Test func setsAndClearsTheMACOfOneDevice() throws {
        let json = #"{"devices":[{"id":"a","name":"SHIELD","host":"10.0.0.2"},{"id":"b","name":"Q80","host":"10.0.0.3"}]}"#
        var list = try JSONDecoder().decode(DeviceList.self, from: Data(json.utf8))
        list.setMAC("aabbccddeeff", for: "a")
        #expect(list.devices.map(\.mac) == ["aabbccddeeff", nil])
        list.setMAC(nil, for: "a")
        #expect(list.devices.first?.mac == nil)
    }

    @Test func ignoresAnUnknownDevice() throws {
        let json = #"{"devices":[{"id":"a","name":"SHIELD","host":"10.0.0.2"}]}"#
        var list = try JSONDecoder().decode(DeviceList.self, from: Data(json.utf8))
        list.setMAC("aabbccddeeff", for: "missing")
        #expect(list.devices.first?.mac == nil)
    }
}

@Suite struct TextEntryTests {
    private func inject(counter: Int32, fieldCounter: Int32, value: String? = nil) -> Padbar_Remote_RemoteMessage {
        var message = Padbar_Remote_RemoteMessage()
        message.imeKeyInject.appInfo.counter = counter
        message.imeKeyInject.textFieldStatus.counterField = fieldCounter
        if let value { message.imeKeyInject.textFieldStatus.value = value }
        return message
    }

    private func batchEdit(imeCounter: Int32, fieldCounter: Int32) -> Padbar_Remote_RemoteMessage {
        var message = Padbar_Remote_RemoteMessage()
        message.imeBatchEdit.imeCounter = imeCounter
        message.imeBatchEdit.fieldCounter = fieldCounter
        return message
    }

    @Test func latestBatchEditCountersAreSentWithText() {
        var handler = RemoteProtocolHandler()
        _ = handler.handle(inject(counter: 5, fieldCounter: 7))
        _ = handler.handle(batchEdit(imeCounter: 6, fieldCounter: 8))
        let sent = handler.text("x")
        #expect(sent.imeBatchEdit.imeCounter == 6)
        #expect(sent.imeBatchEdit.fieldCounter == 8)
    }

    @Test func insertsAtTheCursorByDefault() {
        var handler = RemoteProtocolHandler()
        let edit = handler.text("ab").imeBatchEdit.editInfo.first
        #expect(edit?.insert == 1)
        #expect(edit?.textFieldStatus.start == 2)
        #expect(edit?.textFieldStatus.end == 2)
        #expect(edit?.textFieldStatus.value == "ab")
    }

    @Test func replaceCoversTheFieldsCurrentValue() {
        var handler = RemoteProtocolHandler()
        _ = handler.handle(inject(counter: 1, fieldCounter: 1, value: "hello"))
        let edit = handler.text("bye", mode: .replace).imeBatchEdit.editInfo.first
        #expect(edit?.insert == 0)
        #expect(edit?.textFieldStatus.start == 0)
        #expect(edit?.textFieldStatus.end == 5)
        #expect(edit?.textFieldStatus.value == "bye")
    }

    @Test func replaceFallsBackToInsertWhenTheValueIsUnknown() {
        var handler = RemoteProtocolHandler()
        let edit = handler.text("bye", mode: .replace).imeBatchEdit.editInfo.first
        #expect(edit?.insert == 1)
        #expect(edit?.textFieldStatus.start == 3)
    }

    @Test func aSecondReplaceCoversTheTextJustSent() {
        var handler = RemoteProtocolHandler()
        _ = handler.handle(inject(counter: 1, fieldCounter: 1, value: "hello"))
        _ = handler.text("bye", mode: .replace)
        let edit = handler.text("hi", mode: .replace).imeBatchEdit.editInfo.first
        #expect(edit?.insert == 0)
        #expect(edit?.textFieldStatus.end == 3)
    }

    @Test func anInsertMakesTheValueUnknownAgain() {
        var handler = RemoteProtocolHandler()
        _ = handler.handle(inject(counter: 1, fieldCounter: 1, value: "hello"))
        _ = handler.text("!")
        let edit = handler.text("bye", mode: .replace).imeBatchEdit.editInfo.first
        #expect(edit?.insert == 1)
    }

    @Test func emptyTextSendsNothing() async throws {
        let pairing = Pairing(identity: try ClientIdentity.generate(commonName: "Test"), serverFingerprint: Data())
        let client = RemoteClient(host: "127.0.0.1", pairing: pairing)
        // Not connected: any real send would throw notConnected, so a quiet return proves nothing was sent.
        try await client.sendText("")
        await #expect(throws: PadbarError.notConnected) {
            try await client.sendText("a")
        }
    }
}

@Suite struct LibraryAPITests {
    @Test func tvKeysHaveTheKeyEventCodes() {
        let expected: [(RemoteKey, Int32, String)] = [
            (.info, 165, "info"),
            (.channelUp, 166, "channel-up"),
            (.channelDown, 167, "channel-down"),
            (.tv, 170, "tv"),
            (.guide, 172, "guide"),
            (.captions, 175, "captions"),
            (.tvInput, 178, "tv-input"),
        ]
        for (key, code, name) in expected {
            #expect(key.rawValue == code)
            #expect(key.name == name)
            #expect(RemoteKey(name: name) == key)
        }
    }

    @Test func refusedConnectionArrivesAsErrorAndStatus() async throws {
        let pairing = Pairing(identity: try ClientIdentity.generate(commonName: "Test"), serverFingerprint: Data())
        // Nothing listens on this loopback port in the test, so the connection is refused.
        let client = RemoteClient(host: "127.0.0.1", port: 1, pairing: pairing)
        let events = await client.events()
        await client.connect()
        var sawError = false
        var sawFailedStatus = false
        let deadline = Date().addingTimeInterval(10)
        for await event in events {
            switch event {
            case .error: sawError = true
            case .status(.failed): sawFailedStatus = true
            default: break
            }
            if (sawError && sawFailedStatus) || Date() > deadline { break }
        }
        await client.disconnect()
        #expect(sawError)
        #expect(sawFailedStatus)
    }
}

@Suite struct PairingImportTests {
    private func validExport() throws -> Data {
        let identity = try ClientIdentity.generate(commonName: "Test")
        return try Pairing(identity: identity, serverFingerprint: Data([9, 9])).exported()
    }

    @Test func rejectsBadBase64() {
        let json = #"{"version":1,"certificate":"not base64!","privateKey":"AAAA","serverFingerprint":"AAAA"}"#
        #expect(throws: (any Error).self) { try Pairing(importing: Data(json.utf8)) }
    }

    @Test func rejectsAnotherVersion() throws {
        var object = try JSONSerialization.jsonObject(with: try validExport()) as? [String: Any] ?? [:]
        object["version"] = 2
        let data = try JSONSerialization.data(withJSONObject: object)
        #expect(throws: PairingImportError.unsupportedVersion(2)) { try Pairing(importing: data) }
    }

    @Test func rejectsABadKey() {
        let json = #"{"version":1,"certificate":"AAAA","privateKey":"AAAA","serverFingerprint":"AAAA"}"#
        #expect(throws: (any Error).self) { try Pairing(importing: Data(json.utf8)) }
    }

    @Test func aValidExportRoundTripsItsFingerprint() throws {
        let pairing = try Pairing(importing: try validExport())
        #expect(pairing.serverFingerprint == Data([9, 9]))
    }
}
