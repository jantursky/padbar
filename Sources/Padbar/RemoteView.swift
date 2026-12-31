import PadbarKit
import SwiftUI

struct RemoteView: View {
    @ObservedObject var model: AppModel
    @AppStorage("inputMode") private var mode = InputMode.buttons

    var body: some View {
        VStack(spacing: 12) {
            Text("Padbar")
                .font(.system(size: 11, weight: .semibold))
                .foregroundStyle(.secondary)
            if !pairing { header }
            if let message = model.errorMessage, !pairing {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if pairing {
                PairingView(model: model)
            } else {
                connection
            }
            footer
        }
        .padding(16)
        .frame(width: 344)
        .tint(Theme.iris)
        .background(PopoverKeys(model: model))
        .fitsWindowHeight()
    }

    private var pairing: Bool { model.pairingStep != .idle || model.selected == nil }

    @ViewBuilder
    private var connection: some View {
        let name = model.selected?.name ?? "TV"
        switch model.status {
        case .failed(let error) where error == .notPaired || error == .certificateChanged:
            Notice(
                symbol: "exclamationmark", tint: .orange, title: "Pairing is no longer valid",
                detail: error.localizedDescription
            ) {
                Button {
                    if let device = model.selected { model.repair(device) }
                } label: {
                    Text("Pair again").padding(.horizontal, 22).frame(height: 34)
                }
                .buttonStyle(.glassPrimary)
            }
        case .connected where model.state.isOn == false:
            Notice(symbol: "moon.zzz.fill", title: "\(name) is asleep", detail: "Press power to wake it") {
                Button {
                    model.press(.power)
                } label: {
                    Label("Wake", systemImage: "power").padding(.horizontal, 22).frame(height: 34)
                }
                .buttonStyle(.glassPrimary)
            }
        case .connected:
            Picker("Input", selection: $mode) {
                Text("Buttons").tag(InputMode.buttons)
                Text("Touch").tag(InputMode.touch)
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            controls
            AppGrid(model: model, preferences: model.preferences)
            if model.preferences.textInput { TextEntry(model: model) }
        case .connecting:
            Notice(symbol: "wifi", title: "Connecting to \(name)…", detail: "This takes a few seconds") {
                ProgressView().controlSize(.small)
            }
        case .disconnected, .failed:
            Notice(symbol: "wifi.slash", title: "\(name) is offline", detail: "Padbar keeps trying to reconnect") {
                VStack(spacing: 8) {
                    if model.selected?.mac != nil {
                        Button {
                            model.wakeSelected()
                        } label: {
                            Label("Wake on LAN", systemImage: "power").padding(.horizontal, 22).frame(height: 34)
                        }
                        .buttonStyle(.glassPrimary)
                    } else {
                        Text("Add the TV's MAC address in Settings to wake it from here.")
                            .font(.system(size: 10))
                            .foregroundStyle(.secondary)
                    }
                    Text("Same network? Is Local Network access allowed?")
                        .font(.system(size: 10))
                        .foregroundStyle(.secondary)
                }
            }
        }
    }

    private var header: some View {
        HStack {
            VStack(alignment: .leading, spacing: 2) {
                Menu(model.selected?.name ?? "No TV") {
                    ForEach(model.list.devices) { device in
                        Button(device.name) { model.select(device) }
                    }
                    if !model.unpaired.isEmpty { Divider() }
                    ForEach(model.unpaired) { tv in
                        Button("Pair with \(tv.name)") { model.pair(with: tv) }
                    }
                }
                .menuStyle(.borderlessButton)
                .font(.system(size: 15, weight: .bold))
                .fixedSize()
                StatusLabel(model: model)
            }
            Spacer()
            KeyButton(model: model, key: .power, symbol: "power", title: "Power", height: 34)
                .foregroundStyle(.red)
                .frame(width: 34)
                .disabled(model.status != .connected)
        }
    }

    private var controls: some View {
        VStack(spacing: 10) {
            switch mode {
            case .buttons: DirectionPad(model: model)
            case .touch: TouchSurface(model: model)
            }
            HStack(spacing: 10) {
                textKey(.back, "Back")
                textKey(.home, "Home")
                textKey(.menu, "Menu")
                textKey(.allApps, "Apps")
            }
            HStack(spacing: 10) {
                KeyGroup(
                    model: model,
                    keys: [
                        (.rewind, "backward.fill", "Rewind"),
                        (.playPause, "playpause.fill", "Play or pause"),
                        (.fastForward, "forward.fill", "Fast forward"),
                    ])
                KeyGroup(
                    model: model,
                    keys: [
                        (.volumeDown, "minus", "Volume down"),
                        (.mute, model.state.volume?.muted == true ? "speaker.slash.fill" : "speaker.wave.2", "Mute"),
                        (.volumeUp, "plus", "Volume up"),
                    ]
                )
                .frame(width: 132)
            }
        }
    }

    private func textKey(_ key: RemoteKey, _ title: String) -> some View {
        let shape = RoundedRectangle(cornerRadius: 11, style: .continuous)
        return HoldKey(model: model, key: key, title: title, highlight: shape) {
            Text(title)
                .font(.system(size: 12, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: 34)
                .glass(shape)
        }
    }

    private var footer: some View {
        HStack {
            Button("Keyboard mode  \(model.preferences.hotKey.label)") { model.showRemoteMode() }
            Spacer()
            Button("Settings") { model.showSettings() }
            Button("Quit") { NSApp.terminate(nil) }
        }
        .buttonStyle(.plain)
        .font(.system(size: 11))
        .foregroundStyle(.secondary)
    }
}

private enum InputMode: String {
    case buttons, touch
}

struct KeyButton: View {
    let model: AppModel
    let key: RemoteKey
    let symbol: String
    let title: String
    var height: CGFloat = 30

    var body: some View {
        HoldKey(model: model, key: key, title: title, highlight: Capsule()) {
            Image(systemName: symbol)
                .font(.system(size: 12, weight: .semibold))
                .frame(maxWidth: .infinity, minHeight: height)
                .glass(Capsule())
        }
    }
}

/// Several keys sharing one glass capsule.
private struct KeyGroup: View {
    let model: AppModel
    let keys: [(key: RemoteKey, symbol: String, title: String)]

    var body: some View {
        HStack(spacing: 0) {
            ForEach(keys, id: \.key) { item in
                HoldKey(model: model, key: item.key, title: item.title, highlight: Capsule()) {
                    Image(systemName: item.symbol).frame(maxWidth: .infinity, minHeight: 38)
                }
            }
        }
        .glass(Capsule())
    }
}

private struct DirectionPad: View {
    let model: AppModel

    var body: some View {
        ZStack {
            Color.clear.glass(Circle())
            arrow(.up, "chevron.up", "Up").offset(y: -76)
            arrow(.down, "chevron.down", "Down").offset(y: 76)
            arrow(.left, "chevron.left", "Left").offset(x: -76)
            arrow(.right, "chevron.right", "Right").offset(x: 76)
            HoldKey(model: model, key: .select, title: "Select", highlight: Circle()) {
                Text("OK")
                    .font(.system(size: 18, weight: .bold))
                    .foregroundStyle(.white)
                    .frame(width: 82, height: 82)
                    .glass(Circle(), tint: Theme.iris)
            }
        }
        .frame(width: 204, height: 204)
        .padding(.vertical, 4)
    }

    private func arrow(_ key: RemoteKey, _ symbol: String, _ title: String) -> some View {
        HoldKey(model: model, key: key, title: title, highlight: Circle()) {
            Image(systemName: symbol)
                .font(.system(size: 18, weight: .semibold))
                .frame(width: 52, height: 52)
        }
    }
}

struct StatusLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.system(size: 11)).foregroundStyle(.secondary).lineLimit(1)
        }
        .accessibilityElement(children: .combine)
    }

    private var asleep: Bool { model.state.isOn == false }

    private var detail: String {
        var parts = [asleep ? "Asleep" : "Online"]
        if !asleep, let app = model.preferences.apps.first(where: { $0.link == model.state.currentApp }) {
            parts.append(app.name)
        }
        if let volume = model.state.volume, volume.maximum > 0 {
            parts.append(volume.muted ? "Muted" : "Volume \(volume.level)/\(volume.maximum)")
        }
        return parts.joined(separator: " · ")
    }

    private var text: String {
        switch model.status {
        case .connected: return detail
        case .connecting: return "Connecting"
        case .disconnected, .failed: return "Offline"
        }
    }

    private var color: Color {
        switch model.status {
        case .connected: return asleep ? .orange : .green
        case .connecting: return .yellow
        case .disconnected, .failed: return .gray
        }
    }
}

