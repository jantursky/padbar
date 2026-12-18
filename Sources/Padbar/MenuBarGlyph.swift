import AppKit

/// The logo mark as a template image: the D-pad with its arrows and bar cut out.
enum MenuBarGlyph {
    static let image: NSImage = {
        let image = NSImage(size: NSSize(width: 18, height: 18), flipped: true) { rect in
            // Drawn on the 64-unit grid of the logo, cropped to the cross.
            let transform = NSAffineTransform()
            transform.scale(by: rect.width / 52)
            transform.translateX(by: -6, yBy: -6)
            transform.concat()

            NSColor.black.setFill()
            NSBezierPath(roundedRect: NSRect(x: 22.5, y: 8, width: 19, height: 48), xRadius: 5, yRadius: 5).fill()
            NSBezierPath(roundedRect: NSRect(x: 8, y: 22.5, width: 48, height: 19), xRadius: 5, yRadius: 5).fill()

            NSGraphicsContext.current?.compositingOperation = .destinationOut
            triangle((32, 11), (38, 18), (26, 18))
            triangle((32, 53), (26, 46), (38, 46))
            triangle((11, 32), (18, 26), (18, 38))
            NSBezierPath(roundedRect: NSRect(x: 24, y: 27.5, width: 27, height: 9), xRadius: 4.5, yRadius: 4.5).fill()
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
