import AppKit
import PadbarKit
import SwiftUI

/// A small panel that takes the keyboard and forwards mapped keys to the TV.
@MainActor
final class RemoteModeController: NSObject, NSWindowDelegate {
    private unowned let model: AppModel
    private var panel: NSPanel?
    private lazy var keys = KeyForwarder(model: model)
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
            contentRect: NSRect(x: 0, y: 0, width: 280, height: 350),
            styleMask: [.titled, .closable, .utilityWindow, .fullSizeContentView],
            backing: .buffered,
            defer: false
        )
        panel.title = "Remote mode"
        panel.titlebarAppearsTransparent = true
        panel.titleVisibility = .hidden
        panel.level = .floating
        panel.isReleasedWhenClosed = false
        panel.contentView = glassContent(RemoteModeView(model: model, preferences: model.preferences))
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
        return keys.handle(event)
    }

    func windowDidResignKey(_ notification: Notification) {
        keys.releaseAll()
    }

    func windowWillClose(_ notification: Notification) {
        keys.releaseAll()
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
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text("Remote mode").font(.system(size: 16, weight: .bold))
                Spacer()
                StatusLabel(model: model)
            }
            Text("Your Mac keyboard drives the TV")
                .font(.system(size: 11))
                .foregroundStyle(.secondary)
            row([.up, .down, .left, .right], "Move")
            row([.select], "Select")
            row([.back], "Back")
            row([.playPause], "Play / Pause")
            row([.volumeUp, .volumeDown], "Volume")
            HStack {
                KeyChip(label: "⌘ W")
                Spacer()
                Text("Close, or \(preferences.hotKey.label)").font(.system(size: 12)).foregroundStyle(.secondary)
            }
        }
        .padding(20)
        .frame(width: 280)
    }

    /// Shows the first Mac key bound to each of `keys`, so remapping is reflected here.
    private func row(_ keys: [RemoteKey], _ title: String) -> some View {
        let labels = keys.compactMap { key in
            preferences.mapping.bindings.filter { $0.value == key }.keys.min().map(keyLabel)
        }
        return HStack {
            KeyChip(label: labels.isEmpty ? "Not set" : labels.joined(separator: " "))
            Spacer()
            Text(title).font(.system(size: 12)).foregroundStyle(.secondary)
        }
    }
}
