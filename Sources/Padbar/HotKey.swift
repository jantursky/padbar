import Carbon.HIToolbox

/// A system-wide shortcut. Carbon hot keys need no Accessibility permission.
@MainActor
final class HotKey {
    private static var action: (() -> Void)?
    private static var installed = false
    private var reference: EventHotKeyRef?

    init?(_ shortcut: Shortcut, action: @escaping () -> Void) {
        Self.install()
        Self.action = action
        let id = EventHotKeyID(signature: OSType(0x5044_4252), id: 1)
        let status = RegisterEventHotKey(
            UInt32(shortcut.keyCode), shortcut.modifiers, id, GetApplicationEventTarget(), 0, &reference
        )
        guard status == noErr else { return nil }
    }

    deinit {
        if let reference { UnregisterEventHotKey(reference) }
    }

    private static func install() {
        guard !installed else { return }
        installed = true
        var type = EventTypeSpec(eventClass: OSType(kEventClassKeyboard), eventKind: UInt32(kEventHotKeyPressed))
        InstallEventHandler(
            GetApplicationEventTarget(),
            { _, _, _ in
                MainActor.assumeIsolated { HotKey.action?() }
                return noErr
            }, 1, &type, nil, nil)
    }
}
