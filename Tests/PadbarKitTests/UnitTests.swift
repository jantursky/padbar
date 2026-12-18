import CryptoKit
import Foundation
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
