import AppKit
import SwiftUI

extension View {
    /// The menu bar window grows with its content but does not shrink back, leaving gaps above and below.
    func fitsWindowHeight() -> some View {
        fixedSize(horizontal: false, vertical: true)
            .background(GeometryReader { WindowHeight(height: $0.size.height) })
    }
}

private struct WindowHeight: NSViewRepresentable {
    let height: CGFloat

    func makeNSView(context: Context) -> NSView { NSView() }

    func updateNSView(_ view: NSView, context: Context) {
        DispatchQueue.main.async {
            guard let window = view.window, height > 0 else { return }
            var frame = window.frame
            let content = window.contentRect(forFrameRect: frame)
            let delta = height - content.height
            guard abs(delta) > 0.5 else { return }
            // The window hangs from the menu bar, so its top edge stays put.
            frame.origin.y -= delta
            frame.size.height += delta
            window.setFrame(frame, display: true)
        }
    }
}
