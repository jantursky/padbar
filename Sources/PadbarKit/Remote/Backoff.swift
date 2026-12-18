/// Delays between reconnect attempts.
public struct Backoff: Sendable {
    public var initial: Double
    public var maximum: Double

    public init(initial: Double = 0.5, maximum: Double = 30) {
        self.initial = initial
        self.maximum = maximum
    }

    /// Seconds to wait before retry number `attempt`, starting at zero.
    public func delay(attempt: Int) -> Double {
        min(maximum, initial * Double(1 << min(attempt, 16)))
    }
}
