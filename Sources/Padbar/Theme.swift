import SwiftUI

/// Colours and glass surfaces from design/DESIGN.md.
enum Theme {
    static let iris = Color(.sRGB, red: 0, green: 0.21, blue: 1)
}

extension View {
    /// Liquid Glass on macOS 26 and later, a translucent material before that.
    @ViewBuilder
    func glass<S: InsettableShape>(_ shape: S, tint: Color? = nil) -> some View {
        #if compiler(>=6.2)
            if #available(macOS 26, *) {
                glassEffect(.regular.tint(tint).interactive(), in: shape)
            } else {
                material(shape, tint: tint)
            }
        #else
            material(shape, tint: tint)
        #endif
    }

    private func material<S: InsettableShape>(_ shape: S, tint: Color?) -> some View {
        background(shape.fill(tint ?? Color.clear))
            .background(.ultraThinMaterial, in: shape)
            .overlay(shape.strokeBorder(Color.white.opacity(0.3)))
    }
}

/// A glass button; `tint` colours the glass for the primary action.
struct GlassButtonStyle<S: InsettableShape>: ButtonStyle {
    var shape: S
    var tint: Color?

    func makeBody(configuration: Configuration) -> some View {
        Surface(configuration: configuration, shape: shape, tint: tint)
    }

    private struct Surface: View {
        let configuration: Configuration
        let shape: S
        let tint: Color?
        @Environment(\.isEnabled) private var isEnabled

        var body: some View {
            configuration.label
                .font(.system(size: 12, weight: .semibold))
                .foregroundStyle(tint == nil ? Color.primary : Color.white)
                .contentShape(shape)
                .glass(shape, tint: tint)
                .opacity(isEnabled ? (configuration.isPressed ? 0.7 : 1) : 0.4)
        }
    }
}

extension ButtonStyle where Self == GlassButtonStyle<Capsule> {
    static var glassPill: GlassButtonStyle<Capsule> { GlassButtonStyle(shape: Capsule()) }
    static var glassPrimary: GlassButtonStyle<Capsule> { GlassButtonStyle(shape: Capsule(), tint: Theme.iris) }
}
