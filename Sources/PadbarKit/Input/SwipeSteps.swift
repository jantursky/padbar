/// Turns finger movement into arrow key presses, one press per `step` points travelled.
public struct SwipeSteps: Sendable {
    public var step: Double
    private var x = 0.0
    private var y = 0.0

    public init(step: Double = 36) {
        self.step = step
    }

    /// `dx` grows to the right and `dy` grows downwards.
    public mutating func move(dx: Double, dy: Double) -> [RemoteKey] {
        x += dx
        y += dy
        let horizontal = abs(x) >= abs(y)
        let travelled = horizontal ? x : y
        let count = Int(abs(travelled) / step)
        guard count > 0 else { return [] }
        let key: RemoteKey = horizontal ? (x > 0 ? .right : .left) : (y > 0 ? .down : .up)
        let rest = travelled.truncatingRemainder(dividingBy: step)
        // Drift on the other axis is dropped so that a long swipe stays straight.
        x = horizontal ? rest : 0
        y = horizontal ? 0 : rest
        return Array(repeating: key, count: count)
    }

    public mutating func reset() {
        x = 0
        y = 0
    }
}
