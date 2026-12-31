import AppKit
import PadbarKit
import SwiftUI

@MainActor
final class AppModel: ObservableObject {
    enum PairingStep: Equatable {
        case idle
        case connecting(String)
        case enterCode(String)
    }

    @Published private(set) var list = DeviceList()
    @Published private(set) var discovered: [DiscoveredTV] = []
    @Published private(set) var status: ConnectionStatus = .disconnected
    @Published private(set) var state = RemoteState()
    @Published private(set) var pairingStep: PairingStep = .idle
    @Published var errorMessage: String?
    /// Keys to light up in the remote, however they were pressed.
    @Published private(set) var litKeys: Set<RemoteKey> = []

    @Published private(set) var samsungTVs: [DiscoveredTV] = []
    @Published private(set) var volumeNote: String?

    let preferences = Preferences()
    private var samsung: SamsungRemote?
    private var volumeQueue: Task<Void, Never>?

    private let store: DeviceStore
    private let identities: IdentityStore
    private let discovery: DiscoveryProviding
    private let makeRemote: (String, Pairing, Bool) -> RemoteProviding
    private let wakeSender: (String) async throws -> Void
    private var client: RemoteProviding?
    private var observation: Task<Void, Never>?
    private var pairing: (session: PairingSession, name: String, host: String)?
    private lazy var remoteMode = RemoteModeController(model: self)
    private lazy var settings = SettingsWindowController(model: self)
    private var hotKey: HotKey?
    /// Commands are chained so that a key's release never overtakes its press.
    private var queue: Task<Void, Never>?
    /// Commands from outside wait their turn here, so two in a row keep their order.
    private var externalQueue: Task<Void, Error>?

    /// The defaults use the live Mac services. Tests pass fakes instead.
    init(
        discovery: DiscoveryProviding = LiveDiscovery(),
        store: DeviceStore = DeviceStore(),
        identities: IdentityStore = KeychainIdentityStore(),
        makeRemote: @escaping (String, Pairing, Bool) -> RemoteProviding = {
            RemoteClient(host: $0, pairing: $1, textInput: $2)
        },
        wakeSender: @escaping (String) async throws -> Void = { try await WakeOnLAN.send(mac: $0) }
    ) {
        self.discovery = discovery
        self.store = store
        self.identities = identities
        self.makeRemote = makeRemote
        self.wakeSender = wakeSender
    }

    var selected: Device? { list.selected }

    /// Discovered TVs that are not saved yet.
    var unpaired: [DiscoveredTV] {
        discovered.filter { tv in !list.devices.contains { $0.name == tv.name } }
    }

