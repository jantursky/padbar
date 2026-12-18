import Foundation

public enum PadbarError: Error, Equatable, Sendable {
    /// The TV could not be reached.
    case unreachable(String)
    /// The TV does not accept this client; run pairing again.
    case notPaired
    /// The certificate differs from the one seen during pairing.
    case certificateChanged
    /// The code typed by the user does not match the one on the TV.
    case wrongCode
    case pairingRejected
    /// The Samsung TV did not allow this Mac to change the volume.
    case volumeRefused
    case timedOut
    case connectionClosed
    case notConnected
    case malformedMessage
    case security(String)
}

extension PadbarError: LocalizedError {
    public var errorDescription: String? {
        switch self {
        case .unreachable(let detail): return "The TV is not reachable (\(detail))."
        case .notPaired: return "The TV does not recognise this Mac. Pair again."
        case .certificateChanged: return "The TV's certificate changed since pairing. Pair again."
        case .wrongCode: return "That code does not match the one on the TV."
        case .volumeRefused:
            return "The Samsung TV did not allow Padbar. Allow it in the TV's device connection settings."
        case .pairingRejected: return "The TV rejected pairing."
        case .timedOut: return "The TV did not answer in time."
        case .connectionClosed: return "The TV closed the connection."
        case .notConnected: return "Not connected to a TV."
        case .malformedMessage: return "The TV sent data that could not be read."
        case .security(let detail): return "Security error: \(detail)."
        }
    }
}
