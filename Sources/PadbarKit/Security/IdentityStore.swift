import Foundation

/// What is remembered about a paired TV.
public struct Pairing: Sendable {
    public let identity: ClientIdentity
    public let serverFingerprint: Data

    public init(identity: ClientIdentity, serverFingerprint: Data) {
        self.identity = identity
        self.serverFingerprint = serverFingerprint
    }
}

public protocol IdentityStore: Sendable {
    func pairing(for deviceID: String) throws -> Pairing?
    func save(_ pairing: Pairing, for deviceID: String) throws
    func removePairing(for deviceID: String) throws
}

/// Keeps pairings for the lifetime of the process.
public final class MemoryIdentityStore: IdentityStore, @unchecked Sendable {
    private let lock = NSLock()
    private var items: [String: Pairing] = [:]

    public init() {}

    public func pairing(for deviceID: String) throws -> Pairing? {
        lock.withLock { items[deviceID] }
    }

    public func save(_ pairing: Pairing, for deviceID: String) throws {
        lock.withLock { items[deviceID] = pairing }
    }

    public func removePairing(for deviceID: String) throws {
        lock.withLock { items[deviceID] = nil }
    }
}

/// Why a pairing export could not be imported.
public enum PairingImportError: Error, Equatable, Sendable {
    case unsupportedVersion(Int)
}

/// A pairing as portable data: the client certificate, its private key and the TV's fingerprint.
/// Its fields are base64 in JSON. It contains a private key, so store it like a password.
struct PairingExport: Codable {
    static let currentVersion = 1

    let version: Int
    let certificate: Data
    let privateKey: Data
    let serverFingerprint: Data
}

extension Pairing {
    /// The pairing as JSON data, for moving it to another app or sandbox. It contains a private key.
    public func exported() throws -> Data {
        try JSONEncoder().encode(
            PairingExport(
                version: PairingExport.currentVersion,
                certificate: identity.certificateDER,
                privateKey: identity.privateKeyData,
                serverFingerprint: serverFingerprint
            ))
    }

    /// Reads a pairing written by `exported()`. Nothing is stored: save the result with an `IdentityStore` if you want to keep it.
    public init(importing data: Data) throws {
        let export = try JSONDecoder().decode(PairingExport.self, from: data)
        guard export.version == PairingExport.currentVersion else {
            throw PairingImportError.unsupportedVersion(export.version)
        }
        self.init(
            identity: try ClientIdentity(certificateDER: export.certificate, privateKeyData: export.privateKey),
            serverFingerprint: export.serverFingerprint
        )
    }
}