    func start() {
        loadDevices()
        registerHotKey()
        browse()
        browseSamsung()
        connect()

        let center = NSWorkspace.shared.notificationCenter
        center.addObserver(forName: NSWorkspace.willSleepNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.disconnect() }
        }
        center.addObserver(forName: NSWorkspace.didWakeNotification, object: nil, queue: .main) { [weak self] _ in
            MainActor.assumeIsolated { self?.connect() }
        }
    }

    // MARK: Devices

    func loadDevices() {
        perform { self.list = try self.store.load() }
    }

    func select(_ device: Device) {
        list.selectedID = device.id
        save()
        connect()
    }

    /// Sends a Wake-on-LAN packet to the selected TV. Sends nothing when the TV has no MAC address.
    func wakeSelected() {
        guard let mac = selected?.mac else {
            errorMessage = "Add the TV's MAC address in Settings to wake it."
            return
        }
        let send = wakeSender
        Task {
            do {
                try await send(mac)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    func setMAC(_ mac: String?, for id: String) {
        list.setMAC(mac, for: id)
        save()
    }

    func forget(_ device: Device) {
        perform { try self.identities.removePairing(for: device.id) }
        list.remove(id: device.id)
        save()
        connect()
    }

    private func save() {
        perform { try self.store.save(self.list) }
    }

    func browse() {
        Task {
            do {
                for try await found in discovery.browse() {
                    discovered = found
                    await followAddressChanges(found)
                }
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func followAddressChanges(_ found: [DiscoveredTV]) async {
        for tv in found {
            guard let device = list.devices.first(where: { $0.name == tv.name }),
                let host = try? await discovery.resolveHost(tv),
                host != device.host
            else { continue }
            list.upsert(name: tv.name, host: host)
            save()
            if device.id == selected?.id { connect() }
        }
    }

    // MARK: Connection

    func connect() {
        disconnect()
        guard let device = selected else { return }
        do {
            guard let stored = try identities.pairing(for: device.id) else {
                status = .failed(.notPaired)
                return
            }
            let client = makeRemote(device.host, stored, preferences.textInput)
            self.client = client
            observation = Task {
                await client.connect()
                for await event in await client.events() {
                    if Task.isCancelled { return }
                    switch event {
                    case .status(let new): status = new
                    case .state(let new): state = new
                    case .error: break  // The same failure arrives as .status(.failed) above.
                    }
                }
            }
        } catch {
            errorMessage = error.localizedDescription
        }
    }

    private func disconnect() {
        observation?.cancel()
        if let old = client {
            Task { await old.disconnect() }
        }
        client = nil
        status = .disconnected
        state = RemoteState()
    }

    // MARK: Commands

    func press(_ key: RemoteKey, _ press: KeyAction = .short) {
        light(key, press)
        if usesVolumeTV(key) {
            return sendVolume(key, press)
        }
        enqueue { try await $0.send(key, press: press) }
    }

    // MARK: Commands from outside: URLs, Shortcuts and voice

    /// Handles `padbar://key/<name>`, with the same key names as `padbarctl`.
    func open(_ url: URL, timeout: TimeInterval = 10) {
        guard url.scheme?.lowercased() == "padbar", url.host?.lowercased() == "key",
            let key = RemoteKey(name: url.lastPathComponent)
        else {
            errorMessage = "Padbar does not understand \(url.absoluteString)."
            return
        }
        pressWhenConnected(key, timeout: timeout)
    }

    /// Presses `key` once the TV can take it. Such a command can be what launched the app, so the
    /// connection gets time to come up. The task throws when it does not.
    @discardableResult
    func pressWhenConnected(_ key: RemoteKey, timeout: TimeInterval = 10) -> Task<Void, Error> {
        let previous = externalQueue
        let task = Task {
            _ = await previous?.result
            let deadline = Date().addingTimeInterval(timeout)
            while status != .connected, !usesVolumeTV(key), Date() < deadline {
                try await Task.sleep(nanoseconds: 50_000_000)
            }
            guard status == .connected || usesVolumeTV(key) else {
                errorMessage = PadbarError.notConnected.localizedDescription
                throw PadbarError.notConnected
            }
            press(key)
        }
        externalQueue = task
        return task
    }

    // MARK: Volume through a Samsung TV

    private func usesVolumeTV(_ key: RemoteKey) -> Bool {
        preferences.volumeTV != nil && [.volumeUp, .volumeDown, .mute].contains(key)
    }

    private func browseSamsung() {
        Task {
            for await found in discovery.browseSamsung() {
                samsungTVs = found
                // Follow the TV when its address changes.
                if let current = preferences.volumeTV, let tv = found.first(where: { $0.name == current.name }),
                    let host = try? await discovery.resolveHost(tv), host != current.host
                {
                    preferences.volumeTV?.host = host
                    samsung = nil
                }
            }
        }
    }

    func chooseVolumeTV(named name: String?) {
        let old = samsung
        samsung = nil
        volumeNote = nil
        Task { await old?.disconnect() }
        guard let name, let tv = samsungTVs.first(where: { $0.name == name }) else {
            preferences.volumeTV = nil
            return
        }
        Task {
            do {
                preferences.volumeTV = VolumeTV(name: name, host: try await discovery.resolveHost(tv))
                volumeNote = "Choose Allow on the TV if it asks."
                guard let remote = volumeRemote() else { return }
                try await remote.connect()
                SamsungKeychain.save(await remote.credentials, for: name)
                volumeNote = "Connected"
            } catch {
                volumeNote = error.localizedDescription
            }
        }
    }

    private func volumeRemote() -> SamsungRemote? {
        guard let tv = preferences.volumeTV else { return nil }
        if samsung == nil {
            samsung = SamsungRemote(host: tv.host, credentials: SamsungKeychain.load(tv.name))
        }
        return samsung
    }

    private func sendVolume(_ key: RemoteKey, _ press: KeyAction) {
        guard let remote = volumeRemote(), let name = preferences.volumeTV?.name else { return }
        let previous = volumeQueue
        volumeQueue = Task {
            await previous?.value
            do {
                try await remote.send(key, press: press)
                SamsungKeychain.save(await remote.credentials, for: name)
                errorMessage = nil
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    private func light(_ key: RemoteKey, _ press: KeyAction) {
        guard press != .up else {
            litKeys.remove(key)
            return
        }
        litKeys.insert(key)
        guard press == .short else { return }
        Task {
            try? await Task.sleep(nanoseconds: 220_000_000)
            litKeys.remove(key)
        }
    }

    /// The TV learns what the remote can do only while connecting, so a change reconnects.
    func setTextInput(_ enabled: Bool) {
        preferences.textInput = enabled
        connect()
    }

    func type(_ text: String) {
        enqueue { try await $0.sendText(text, mode: .insert) }
    }

    func launch(_ app: AppShortcut) {
        enqueue { try await $0.open(link: app.url) }
    }

    private func enqueue(_ command: @escaping @Sendable (RemoteProviding) async throws -> Void) {
        guard let client else { return }
        let previous = queue
        queue = Task {
            await previous?.value
            do {
                try await command(client)
            } catch {
                errorMessage = error.localizedDescription
            }
        }
    }

    // MARK: Pairing

    func pair(with tv: DiscoveredTV) {
        beginPairing(name: tv.name) { try await self.discovery.resolveHost(tv) }
    }

    func pair(address: String) {
        let address = address.trimmingCharacters(in: .whitespaces)
        guard !address.isEmpty else { return }
        beginPairing(name: address) { address }
    }

    func repair(_ device: Device) {
        beginPairing(name: device.name) { device.host }
    }

    private func beginPairing(name: String, host: @escaping @Sendable () async throws -> String) {
        errorMessage = nil
        pairingStep = .connecting(name)
        Task {
            do {
                let host = try await host()
                let identity = try ClientIdentity.generate(commonName: "Padbar")
                let session = try await PairingSession.start(host: host, identity: identity, clientName: "Padbar")
                guard pairingStep == .connecting(name) else { return session.cancel() }
                pairing = (session, name, host)
                pairingStep = .enterCode(name)
            } catch {
                errorMessage = error.localizedDescription
                pairingStep = .idle
            }
        }
    }

    func submit(code: String) {
        guard let pairing else { return }
        errorMessage = nil
        Task {
            do {
                let result = try await pairing.session.finish(code: code)
                let device = list.upsert(name: pairing.name, host: pairing.host)
                try identities.save(result, for: device.id)
                list.selectedID = device.id
                save()
                cancelPairing()
                connect()
            } catch PadbarError.wrongCode {
                errorMessage = PadbarError.wrongCode.localizedDescription
            } catch {
                errorMessage = error.localizedDescription
                cancelPairing()
            }
        }
    }

    func cancelPairing() {
        pairing?.session.cancel()
        pairing = nil
        pairingStep = .idle
    }

    // MARK: Windows and hot key

    func registerHotKey() {
        hotKey = nil
        hotKey = HotKey(preferences.hotKey) { [weak self] in self?.remoteMode.toggle() }
        if hotKey == nil {
            errorMessage = "The remote mode shortcut is already taken by another app."
        }
    }

    func showRemoteMode() { remoteMode.show() }

    func showSettings() { settings.show() }

    private func perform(_ work: () throws -> Void) {
        do {
            try work()
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
