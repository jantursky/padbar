// Renders Support/AppIcon.icns and the touch icon from the SVGs.
// Run from the repository root: swift scripts/icons.swift
import AppKit

func png(_ source: String, size: Int) -> Data {
    guard let image = NSImage(contentsOfFile: source),
          let bitmap = NSBitmapImageRep(
            bitmapDataPlanes: nil, pixelsWide: size, pixelsHigh: size, bitsPerSample: 8, samplesPerPixel: 4,
            hasAlpha: true, isPlanar: false, colorSpaceName: .deviceRGB, bytesPerRow: 0, bitsPerPixel: 0)
    else { fatalError("cannot render \(source)") }
    NSGraphicsContext.saveGraphicsState()
    NSGraphicsContext.current = NSGraphicsContext(bitmapImageRep: bitmap)
    image.draw(in: NSRect(x: 0, y: 0, width: size, height: size))
    NSGraphicsContext.restoreGraphicsState()
    return bitmap.representation(using: .png, properties: [:])!
}

let set = URL(fileURLWithPath: NSTemporaryDirectory()).appendingPathComponent("Padbar.iconset")
try? FileManager.default.createDirectory(at: set, withIntermediateDirectories: true)
for points in [16, 32, 128, 256, 512] {
    try png("Support/AppIcon.svg", size: points).write(to: set.appendingPathComponent("icon_\(points)x\(points).png"))
    try png("Support/AppIcon.svg", size: points * 2).write(to: set.appendingPathComponent("icon_\(points)x\(points)@2x.png"))
}
let iconutil = try Process.run(
    URL(fileURLWithPath: "/usr/bin/iconutil"), arguments: ["-c", "icns", set.path, "-o", "Support/AppIcon.icns"])
iconutil.waitUntilExit()
try png("apps/docs/public/logo.svg", size: 180).write(to: URL(fileURLWithPath: "apps/docs/public/apple-touch-icon.png"))
