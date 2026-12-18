// Renders Support/AppIcon.icns and the touch icon from Support/AppIcon.png.
// Run from the repository root: swift scripts/icons.swift
import AppKit

guard let art = NSImage(contentsOfFile: "Support/AppIcon.png") else { fatalError("cannot read Support/AppIcon.png") }

/// Draws the artwork into a square, with `margin` as a fraction of the side left around it.
func png(size: Int, margin: CGFloat) -> Data {
    guard let bitmap = NSBitmapImageRep(
        bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
        hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { fatalError("cannot create a bitmap") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    NSGraphicsContext.current?.imageInterpolation = .high
    let side = CGFloat(size)
    if margin > 0 {
        let shadow = NSShadow()
        shadow.shadowColor = NSColor(srgbRed: 0.45, green: 0.12, blue: 0.06, alpha: 0.3)
        shadow.shadowOffset = NSSize(width: 0, height: -side * 0.012)
        shadow.shadowBlurRadius = side * 0.028
        shadow.set()
    }
    art.draw(in: NSRect(x: 0, y: 0, width: side, height: side).insetBy(dx: side * margin, dy: side * margin))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

// macOS icons keep a margin around the tile: 824 of 1024 points.
let margin: CGFloat = 100.0 / 1024
let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Padbar.iconset")
try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try png(size: points, margin: margin).write(to: set.appendingPathComponent("icon_\(points)x\(points).png"))
    try png(size: points * 2, margin: margin).write(to: set.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
let iconutil = try Process.run(
    URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "Support/AppIcon.icns"])
iconutil.waitUntilExit()
try png(size: 180, margin: 0).write(to: URL(fileURLWithPath: "apps/docs/public/apple-touch-icon.png"))
