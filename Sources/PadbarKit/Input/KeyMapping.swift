/// Which Mac key sends which remote key while remote mode is active.
/// Keys are macOS virtual key codes, so the mapping ignores the keyboard layout.
public struct KeyMapping: Codable, Equatable, Sendable {
    public private(set) var bindings: [UInt16: RemoteKey]

    public init(bindings: [UInt16: RemoteKey]) {
        self.bindings = bindings
    }

    public static let standard = KeyMapping(bindings: [
        126: .up,
        125: .down,
        123: .left,
        124: .right,
        36: .select,  // Return
        76: .select,  // keypad Enter
        53: .back,  // Esc
        51: .back,  // Delete
        49: .playPause,  // Space
        24: .volumeUp,  // = / +
        69: .volumeUp,  // keypad +
        27: .volumeDown,  // -
        78: .volumeDown,  // keypad -
        46: .mute,  // M
        4: .home,  // H
        31: .menu,  // O
        43: .rewind,  // ,
        47: .fastForward,  // .
    ])

    public func key(for keyCode: UInt16) -> RemoteKey? {
        bindings[keyCode]
    }

    /// Binds `keyCode`, or clears it when `key` is `nil`.
    public mutating func bind(_ keyCode: UInt16, to key: RemoteKey?) {
        bindings[keyCode] = key
    }
}
