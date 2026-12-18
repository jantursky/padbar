import AppKit

/// The logo mark as a template image: the D-pad with its arrows and bar cut out.
enum MenuBarGlyph {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 17, height: 17), flipped: true) { rect in
            // Drawn on the 95-unit grid of the design sheet.
            let transform = NSAffineTransform()
            transform.scale(by: rect.width / 95)
            transform.concat()

            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 30, y: 0, width: 34, height: 95), xRadius: 8, yRadius: 8).fill()
            NSBezierPath(roundedRect: NSRect(x: 0, y: 31, width: 95, height: 35), xRadius: 8, yRadius: 8).fill()

            NSGraphicsContext.current?.compositingOperation = .destinationOut
            triangle((47.5, 9), (56, 19), (39, 19))
            triangle((47.5, 87), (39, 77), (56, 77))
            triangle((9, 48), (18, 40), (18, 57))
            NSBezierPath(roundedRect: NSRect(x: 34, y: 41, width: 52, height: 14), xRadius: 7, yRadius: 7).fill()
            return true
        }
        image.isTemplate = true
        image.accessibilityDescription = "Padbar"
        return image
    }()

    private static func triangle(_ a: (CGFloat, CGFloat), _ b: (CGFloat, CGFloat), _ c: (CGFloat, CGFloat)) {
        let path = NSBezierPath()
        path.move(to: NSPoint(x: a.0, y: a.1))
        path.line(to: NSPoint(x: b.0, y: b.1))
        path.line(to: NSPoint(x: c.0, y: c.1))
        path.close()
        path.fill()
    }
}
