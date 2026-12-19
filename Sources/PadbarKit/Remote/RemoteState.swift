public struct Volume: Equatable, Sendable {
    public var level: Int
    public var maximum: Int
    public var muted: Bool

    public init(level: Int, maximum: Int, muted: Bool) {
        self.level = level
        self.maximum = maximum
        self.muted = muted
    }
}

/// Everything the TV has reported on the current connection.
public struct RemoteState: Equatable, Sendable {
    public var model: String?
    public var vendor: String?
    /// `nil` until the TV says whether it is awake.
    public var isOn: Bool?
    public var volume: Volume?
    public var currentApp: String?

    public init() {}
}

public enum ConnectionStatus: Equatable, Sendable {
    case disconnected
    case connecting
    case connected
    case failed(PadbarError)
}

public enum RemoteEvent: Equatable, Sendable {
    case status(ConnectionStatus)
    case state(RemoteState)
    /// A connection failure, the same failure that `status(.failed(_))` reports. Added in 1.1.
    case error(PadbarError)
}
