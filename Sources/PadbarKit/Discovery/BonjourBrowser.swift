import Foundation
import Network

// System glue: these call Bonjour and Network.framework, so they are excluded from the coverage gate.
// The filtering they use lives in Discovery.swift and is tested there.
extension Discovery {
    /// Yields the full list of visible TVs on every change until the stream is dropped.
    public static func browse() -> AsyncThrowingStream<[DiscoveredTV], Error> {
        AsyncThrowingStream { continuation in
            let browser = NWBrowser(for: .bonjour(type: serviceType, domain: nil), using: .tcp)
            browser.browseResultsChangedHandler = { results, _ in
                continuation.yield(Discovery.services(results.map(\.endpoint)))
            }
            browser.stateUpdateHandler = { state in
                if case .failed(let error) = state {
                    continuation.finish(throwing: PadbarError.unreachable(error.localizedDescription))
                }
            }
            continuation.onTermination = { _ in browser.cancel() }
            browser.start(queue: DispatchQueue(label: "PadbarKit.Discovery"))
        }
    }

    /// Samsung TVs announce themselves for AirPlay and name the maker in the record.
    public static func browseSamsung() -> AsyncStream<[DiscoveredTV]> {
        AsyncStream { continuation in
            let browser = NWBrowser(for: .bonjourWithTXTRecord(type: "_airplay._tcp", domain: nil), using: .tcp)
            browser.browseResultsChangedHandler = { results, _ in
                let entries = results.map { result -> (endpoint: NWEndpoint, manufacturer: String?) in
                    guard case .bonjour(let record) = result.metadata else { return (result.endpoint, nil) }
                    return (result.endpoint, record["manufacturer"])
                }
                continuation.yield(Discovery.samsungServices(entries))
            }
            continuation.onTermination = { _ in browser.cancel() }
            browser.start(queue: DispatchQueue(label: "PadbarKit.Samsung"))
        }
    }

    /// Looks up the IPv4 address behind a Bonjour result.
    public static func resolveHost(_ tv: DiscoveredTV, timeout: TimeInterval = 5) async throws -> String {
        let parameters = NWParameters.tcp
        if let ip = parameters.defaultProtocolStack.internetProtocol as? NWProtocolIP.Options {
            ip.version = .v4
        }
        let connection = NWConnection(to: tv.endpoint, using: parameters)
        let queue = DispatchQueue(label: "PadbarKit.Resolve")
        return try await withCheckedThrowingContinuation { continuation in
            let once = Once(continuation)
            @Sendable func finish(_ result: Result<String, Error>) {
                connection.cancel()
                once.resume(with: result)
            }
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    guard case .hostPort(let host, _)? = connection.currentPath?.remoteEndpoint,
                        case .ipv4(let address) = host
                    else { return finish(.failure(PadbarError.unreachable("no IPv4 address"))) }
                    // The description may carry an interface suffix such as `%en0`.
                    finish(.success(String("\(address)".prefix { $0 != "%" })))
                case .failed(let error), .waiting(let error):
                    finish(.failure(PadbarError.unreachable(error.localizedDescription)))
                default:
                    break
                }
            }
            connection.start(queue: queue)
            queue.asyncAfter(deadline: .now() + timeout) { finish(.failure(PadbarError.timedOut)) }
        }
    }
}

/// Resumes a continuation for the first caller only.
final class Once<Value: Sendable>: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Value, Error>?

    init(_ continuation: CheckedContinuation<Value, Error>) {
        self.continuation = continuation
    }

    func resume(with result: Result<Value, Error>) {
        let pending = lock.withLock { () -> CheckedContinuation<Value, Error>? in
            defer { continuation = nil }
            return continuation
        }
        pending?.resume(with: result)
    }
}