private struct AppGrid: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 5), spacing: 8) {
            ForEach(preferences.apps) { app in
                tile(app.name, mark: String(app.name.prefix(1)), tint: tint(app.name)) { model.launch(app) }
            }
            tile("Add", mark: "+", tint: nil) { model.showSettings() }
        }
    }

    private func tile(_ name: String, mark: String, tint: Color?, action: @escaping () -> Void) -> some View {
        VStack(spacing: 5) {
            Button(action: action) {
                Text(mark).font(.system(size: 21, weight: .bold)).frame(width: 50, height: 50)
            }
            .buttonStyle(GlassButtonStyle(shape: RoundedRectangle(cornerRadius: 13, style: .continuous), tint: tint))
            .accessibilityLabel(name)
            Text(name).font(.system(size: 10)).foregroundStyle(.secondary).lineLimit(1)
        }
    }

    /// A stable colour per name, so that no brand artwork is needed.
    private func tint(_ name: String) -> Color {
        let hue = name.unicodeScalars.reduce(0) { ($0 * 31 + Int($1.value)) % 360 }
        return Color(hue: Double(hue) / 360, saturation: 0.75, brightness: 0.8).opacity(0.85)
    }
}

private struct TextEntry: View {
    let model: AppModel
    @State private var text = ""

    var body: some View {
        HStack {
            TextField("Type on TV…", text: $text)
                .textFieldStyle(.plain)
                .onSubmit(send)
            Button(action: send) {
                Text("Send").padding(.horizontal, 12).frame(height: 26)
            }
            .buttonStyle(.glassPrimary)
            .disabled(text.isEmpty)
        }
        .padding(.leading, 12)
        .padding(4)
        .background(RoundedRectangle(cornerRadius: 17, style: .continuous).fill(Color.primary.opacity(0.07)))
    }

    private func send() {
        guard !text.isEmpty else { return }
        model.type(text)
        text = ""
    }
}
