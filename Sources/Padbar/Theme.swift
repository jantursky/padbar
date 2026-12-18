import AppKit
import SwiftUI

/// Colours from design/DESIGN.md, resolved for the current appearance.
enum Theme {
    static let canvas = color(light: 0xFFFFFF, dark: 0x05061B)
    static let ink = color(light: 0x141414, dark: 0xF4F4F6)
    static let muted = color(light: 0x656565, dark: 0xA5A6B5)
    static let hairline = color(light: 0xE5E7EB, dark: 0x26283F)
    static let iris = color(light: 0x0036FF, dark: 0x2F5BFF)
    static let wash = color(light: 0xE1ECFF, dark: 0x16204A)

    private static func color(light: UInt32, dark: UInt32) -> Color {
        Color(
            nsColor: NSColor(name: nil) { appearance in
                let hex = appearance.bestMatch(from: [.aqua, .darkAqua]) == .darkAqua ? dark : light
                return NSColor(
                    srgbRed: CGFloat(hex >> 16 & 0xFF) / 255,
                    green: CGFloat(hex >> 8 & 0xFF) / 255,
                    blue: CGFloat(hex & 0xFF) / 255,
                    alpha: 1
                )
            })
    }
}

/// Pill button: hairline outline, or filled iris for the primary action.
struct PillButtonStyle: ButtonStyle {
    var primary = false

    func makeBody(configuration: Configuration) -> some View {
        Pill(configuration: configuration, primary: primary)
    }

    private struct Pill: View {
        let configuration: Configuration
        let primary: Bool
        @Environment(\.isEnabled) private var isEnabled
        @State private var hovering = false

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(primary ? Color.white : Theme.ink)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(Capsule().fill(fill))
                .overlay(Capsule().strokeBorder(primary ? Color.clear : Theme.hairline))
                .contentShape(Capsule())
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
                .onHover { hovering = $0 }
        }

        private var fill: Color {
            if primary { return Theme.iris.opacity(hovering ? 0.9 : 1) }
            return hovering && isEnabled ? Theme.wash : Color.clear
        }
    }
}
