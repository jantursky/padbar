import Foundation
import Network

/// Wake-on-LAN: a UDP broadcast of six `0xFF` bytes followed by the MAC address sixteen times.
public enum WakeOnLAN {
    public enum Failure: Error, Equatable, Sendable {
        case invalidMAC
    }

    /// The magic packet for `mac`, which may be in any format `Device.normalizedMAC` accepts.
    public static func magicPacket(mac: String) throws -> Data {
        guard let normalized = Device.normalizedMAC(mac) else { throw Failure.invalidMAC }
        var address: [UInt8] = []
        var index = normalized.startIndex
        while index < normalized.endIndex {
            let next = normalized.index(index, offsetBy: 2)
            address.append(UInt8(normalized[index..<next], radix: 16) ?? 0)
            index = next
        }
        var packet = [UInt8](repeating: 0xFF, count: 6)
        for _ in 0..<16 { packet += address }
        return Data(packet)
    }

    /// Sends the magic packet to the local network broadcast address, port 9 by default.
    public static func send(mac: String, to host: String = "255.255.255.255", port: UInt16 = 9) async throws {
        let packet = try magicPacket(mac: mac)
        guard let port = NWEndpoint.Port(rawValue: port) else { throw Failure.invalidMAC }
        let connection = NWConnection(host: NWEndpoint.Host(host), port: port, using: .udp)
        return try await withCheckedThrowingContinuation { continuation in
            let once = Once(continuation)
            connection.stateUpdateHandler = { state in
                switch state {
                case .ready:
                    connection.send(
                        content: packet,
                        completion: .contentProcessed { error in
                            connection.cancel()
                            once.resume(with: error.map { .failure($0) } ?? .success(()))
                        })
                case .failed(let error), .waiting(let error):
                    connection.cancel()
                    once.resume(with: .failure(PadbarError.unreachable(error.localizedDescription)))
                default:
                    break
                }
            }
            connection.start(queue: DispatchQueue(label: "PadbarKit.WakeOnLAN"))
        }
    }
}
