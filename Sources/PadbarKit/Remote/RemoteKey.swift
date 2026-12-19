/// Android key codes a TV remote needs.
public enum RemoteKey: Int32, CaseIterable, Codable, Sendable {
    case home = 3
    case back = 4
    case up = 19
    case down = 20
    case left = 21
    case right = 22
    case select = 23
    case volumeUp = 24
    case volumeDown = 25
    case power = 26
    case enter = 66
    case delete = 67
    case menu = 82
    case search = 84
    case playPause = 85
    case stop = 86
    case next = 87
    case previous = 88
    case rewind = 89
    case fastForward = 90
    case mute = 164
    case settings = 176
    case sleep = 223
    case wakeUp = 224
    case allApps = 284
    // Android KeyEvent codes for the TV-specific keys (KeyEvent reference, not deprecated).
    case info = 165
    case channelUp = 166
    case channelDown = 167
    case tv = 170
    case guide = 172
    case captions = 175
    case tvInput = 178

    /// Name used on the command line and in saved key mappings, e.g. `volume-up`.
    public var name: String {
        String(describing: self).reduce(into: "") { result, character in
            if character.isUppercase { result += "-" }
            result += character.lowercased()
        }
    }

    public init?(name: String) {
        guard let key = Self.allCases.first(where: { $0.name == name.lowercased() }) else { return nil }
        self = key
    }
}

public enum KeyAction: Sendable {
    case short, down, up
}
