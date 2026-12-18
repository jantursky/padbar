import AppKit
import PadbarKit
import SwiftUI

/// Sends mapped Mac keys to the TV, holding the TV key for as long as the Mac key is held.
@MainActor
final class KeyForwarder {
    private unowned let model: AppModel
    private var held: [UInt16: RemoteKey] = [:]

    init(model: AppModel) {
        self.model = model
    }

    func handle(_ event: NSEvent) -> Bool {
        if event.type == .keyUp {
            guard let key = held.removeValue(forKey: event.keyCode) else { return false }
            model.press(key, .up)
            return true
        }
        // Leave Mac shortcuts, including the toggle hot key, alone.
        guard event.modifierFlags.intersection([.command, .control]).isEmpty,
            let key = model.preferences.mapping.key(for: event.keyCode)
        else { return false }
        if !event.isARepeat {
            held[event.keyCode] = key
            model.press(key, .down)
        }
        return true
    }

    func releaseAll() {
        held.values.forEach { model.press($0, .up) }
        held = [:]
    }
}

/// Lets the keyboard drive the TV while the menu bar popover is open, except while typing text.
struct PopoverKeys: NSViewRepresentable {
    let model: AppModel

    func makeNSView(context: Context) -> KeyListenerView {
        KeyListenerView(model: model)
    }

    func updateNSView(_ view: KeyListenerView, context: Context) {}
}

final class KeyListenerView: NSView {
    private let model: AppModel
    private let keys: KeyForwarder
    private var monitor: Any?
    private var observers: [NSObjectProtocol] = []

    init(model: AppModel) {
        self.model = model
        keys = KeyForwarder(model: model)
        super.init(frame: .zero)
    }

    @available(*, unavailable)
    required init?(coder: NSCoder) {
        fatalError("init(coder:) is not supported")
    }

    override func viewDidMoveToWindow() {
        super.viewDidMoveToWindow()
        stop()
        guard let window else { return }
        monitor = NSEvent.addLocalMonitorForEvents(matching: [.keyDown, .keyUp]) { [weak self] event in
            let handled = MainActor.assumeIsolated { self?.handle(event) == true }
            return handled ? nil : event
        }
        let center = NotificationCenter.default
        observers = [
            // The popover would otherwise open with the text field focused and swallow the arrows.
            center.addObserver(forName: NSWindow.didBecomeKeyNotification, object: window, queue: .main) { [weak self] _ in
                DispatchQueue.main.async { self?.window?.makeFirstResponder(nil) }
            },
            center.addObserver(forName: NSWindow.didResignKeyNotification, object: window, queue: .main) { [weak self] _ in
                MainActor.assumeIsolated { self?.keys.releaseAll() }
            },
        ]
        DispatchQueue.main.async { window.makeFirstResponder(nil) }
    }

    private func handle(_ event: NSEvent) -> Bool {
        guard let window, event.window === window else { return false }
        if window.firstResponder is NSTextView {
            // Esc leaves the field, so the arrows reach the TV again.
            guard event.type == .keyDown, event.keyCode == 53 else { return false }
            window.makeFirstResponder(nil)
            return true
        }
        guard model.status == .connected, model.pairingStep == .idle else { return false }
        return keys.handle(event)
    }

    private func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
        observers.forEach(NotificationCenter.default.removeObserver)
        observers = []
        keys.releaseAll()
    }
}
