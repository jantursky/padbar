import CryptoKit
import Foundation

/// What is remembered about a Samsung TV that has allowed this Mac.
public struct SamsungCredentials: Codable, Equatable, Sendable {
    public var token: String?
    /// SHA-256 of the TV's self-signed certificate, pinned on first use.
    public var fingerprint: Data?

    public init(token: String? = nil, fingerprint: Data? = nil) {
        self.token = token
        self.fingerprint = fingerprint
    }
}

/// Sends volume keys straight to a Samsung TV, for setups where the streaming box cannot change the volume.
public actor SamsungRemote {
    public private(set) var credentials: SamsungCredentials
    private let url: @Sendable (String?) -> URL?
    private let timeout: TimeInterval
    private let trust: PinnedTrust
    private var session: URLSession?
    private var task: URLSessionWebSocketTask?
    private var opening: Task<URLSessionWebSocketTask, Error>?

    public init(host: String, credentials: SamsungCredentials = SamsungCredentials()) {
        self.init(credentials: credentials, timeout: 30) { SamsungMessages.url(host: host, token: $0) }
    }

    init(credentials: SamsungCredentials, timeout: TimeInterval, url: @escaping @Sendable (String?) -> URL?) {
        self.credentials = credentials
        self.timeout = timeout
        self.url = url
        trust = PinnedTrust(credentials.fingerprint)
    }

    /// Connects, waiting for the user to allow Padbar on the TV the first time.
    public func connect() async throws {
        _ = try await socket()
    }

    public func send(_ key: RemoteKey, press: KeyAction = .short) async throws {
        guard let message = SamsungMessages.key(key, press: press) else { return }
        do {
            try await socket().send(.string(message))
        } catch let error as PadbarError {
            throw error
        } catch {
            // The TV drops idle connections and everything when it sleeps, so try once more.
            disconnect()
            try await socket().send(.string(message))
        }
    }

    public func disconnect() {
        task?.cancel(with: .goingAway, reason: nil)
        session?.invalidateAndCancel()
        task = nil
        session = nil
    }

    private func socket() async throws -> URLSessionWebSocketTask {
        if let task, task.state == .running { return task }
        if let opening { return try await opening.value }
        let attempt = Task { try await open() }
        opening = attempt
        defer { opening = nil }
        return try await attempt.value
    }

    private func open() async throws -> URLSessionWebSocketTask {
        disconnect()
        guard let url = url(credentials.token) else { throw PadbarError.unreachable("invalid address") }
        let session = URLSession(configuration: .ephemeral, delegate: trust, delegateQueue: nil)
        let task = session.webSocketTask(with: url)
        task.resume()
        let limit = Task { [timeout] in
            try await Task.sleep(nanoseconds: UInt64(timeout * 1_000_000_000))
            task.cancel()
        }
        defer { limit.cancel() }
        do {
            while true {
                guard case .string(let text) = try await task.receive() else { continue }
                switch SamsungMessages.reply(text) {
                case .accepted(let token):
                    credentials.token = token ?? credentials.token
                    credentials.fingerprint = trust.fingerprint
                    self.session = session
                    self.task = task
                    return task
                case .refused:
                    throw PadbarError.volumeRefused
                case .other:
                    continue
                }
            }
        } catch {
            session.invalidateAndCancel()
            if let error = error as? PadbarError { throw error }
            throw PadbarError.unreachable(error.localizedDescription)
        }
    }
}

/// Accepts the TV's self-signed certificate the first time and only that one afterwards.
final class PinnedTrust: NSObject, URLSessionDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var pinned: Data?

    init(_ pinned: Data?) {
        self.pinned = pinned
    }

    var fingerprint: Data? {
        lock.withLock { pinned }
    }

    /// Pins the first certificate seen; later ones have to match it.
    func accepts(_ certificate: Data) -> Bool {
        let digest = Data(SHA256.hash(data: certificate))
        return lock.withLock {
            if pinned == nil { pinned = digest }
            return pinned == digest
        }
    }

    func urlSession(
        _ session: URLSession, didReceive challenge: URLAuthenticationChallenge,
        completionHandler: @escaping (URLSession.AuthChallengeDisposition, URLCredential?) -> Void
    ) {
        guard let trust = challenge.protectionSpace.serverTrust,
            let leaf = (SecTrustCopyCertificateChain(trust) as? [SecCertificate])?.first
        else { return completionHandler(.performDefaultHandling, nil) }
        if accepts(SecCertificateCopyData(leaf) as Data) {
            completionHandler(.useCredential, URLCredential(trust: trust))
        } else {
            completionHandler(.cancelAuthenticationChallenge, nil)
        }
    }
}
