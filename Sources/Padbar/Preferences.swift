import AppKit
import Carbon.HIToolbox
import PadbarKit

struct Shortcut: Codable, Equatable {
    var keyCode: UInt16
    /// Carbon modifier mask.
    var modifiers: UInt32
    var label: String

    static let standard = Shortcut(keyCode: 15, modifiers: UInt32(controlKey | optionKey), label: "⌃⌥R")

    /// `nil` unless the event carries Command, Control or Option.
    init?(event: NSEvent) {
        let flags = event.modifierFlags
        var modifiers = 0
        var label = ""
        if flags.contains(.control) { modifiers |= controlKey; label += "⌃" }
        if flags.contains(.option) { modifiers |= optionKey; label += "⌥" }
        if flags.contains(.shift) { modifiers |= shiftKey; label += "⇧" }
        if flags.contains(.command) { modifiers |= cmdKey; label += "⌘" }
        guard modifiers & (controlKey | optionKey | cmdKey) != 0 else { return nil }
        self.init(keyCode: event.keyCode, modifiers: UInt32(modifiers), label: label + keyName(event))
    }

    init(keyCode: UInt16, modifiers: UInt32, label: String) {
        self.keyCode = keyCode
        self.modifiers = modifiers
        self.label = label
    }
}

func keyName(_ event: NSEvent) -> String {
    let named: [UInt16: String] = [
        36: "Return", 48: "Tab", 49: "Space", 51: "Delete", 53: "Esc", 76: "Enter",
        123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
    return named[event.keyCode] ?? event.charactersIgnoringModifiers?.uppercased() ?? "Key \(event.keyCode)"
}

@MainActor
final class Preferences: ObservableObject {
    private let defaults = UserDefaults.standard

    @Published var apps: [AppShortcut] { didSet { store(apps, "apps") } }
    @Published var mapping: KeyMapping { didSet { store(mapping, "keyMapping") } }
    @Published var hotKey: Shortcut { didSet { store(hotKey, "hotKey") } }
    /// `nil` sends volume keys to the streaming box like every other key.
    @Published var volumeTV: VolumeTV? { didSet { store(volumeTV, "volumeTV") } }

    /// Off keeps the TV from switching its keyboard when Padbar connects.
    @Published var textInput: Bool { didSet { defaults.set(textInput, forKey: "textInput") } }

    init() {
        func load<T: Decodable>(_ key: String) -> T? {
            UserDefaults.standard.data(forKey: key).flatMap { try? JSONDecoder().decode(T.self, from: $0) }
        }
        apps = load("apps") ?? AppShortcut.defaults
        mapping = load("keyMapping") ?? .standard
        hotKey = load("hotKey") ?? .standard
        volumeTV = load("volumeTV")
        textInput = UserDefaults.standard.object(forKey: "textInput") as? Bool ?? true
    }

    private func store<T: Encodable>(_ value: T, _ key: String) {
        defaults.set(try? JSONEncoder().encode(value), forKey: key)
    }
}
