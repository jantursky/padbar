import Foundation
import Network

/// Keeps a remote session with one paired TV alive and sends commands to it.
public actor RemoteClient {
    public static let port: UInt16 = 6466

    private let endpoint: NWEndpoint
    private let pairing: Pairing
    private let backoff: Backoff
    /// The TV pings every few seconds, so silence means the link is dead.
    private let idleTimeout: Double
    private let textInput: Bool

    private var loop: Task<Void, Never>?
    private var connection: TLSConnection?
    private var handler = RemoteProtocolHandler()
    private var watchdog: Task<Void, Never>?
    private var observers: [UUID: AsyncStream<RemoteEvent>.Continuation] = [:]
    public private(set) var status: ConnectionStatus = .disconnected
    public private(set) var state = RemoteState()

    /// Pass `textInput: false` if connecting makes the TV switch its keyboard. `sendText` and the
    /// current app are then not available.
    public init(
        host: String,
        port: UInt16 = RemoteClient.port,
        pairing: Pairing,
        backoff: Backoff = Backoff(),
        idleTimeout: Double = 16,
        textInput: Bool = true
    ) {
        endpoint = .hostPort(host: .init(host), port: .init(integerLiteral: port))
        self.pairing = pairing
        self.backoff = backoff
        self.idleTimeout = idleTimeout
        self.textInput = textInput
    }

    /// Current status and state, then every change.
    public func events() -> AsyncStream<RemoteEvent> {
        observe().stream
    }

    private func observe() -> (id: UUID, stream: AsyncStream<RemoteEvent>) {
        let id = UUID()
        let (stream, continuation) = AsyncStream<RemoteEvent>.makeStream()
        continuation.onTermination = { [weak self] _ in
            Task { await self?.removeObserver(id) }
        }
        observers[id] = continuation
        continuation.yield(.status(status))
        continuation.yield(.state(state))
        return (id, stream)
    }

    public func connect() {
        guard loop == nil else { return }
        loop = Task { await run() }
    }

    public func disconnect() {
        loop?.cancel()
        loop = nil
        connection?.close()
        setStatus(.disconnected)
    }

    /// Drops the current link and retries at once, e.g. after the Mac wakes.
    public func reconnect() {
        disconnect()
        connect()
    }

    /// Returns when commands can be sent, or throws what stopped the connection.
    public func waitUntilConnected(timeout: Double = 10) async throws {
        connect()
        let (id, stream) = observe()
        let deadline = Task {
            try await Task.sleep(nanoseconds: UInt64(timeout * 1e9))
            self.finishObserver(id)
        }
        defer { deadline.cancel() }
        var lastFailure: PadbarError?
        for await event in stream {
            guard case .status(let status) = event else { continue }
            if status == .connected { return }
            if case .failed(let error) = status {
                lastFailure = error
                if error == .notPaired || error == .certificateChanged { break }
            }
        }
        throw lastFailure ?? .timedOut
    }

    public func send(_ key: RemoteKey, press: KeyAction = .short) async throws {
        try await write(RemoteProtocolHandler.key(key, press: press))
    }

    /// Types `text` into the focused field on the TV. Empty text sends nothing.
    public func sendText(_ text: String, mode: TextEditMode = .insert) async throws {
        guard !text.isEmpty else { return }
        try await write(handler.text(text, mode: mode))
    }

    /// Opens a deep link such as `https://www.youtube.com` on the TV.
    public func open(link: String) async throws {
        try await write(RemoteProtocolHandler.appLink(link))
    }

    private func write(_ message: Padbar_Remote_RemoteMessage) async throws {
        guard status == .connected, let connection else { throw PadbarError.notConnected }
        try await connection.send(message.serializedData())
    }

    private func run() async {
        var attempt = 0
        while !Task.isCancelled {
            setStatus(.connecting)
            do {
                try await session { attempt = 0 }
            } catch {
                if Task.isCancelled { return }
                let failure = error as? PadbarError ?? .connectionClosed
                setStatus(.failed(failure))
                // Retrying cannot fix a missing pairing.
                if failure == .notPaired || failure == .certificateChanged {
                    loop = nil
                    return
                }
            }
            try? await Task.sleep(nanoseconds: UInt64(backoff.delay(attempt: attempt) * 1e9))
            attempt += 1
        }
    }

    /// Runs one connection until it ends.
    private func session(onReady: () -> Void) async throws {
        let connection = TLSConnection(endpoint: endpoint, identity: pairing.identity, pinnedFingerprint: pairing.serverFingerprint)
        self.connection = connection
        handler = RemoteProtocolHandler(textInput: textInput)
        setState(handler.state)
        defer {
            watchdog?.cancel()
            connection.close()
        }
        try await connection.open()
        armWatchdog(connection)
        for try await data in connection.messages {
            try Task.checkCancellation()
            armWatchdog(connection)
            let message = try Padbar_Remote_RemoteMessage(serializedBytes: data)
            if let reply = handler.handle(message) {
                try await connection.send(reply.serializedData())
            }
            setState(handler.state)
            if handler.isReady, status != .connected {
                setStatus(.connected)
                onReady()
            }
        }
        throw PadbarError.connectionClosed
    }

    private func armWatchdog(_ connection: TLSConnection) {
        watchdog?.cancel()
        watchdog = Task { [idleTimeout] in
            try? await Task.sleep(nanoseconds: UInt64(idleTimeout * 1e9))
            if !Task.isCancelled { connection.close() }
        }
    }

    private func setStatus(_ new: ConnectionStatus) {
        guard status != new else { return }
        status = new
        observers.values.forEach { $0.yield(.status(new)) }
        if case .failed(let error) = new {
            observers.values.forEach { $0.yield(.error(error)) }
        }
    }

    private func setState(_ new: RemoteState) {
        guard state != new else { return }
        state = new
        observers.values.forEach { $0.yield(.state(new)) }
    }

    private func removeObserver(_ id: UUID) {
        observers[id] = nil
    }

    private func finishObserver(_ id: UUID) {
        observers.removeValue(forKey: id)?.finish()
    }
}
