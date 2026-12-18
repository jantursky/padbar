import PadbarKit
import SwiftUI

/// A remote key: a click presses it, holding the mouse long presses it on the TV until release.
struct HoldKey<Highlight: InsettableShape, Label: View>: View {
    @ObservedObject var model: AppModel
    let key: RemoteKey
    let title: String
    /// Where the glass lights up while the key is pressed.
    let highlight: Highlight
    @ViewBuilder var label: Label

    @Environment(\.isEnabled) private var isEnabled
    @State private var pressed = false
    @State private var long = false
    @State private var timer: Task<Void, Never>?

    private var lit: Bool { pressed || model.litKeys.contains(key) }

    var body: some View {
        label
            .overlay(GlassFlash(shape: highlight).opacity(lit ? 1 : 0))
            .scaleEffect(lit ? 0.94 : 1)
            // Light up at once, fade out softly.
            .animation(.easeOut(duration: lit ? 0.05 : 0.3), value: lit)
            .contentShape(Rectangle())
            .opacity(isEnabled ? 1 : 0.4)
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

/// A drop of tinted glass with a bright rim, laid over a pressed key.
private struct GlassFlash<S: InsettableShape>: View {
    let shape: S

    var body: some View {
        ZStack {
            shape.fill(Theme.iris.opacity(0.16))
            shape.fill(
                LinearGradient(
                    colors: [.white.opacity(0.55), .white.opacity(0.05), .white.opacity(0.25)],
                    startPoint: .top, endPoint: .bottom))
            shape.strokeBorder(Color.white.opacity(0.9), lineWidth: 1)
        }
        .shadow(color: Theme.iris.opacity(0.45), radius: 7)
        .allowsHitTesting(false)
    }
}
