import AppKit
import PadbarKit
import SwiftUI

/// Swipes become arrow presses, a click selects, a two-finger click goes back and holding long presses OK.
struct TouchSurface: View {
    let model: AppModel
    @State private var trail: [CGPoint] = []

    private static let shape = RoundedRectangle(cornerRadius: 20, style: .continuous)

    var body: some View {
        ZStack(alignment: .bottom) {
            arrows
            Canvas { context, _ in
                guard let last = trail.last else { return }
                var path = Path()
                path.addLines(trail)
                context.stroke(
                    path, with: .color(Theme.iris.opacity(0.5)),
                    style: StrokeStyle(lineWidth: 6, lineCap: .round, lineJoin: .round))
                context.fill(
                    Path(ellipseIn: CGRect(x: last.x - 11, y: last.y - 11, width: 22, height: 22)),
                    with: .color(Theme.iris))
            }
            HStack(spacing: 6) {
                legend("Swipe", "Move")
                legend("Click", "Select")
                legend("2 fingers", "Back")
                legend("Hold", "Long OK")
            }
            .padding(10)
            TouchArea(press: { model.press($0, $1) }, trail: $trail)
        }
        .frame(height: 212)
        .glass(Self.shape)
        .accessibilityElement()
        .accessibilityLabel("Touch surface")
    }

    private var arrows: some View {
        ZStack {
            Image(systemName: "chevron.up").frame(maxHeight: .infinity, alignment: .top)
            Image(systemName: "chevron.down").frame(maxHeight: .infinity, alignment: .bottom).padding(.bottom, 46)
            Image(systemName: "chevron.left").frame(maxWidth: .infinity, alignment: .leading)
            Image(systemName: "chevron.right").frame(maxWidth: .infinity, alignment: .trailing)
        }
        .foregroundStyle(.tertiary)
        .padding(14)
    }

    private func legend(_ gesture: String, _ action: String) -> some View {
        VStack(spacing: 1) {
            Text(gesture).font(.system(size: 11, weight: .bold))
            Text(action).font(.system(size: 10)).foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity)
        .padding(.vertical, 5)
        .background(RoundedRectangle(cornerRadius: 11).fill(Color.primary.opacity(0.07)))
    }
}

private struct TouchArea: NSViewRepresentable {
    let press: (RemoteKey, KeyAction) -> Void
    @Binding var trail: [CGPoint]

    func makeNSView(context: Context) -> TouchView {
        TouchView()
    }

    func updateNSView(_ view: TouchView, context: Context) {
        view.press = press
        view.track = { point in
            if let point {
                trail = (trail + [point]).suffix(24)
            } else {
                trail = []
            }
        }
    }
}

private final class TouchView: NSView {
    var press: ((RemoteKey, KeyAction) -> Void)?
    var track: ((CGPoint?) -> Void)?

    private var swipe = SwipeSteps()
    private var travelled = 0.0
    private var hold: DispatchWorkItem?
    private var holding = false

    override var isFlipped: Bool { true }

    override func acceptsFirstMouse(for event: NSEvent?) -> Bool { true }

    override func mouseDown(with event: NSEvent) {
        swipe.reset()
        travelled = 0
        let long = DispatchWorkItem { [weak self] in
            self?.hold = nil
            self?.holding = true
            self?.press?(.select, .down)
        }
        hold = long
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.45, execute: long)
    }

    override func mouseDragged(with event: NSEvent) {
        guard !holding else { return }
        travelled += abs(event.deltaX) + abs(event.deltaY)
        // A few points of jitter still count as a click.
        guard travelled > 6 else { return }
        hold?.cancel()
        hold = nil
        track?(convert(event.locationInWindow, from: nil))
        swipe.move(dx: event.deltaX, dy: event.deltaY).forEach { press?($0, .short) }
    }

    override func mouseUp(with event: NSEvent) {
        // `hold` is still set only when the gesture stayed a click.
        if hold != nil { press?(.select, .short) }
        release()
        track?(nil)
    }

    override func viewWillMove(toWindow newWindow: NSWindow?) {
        if newWindow == nil { release() }
    }

    private func release() {
        hold?.cancel()
        hold = nil
        if holding { press?(.select, .up) }
        holding = false
    }

    override func rightMouseDown(with event: NSEvent) {
        press?(.back, .short)
    }

    override func scrollWheel(with event: NSEvent) {
        // Inertia after lifting the fingers would keep pressing arrows.
        guard event.momentumPhase.isEmpty else { return }
        if event.phase == .began { swipe.reset() }
        // Follow the fingers whatever the scroll direction setting is.
        let sign: Double = event.isDirectionInvertedFromDevice ? 1 : -1
        // A mouse wheel reports lines, so one notch is one press.
        let scale = event.hasPreciseScrollingDeltas ? 1 : swipe.step
        swipe.move(dx: sign * event.scrollingDeltaX * scale, dy: sign * event.scrollingDeltaY * scale)
            .forEach { press?($0, .short) }
    }
}
