import CryptoKit
import Foundation
import Network
import Security
@testable import PadbarKit

/// A TLS server that behaves like the Android TV Remote Service on loopback.
final class MockTV: @unchecked Sendable {
    enum Mode { case pairing, remote }

    let identity: ClientIdentity
    private(set) var port: UInt16 = 0
    /// Code the "screen" shows; set once a client starts pairing.
    var code: String { lock.withLock { shownCode } }
    var received: [Padbar_Remote_RemoteMessage] { lock.withLock { log } }

    private let mode: Mode
    private let listener: NWListener
    private let queue = DispatchQueue(label: "MockTV")
    private let lock = NSLock()
    private var shownCode = ""
    private var log: [Padbar_Remote_RemoteMessage] = []
    private var clientCertificate: SecCertificate?
    private var connections: [NWConnection] = []
    private var secret = Data()

    init(mode: Mode, identity: ClientIdentity, trusted: Data? = nil) async throws {
        self.mode = mode
        self.identity = identity
        let tls = NWProtocolTLS.Options()
        sec_protocol_options_set_local_identity(tls.securityProtocolOptions, sec_identity_create(identity.identity)!)
        sec_protocol_options_set_peer_authentication_required(tls.securityProtocolOptions, true)
        let box = Box()
        sec_protocol_options_set_verify_block(
            tls.securityProtocolOptions,
            { _, trust, complete in
                let chain = SecTrustCopyCertificateChain(sec_trust_copy_ref(trust).takeRetainedValue())
                guard let certificate = (chain as? [SecCertificate])?.first else { return complete(false) }
                box.owner?.lock.withLock { box.owner?.clientCertificate = certificate }
                complete(trusted == nil || SecCertificateCopyData(certificate) as Data == trusted)
            }, queue)
        let parameters = NWParameters(tls: tls)
        parameters.requiredLocalEndpoint = .hostPort(host: "127.0.0.1", port: .any)
        listener = try NWListener(using: parameters)
        box.owner = self
        listener.newConnectionHandler = { [weak self] in self?.accept($0) }
        try await withCheckedThrowingContinuation { (ready: CheckedContinuation<Void, Error>) in
            listener.stateUpdateHandler = { [listener] state in
                switch state {
                case .ready:
                    listener.stateUpdateHandler = nil
                    ready.resume()
                case .failed(let error):
                    listener.stateUpdateHandler = nil
                    ready.resume(throwing: error)
                default: break
                }
            }
            listener.start(queue: queue)
        }
        port = listener.port!.rawValue
    }

    private final class Box: @unchecked Sendable {
        weak var owner: MockTV?
    }

    func stop() {
        listener.cancel()
        dropConnections()
    }

    func dropConnections() {
        queue.sync {
            connections.forEach { $0.cancel() }
            connections = []
        }
    }

    func send(_ message: Padbar_Remote_RemoteMessage) {
        queue.async { [self] in
            for connection in connections { write(try! message.serializedData(), to: connection) }
        }
    }

    private func accept(_ connection: NWConnection) {
        connections.append(connection)
        connection.stateUpdateHandler = { [weak self] state in
            guard let self, case .ready = state else { return }
            if mode == .remote {
                var hello = Padbar_Remote_RemoteMessage()
                hello.configure.code1 = 615
                hello.configure.deviceInfo.model = "Mock TV"
                write(try! hello.serializedData(), to: connection)
            }
            read(connection, Framing.Decoder())
        }
        connection.start(queue: queue)
    }

    private func write(_ data: Data, to connection: NWConnection) {
        connection.send(content: Framing.frame(data), completion: .idempotent)
    }

    private func read(_ connection: NWConnection, _ decoder: Framing.Decoder) {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 65536) { [weak self] data, _, done, error in
            guard let self, error == nil else { return }
            var decoder = decoder
            for message in (try? decoder.append(data ?? Data())) ?? [] {
                mode == .pairing ? pairing(message, connection) : remote(message, connection)
            }
            if !done { read(connection, decoder) }
        }
    }

    private func pairing(_ data: Data, _ connection: NWConnection) {
        let message = try! Padbar_Pairing_OuterMessage(serializedBytes: data)
        var reply = Padbar_Pairing_OuterMessage.ok()
        if message.hasPairingRequest {
            reply.pairingRequestAck.serverName = "Mock TV"
        } else if message.hasOptions {
            reply.options.preferredRole = .output
        } else if message.hasConfiguration {
            makeCode()
            reply.configurationAck = .init()
        } else if message.hasSecret {
            if message.secret.secret == secret {
                reply.secretAck.secret = secret
            } else {
                reply.status = .badSecret
            }
        }
        write(try! reply.serializedData(), to: connection)
    }

    private func makeCode() {
        let client = try! RSAPublicKey(certificate: lock.withLock { clientCertificate! })
        let server = try! RSAPublicKey(certificate: identity.certificate)
        var hash = SHA256()
        [client.modulus, client.exponent, server.modulus, server.exponent, Data([0xAB, 0xCD])]
            .forEach { hash.update(data: $0) }
        secret = Data(hash.finalize())
        lock.withLock { shownCode = String(format: "%02XABCD", secret.first!) }
    }

    private func remote(_ data: Data, _ connection: NWConnection) {
        let message = try! Padbar_Remote_RemoteMessage(serializedBytes: data)
        lock.withLock { log.append(message) }
        var reply = Padbar_Remote_RemoteMessage()
        if message.hasConfigure {
            reply.setActive.active = 615
        } else if message.hasSetActive {
            reply.start.started = true
        } else {
            return
        }
        write(try! reply.serializedData(), to: connection)
    }
}

/// Polls until `condition` holds or the timeout passes.
func eventually(_ timeout: Double = 5, _ condition: () async -> Bool) async -> Bool {
    let end = Date().addingTimeInterval(timeout)
    while Date() < end {
        if await condition() { return true }
        try? await Task.sleep(nanoseconds: 20_000_000)
    }
    return await condition()
}
