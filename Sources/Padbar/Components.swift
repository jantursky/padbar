import AppKit
import SwiftUI

extension View {
    /// A translucent group of rows, as used in settings.
    func card() -> some View {
        let shape = RoundedRectangle(cornerRadius: 16, style: .continuous)
        return padding(.horizontal, 14)
            .background(shape.fill(Color.primary.opacity(0.06)))
            .overlay(shape.strokeBorder(Color.white.opacity(0.2)))
    }
}

struct KeyChip: View {
    let label: String

    var body: some View {
        Text(label)
            .font(.system(size: 12, weight: .semibold))
            .padding(.horizontal, 11)
            .frame(minWidth: 28, minHeight: 26)
            .background(RoundedRectangle(cornerRadius: 8, style: .continuous).fill(Color.primary.opacity(0.08)))
    }
}

/// A round badge with an icon on top of a short explanation, for states without a remote.
struct Notice<Actions: View>: View {
    let symbol: String
    var tint = Color.secondary
    let title: String
    let detail: String
    @ViewBuilder var actions: Actions

    var body: some View {
        VStack(spacing: 10) {
            Image(systemName: symbol)
                .font(.system(size: 28, weight: .semibold))
                .foregroundStyle(tint)
                .frame(width: 72, height: 72)
                .glass(Circle())
                .accessibilityHidden(true)
            Text(title).font(.system(size: 15, weight: .bold))
            Text(detail).font(.system(size: 11)).foregroundStyle(.secondary)
            actions.padding(.top, 8)
        }
        .multilineTextAlignment(.center)
        .frame(maxWidth: .infinity)
        .padding(.vertical, 36)
    }
}

/// Puts a SwiftUI view on a window that lets the desktop shine through.
@MainActor
func glassContent<Content: View>(_ view: Content) -> NSView {
    let effect = NSVisualEffectView()
    effect.material = .popover
    effect.blendingMode = .behindWindow
    effect.state = .active
    let host = NSHostingView(rootView: view)
    host.translatesAutoresizingMaskIntoConstraints = false
    effect.addSubview(host)
    NSLayoutConstraint.activate([
        host.leadingAnchor.constraint(equalTo: effect.leadingAnchor),
        host.trailingAnchor.constraint(equalTo: effect.trailingAnchor),
        host.topAnchor.constraint(equalTo: effect.topAnchor),
        host.bottomAnchor.constraint(equalTo: effect.bottomAnchor),
    ])
    return effect
}

/// The name of a virtual key code on an ANSI keyboard.
func keyLabel(_ code: UInt16) -> String {
    let names: [UInt16: String] = [
        0: "A", 1: "S", 2: "D", 3: "F", 4: "H", 5: "G", 6: "Z", 7: "X", 8: "C", 9: "V", 11: "B", 12: "Q",
        13: "W", 14: "E", 15: "R", 16: "Y", 17: "T", 18: "1", 19: "2", 20: "3", 21: "4", 22: "6", 23: "5",
        24: "+", 25: "9", 26: "7", 27: "−", 28: "8", 29: "0", 31: "O", 32: "U", 34: "I", 35: "P", 36: "Return",
        37: "L", 38: "J", 40: "K", 43: ",", 45: "N", 46: "M", 47: ".", 48: "Tab", 49: "Space", 51: "Delete",
        53: "Esc", 69: "Num +", 76: "Enter", 78: "Num −", 123: "←", 124: "→", 125: "↓", 126: "↑",
    ]
    return names[code] ?? "Key \(code)"
}
