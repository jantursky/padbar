import PadbarKit
import SwiftUI

/// A remote key: a click presses it, holding the mouse long presses it on the TV until release.
struct HoldKey<Label: View>: View {
    let model: AppModel
    let key: RemoteKey
    let title: String
    @ViewBuilder var label: Label

    @Environment(\.isEnabled) private var isEnabled
    @State private var pressed = false
    @State private var long = false
    @State private var timer: Task<Void, Never>?

    var body: some View {
        label
            .contentShape(Rectangle())
            .opacity(isEnabled ? (pressed ? 0.6 : 1) : 0.4)
            .gesture(DragGesture(minimumDistance: 0).onChanged { _ in begin() }.onEnded { _ in end() })
            .onDisappear {
                if long { model.press(key, .up) }
                reset()
            }
            .help(title)
            .accessibilityElement()
            .accessibilityLabel(title)
            .accessibilityAddTraits(.isButton)
            .accessibilityAction { model.press(key) }
    }

    private func begin() {
        guard !pressed else { return }
        pressed = true
        timer = Task { @MainActor in
            try? await Task.sleep(nanoseconds: 450_000_000)
            guard !Task.isCancelled else { return }
            long = true
            model.press(key, .down)
        }
    }

    private func end() {
        guard pressed else { return }
        model.press(key, long ? .up : .short)
        reset()
    }

    private func reset() {
        timer?.cancel()
        timer = nil
        pressed = false
        long = false
    }
}
