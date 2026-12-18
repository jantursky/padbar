import Foundation
import Network
import Security

/// A mutual-TLS connection that delivers whole protocol messages.
final class TLSConnection: @unchecked Sendable {
    let messages: AsyncThrowingStream<Data, Error>

    private let connection: NWConnection
    private let continuation: AsyncThrowingStream<Data, Error>.Continuation
    private let queue = DispatchQueue(label: "PadbarKit.TLSConnection")
    // Mutated only on `queue`.
    private var decoder = Framing.Decoder()
    private var peer: SecCertificate?
    private var pinMismatch = false
    private var opening: CheckedContinuation<Void, Error>?

    init(endpoint: NWEndpoint, identity: ClientIdentity, pinnedFingerprint: Data? = nil) {
        (messages, continuation) = AsyncThrowingStream.makeStream()

        let tls = NWProtocolTLS.Options()
        if let local = sec_identity_create(identity.identity) {
            sec_protocol_options_set_local_identity(tls.securityProtocolOptions, local)
        }
        let tcp = NWProtocolTCP.Options()
        tcp.connectionTimeout = 5
        let box = VerifyBox()
        // TVs use self-signed certificates, so trust comes from pinning the key seen at pairing.
        sec_protocol_options_set_verify_block(
            tls.securityProtocolOptions,
            { _, trust, complete in
                let chain = SecTrustCopyCertificateChain(sec_trust_copy_ref(trust).takeRetainedValue())
                guard let certificate = (chain as? [SecCertificate])?.first else { return complete(false) }
                box.owner?.peer = certificate
                if let pinnedFingerprint,
                    (try? RSAPublicKey(certificate: certificate))?.fingerprint != pinnedFingerprint
                {
                    box.owner?.pinMismatch = true
                    return complete(false)
                }
                complete(true)
            }, queue)

        connection = NWConnection(to: endpoint, using: NWParameters(tls: tls, tcp: tcp))
        box.owner = self
    }

    private final class VerifyBox: @unchecked Sendable {
        weak var owner: TLSConnection?
    }

    var peerCertificate: SecCertificate? {
        queue.sync { peer }
    }

    func open(timeout: TimeInterval = 8) async throws {
        try await withTaskCancellationHandler {
            try await withCheckedThrowingContinuation { (resume: CheckedContinuation<Void, Error>) in
                queue.async { [self] in
                    opening = resume
                    connection.stateUpdateHandler = { [weak self] state in self?.handle(state) }
                    connection.start(queue: queue)
                    queue.asyncAfter(deadline: .now() + timeout) { [weak self] in
                        self?.fail(PadbarError.timedOut, onlyWhileOpening: true)
                    }
                }
            }
        } onCancel: {
            close()
        }
    }

    func send(_ payload: Data) async throws {
        try await withCheckedThrowingContinuation { (resume: CheckedContinuation<Void, Error>) in
            connection.send(
                content: Framing.frame(payload),
                completion: .contentProcessed { [weak self] error in
                    if let error {
                        resume.resume(throwing: self?.translate(error) ?? PadbarError.connectionClosed)
                    } else {
                        resume.resume()
                    }
                })
        }
    }

    func close() {
        queue.async { [self] in fail(PadbarError.connectionClosed) }
    }

    private func handle(_ state: NWConnection.State) {
        switch state {
        case .ready:
            opening?.resume()
            opening = nil
            receive()
        case .waiting(let error), .failed(let error):
            fail(translate(error))
        case .cancelled:
            fail(PadbarError.connectionClosed)
        default:
            break
        }
    }

    private func receive() {
        connection.receive(minimumIncompleteLength: 1, maximumLength: 64 * 1024) { [weak self] data, _, complete, error in
            guard let self else { return }
            if let data, !data.isEmpty {
                do {
                    for message in try decoder.append(data) { continuation.yield(message) }
                } catch {
                    return fail(error)
                }
            }
            if let error { return fail(translate(error)) }
            if complete { return fail(PadbarError.connectionClosed) }
            receive()
        }
    }

    private func translate(_ error: NWError) -> PadbarError {
        if pinMismatch { return .certificateChanged }
        switch error {
        // A TV that does not know the client certificate aborts with a TLS alert.
        case .tls: return .notPaired
        default: return .unreachable(error.localizedDescription)
        }
    }

    private func fail(_ error: Error, onlyWhileOpening: Bool = false) {
        if onlyWhileOpening && opening == nil { return }
        opening?.resume(throwing: error)
        opening = nil
        continuation.finish(throwing: error)
        connection.stateUpdateHandler = nil
        connection.cancel()
    }
}
