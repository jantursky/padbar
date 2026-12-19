import ArgumentParser
import Foundation
import PadbarKit

@main
struct Padbarctl: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        commandName: "padbarctl",
        abstract: "Control an Android TV or Google TV from the terminal.",
        subcommands: [Discover.self, Pair.self, Devices.self, Key.self, Text.self, Open.self, Status.self, Forget.self, Wake.self]
    )
}

struct Target: ParsableArguments {
    @Option(name: [.short, .long], help: "Device name, address or id. Defaults to the last paired one.")
    var device: String?

    func resolve() throws -> Device {
        let list = try DeviceStore().load()
        guard let found = device.map({ list.device(matching: $0) }) ?? list.selected else {
            throw ValidationError("No such paired device. Run `padbarctl pair` first.")
        }
        return found
    }

    func connect() async throws -> RemoteClient {
        let device = try resolve()
        guard let pairing = try KeychainIdentityStore().pairing(for: device.id) else {
            throw PadbarError.notPaired
        }
        let client = RemoteClient(host: device.host, pairing: pairing)
        try await client.waitUntilConnected()
        return client
    }
}

/// Lets queued messages reach the TV before the process exits.
func flush() async throws {
    try await Task.sleep(nanoseconds: 300_000_000)
}

/// Returns the TVs that answer within `seconds`.
func discover(seconds: Double) async throws -> [DiscoveredTV] {
    let browse = Task {
        var latest: [DiscoveredTV] = []
        for try await found in Discovery.browse() { latest = found }
        return latest
    }
    try await Task.sleep(nanoseconds: UInt64(seconds * 1e9))
    browse.cancel()
    return try await browse.value
}

struct Discover: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "List TVs on the local network.")

    @Option(help: "Seconds to search.")
    var seconds: Double = 3

    func run() async throws {
        let found = try await discover(seconds: seconds)
        if found.isEmpty { print("No TVs found.") }
        for tv in found {
            let host = (try? await Discovery.resolveHost(tv)) ?? "unresolved"
            print("\(tv.name)\t\(host)")
        }
    }
}

struct Pair: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Pair with a TV using the code it shows.")

    @Argument(help: "Name from `discover`, or an IP address.")
    var tv: String

    func run() async throws {
        let found = try await discover(seconds: 2).first { $0.name.caseInsensitiveCompare(tv) == .orderedSame }
        let host: String
        if let found { host = try await Discovery.resolveHost(found) } else { host = tv }

        let identity = try ClientIdentity.generate(commonName: "Padbar")
        let session = try await PairingSession.start(host: host, identity: identity, clientName: "Padbar")
        print("Enter the 6-character code shown on the TV: ", terminator: "")
        fflush(stdout)
        guard let code = readLine() else {
            session.cancel()
            throw ExitCode.failure
        }
        let pairing = try await session.finish(code: code)

        let store = DeviceStore()
        var list = try store.load()
        let device = list.upsert(name: found?.name ?? tv, host: host)
        list.selectedID = device.id
        try KeychainIdentityStore().save(pairing, for: device.id)
        try store.save(list)
        print("Paired with \(device.name) (\(device.host)).")
    }
}

struct Devices: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "List paired TVs.")

    func run() throws {
        let list = try DeviceStore().load()
        if list.devices.isEmpty { print("No paired devices.") }
        for device in list.devices {
            let marker = device.id == list.selected?.id ? "*" : " "
            print("\(marker) \(device.name)\t\(device.host)")
        }
    }
}

struct Key: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Press keys.",
        discussion: "Keys: " + RemoteKey.allCases.map(\.name).joined(separator: ", ")
    )

    @OptionGroup var target: Target
    @Argument var keys: [String]
    @Flag(help: "Hold each key for a second.") var long = false

    func run() async throws {
        let parsed = try keys.map { name -> RemoteKey in
            guard let key = RemoteKey(name: name) else { throw ValidationError("Unknown key '\(name)'.") }
            return key
        }
        let client = try await target.connect()
        for key in parsed {
            if long {
                try await client.send(key, press: .down)
                try await Task.sleep(nanoseconds: 1_000_000_000)
                try await client.send(key, press: .up)
            } else {
                try await client.send(key)
            }
            try await flush()
        }
        await client.disconnect()
    }
}

struct Text: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Type into the focused field on the TV.")

    @OptionGroup var target: Target
    @Argument var text: String

    func run() async throws {
        let client = try await target.connect()
        // The TV reports the focused field right after connecting.
        try await flush()
        try await client.sendText(text)
        try await flush()
        await client.disconnect()
    }
}

struct Open: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Open a deep link or a package.")

    @OptionGroup var target: Target
    @Argument(help: "A URL or a package name.") var link: String

    func run() async throws {
        let client = try await target.connect()
        try await client.open(link: AppShortcut.url(for: link))
        try await flush()
        await client.disconnect()
    }
}

struct Status: AsyncParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Show what the TV reports.")

    @OptionGroup var target: Target

    func run() async throws {
        let client = try await target.connect()
        try await Task.sleep(nanoseconds: 1_000_000_000)
        let state = await client.state
        print("model: \(state.model ?? "unknown")")
        print("power: \(state.isOn.map { $0 ? "on" : "asleep" } ?? "unknown")")
        if let volume = state.volume {
            print("volume: \(volume.level)/\(volume.maximum)\(volume.muted ? " (muted)" : "")")
        }
        print("app: \(state.currentApp ?? "unknown")")
        await client.disconnect()
    }
}

struct Forget: ParsableCommand {
    static let configuration = CommandConfiguration(abstract: "Remove a paired TV and its certificate.")

    @OptionGroup var target: Target

    func run() throws {
        let device = try target.resolve()
        let store = DeviceStore()
        var list = try store.load()
        list.remove(id: device.id)
        try KeychainIdentityStore().removePairing(for: device.id)
        try store.save(list)
        print("Forgot \(device.name).")
    }
}

struct Wake: AsyncParsableCommand {
    static let configuration = CommandConfiguration(
        abstract: "Wake a TV that is off by sending a magic packet to its MAC address on the local network."
    )

    @OptionGroup var target: Target

    func run() async throws {
        let device = try target.resolve()
        guard let mac = device.mac else {
            throw ValidationError("\(device.name) has no MAC address saved. Add it in the Padbar settings first.")
        }
        try await WakeOnLAN.send(mac: mac)
        print("Sent a wake packet to \(device.name) (\(mac)) on the local network.")
    }
}
