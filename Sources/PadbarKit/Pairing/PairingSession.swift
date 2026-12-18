import Foundation
import Network

/// One pairing attempt: `start` makes the TV show a code, `finish` submits it.
public actor PairingSession {
    public static let port: UInt16 = 6467

    private let connection: TLSConnection
    private let identity: ClientIdentity
    private var replies: AsyncThrowingStream<Data, Error>.Iterator

    private init(connection: TLSConnection, identity: ClientIdentity) {
        self.connection = connection
        self.identity = identity
        replies = connection.messages.makeAsyncIterator()
    }

    public static func start(
        host: String,
        port: UInt16 = PairingSession.port,
        identity: ClientIdentity,
        clientName: String
    ) async throws -> PairingSession {
        let connection = TLSConnection(endpoint: .hostPort(host: .init(host), port: .init(integerLiteral: port)), identity: identity)
        try await connection.open()
        let session = PairingSession(connection: connection, identity: identity)
        do {
            try await session.negotiate(clientName: clientName)
        } catch {
            connection.close()
            throw error
        }
        return session
    }

    private func negotiate(clientName: String) async throws {
        var request = Padbar_Pairing_OuterMessage.ok()
        request.pairingRequest.serviceName = "atvremote"
        request.pairingRequest.clientName = clientName
        try await exchange(request) { $0.hasPairingRequestAck }

        var encoding = Padbar_Pairing_Options.Encoding()
        encoding.type = .hexadecimal
        encoding.symbolLength = 6

        var options = Padbar_Pairing_OuterMessage.ok()
        options.options.preferredRole = .input
        options.options.inputEncodings = [encoding]
        try await exchange(options) { $0.hasOptions }

        var configuration = Padbar_Pairing_OuterMessage.ok()
        configuration.configuration.clientRole = .input
        configuration.configuration.encoding = encoding
        try await exchange(configuration) { $0.hasConfigurationAck }
    }

    /// Submits the code from the TV screen and returns what should be stored.
    /// A mistyped code throws `wrongCode` and leaves the session usable. If the TV
    /// itself refuses, this throws `pairingRejected` and the session is closed.
    public func finish(code: String) async throws -> Pairing {
        guard let certificate = connection.peerCertificate else { throw PadbarError.connectionClosed }
        let server = try RSAPublicKey(certificate: certificate)
        let client = try RSAPublicKey(certificate: identity.certificate)
        var message = Padbar_Pairing_OuterMessage.ok()
        message.secret.secret = try PairingSecret.make(code: code, client: client, server: server)
        defer { connection.close() }
        try await exchange(message) { $0.hasSecretAck }
        return Pairing(identity: identity, serverFingerprint: server.fingerprint)
    }

    public nonisolated func cancel() {
        connection.close()
    }

    private func exchange(
        _ message: Padbar_Pairing_OuterMessage,
        expecting: (Padbar_Pairing_OuterMessage) -> Bool
    ) async throws {
        try await connection.send(message.serializedData())
        let deadline = Task { [connection] in
            try await Task.sleep(nanoseconds: 10_000_000_000)
            connection.close()
        }
        defer { deadline.cancel() }
        // The iterator is copied out because actor state cannot be mutated across await.
        var iterator = replies
        defer { replies = iterator }
        guard let data = try await iterator.next() else { throw PadbarError.connectionClosed }
        let reply = try Padbar_Pairing_OuterMessage(serializedBytes: data)
        guard reply.status == .ok, expecting(reply) else { throw PadbarError.pairingRejected }
    }
}

extension Padbar_Pairing_OuterMessage {
    static func ok() -> Self {
        var message = Self()
        message.protocolVersion = 2
        message.status = .ok
        return message
    }
}
