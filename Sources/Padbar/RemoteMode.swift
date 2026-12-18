import AppKit
import PadbarKit
import SwiftUI

/// A small panel that takes the keyboard and forwards mapped keys to the TV.
@MainActor
final class RemoteModeController: NSObject, NSWindowDelegate {
    private unowned let model: AppModel
    private var panel: NSPanel?
    private var held: [UInt16: RemoteKey] = [:]
    private var previousApp: NSRunningApplication?

    init(model: AppModel) {
        self.model = model
    }

    func toggle() {
        panel == nil ? show() : close()
    }

    func show() {
        guard panel == nil else { return }
        previousApp = NSWorkspace.shared.frontmostApplication
        let panel = KeyPanel(
            contentRect: NSRect(x: 0, y: 0, width: 300, height: 120),
            styleMask: [.titled, .closable, .utilityWindow],
            backing: .buffered,
            defer: false
        )
        panel.title = "Remote mode"
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.contentView = NSHostingView(rootView: RemoteModeView(model: model))
        panel.delegate = self
        panel.onKey = { [weak self] event in self?.handle(event) ?? false }
        panel.center()
        self.panel = panel
        NSApp.activate(ignoringOtherApps: true)
        panel.makeKeyAndOrderFront(nil)
    }

    private func close() {
        panel?.close()
    }

    private func handle(_ event: NSEvent) -> Bool {
        // The app has no menu bar menu, so ⌘W needs handling here.
        if event.type == .keyDown, event.modifierFlags.contains(.command), event.charactersIgnoringModifiers == "w" {
            close()
            return true
        }
        // Leave other shortcuts, including the toggle hot key, alone.
        guard event.modifierFlags.intersection([.command, .control]).isEmpty else { return false }
        if event.type == .keyUp {
            guard let key = held.removeValue(forKey: event.keyCode) else { return false }
            model.press(key, .up)
            return true
        }
        guard let key = model.preferences.mapping.key(for: event.keyCode) else { return false }
        if !event.isARepeat {
            held[event.keyCode] = key
            model.press(key, .down)
        }
        return true
    }

    private func releaseAll() {
        held.values.forEach { model.press($0, .up) }
        held = [:]
    }

    func windowDidResignKey(_ notification: Notification) {
        releaseAll()
    }

    func windowWillClose(_ notification: Notification) {
        releaseAll()
        panel = nil
        previousApp?.activate()
    }
}

private final class KeyPanel: NSPanel {
    var onKey: ((NSEvent) -> Bool)?

    override var canBecomeKey: Bool { true }

    override func sendEvent(_ event: NSEvent) {
        if event.type == .keyDown || event.type == .keyUp, onKey?(event) == true { return }
        super.sendEvent(event)
    }
}

private struct RemoteModeView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 8) {
            StatusLabel(model: model)
            Text("Arrows, Return, Esc, Space, + and − control the TV.")
                .multilineTextAlignment(.center)
            Text("\(model.preferences.hotKey.label) or ⌘W closes this window.")
                .font(.callout)
                .foregroundStyle(.secondary)
        }
        .padding()
        .frame(width: 300)
    }
}
