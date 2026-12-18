import PadbarKit
import SwiftUI

struct RemoteView: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 12) {
            header
            if let message = model.errorMessage {
                Text(message)
                    .font(.callout)
                    .foregroundStyle(.red)
                    .frame(maxWidth: .infinity, alignment: .leading)
            }
            if model.pairingStep != .idle || model.selected == nil {
                PairingView(model: model)
            } else if case .failed(let error) = model.status, error == .notPaired || error == .certificateChanged,
                let device = model.selected
            {
                Text(error.localizedDescription)
                Button("Pair again") { model.repair(device) }
            } else {
                controls.disabled(model.status != .connected)
                if model.status == .connected {
                    AppGrid(model: model, preferences: model.preferences)
                    TextEntry(model: model)
                }
            }
            Divider()
            footer
        }
        .padding(16)
        .frame(width: 288)
        .buttonStyle(PillButtonStyle())
        .foregroundStyle(Theme.ink)
        .tint(Theme.iris)
        .background(Theme.canvas)
    }

    private var header: some View {
        HStack {
            Menu(model.selected?.name ?? "No TV") {
                ForEach(model.list.devices) { device in
                    Button(device.name) { model.select(device) }
                }
                if !model.unpaired.isEmpty { Divider() }
                ForEach(model.unpaired) { tv in
                    Button("Pair with \(tv.name)") { model.pair(with: tv) }
                }
            }
            .fixedSize()
            Spacer()
            StatusLabel(model: model)
            KeyButton(model: model, key: .power, symbol: "power", title: "Power")
                .disabled(model.status != .connected)
        }
    }

    private var controls: some View {
        VStack(spacing: 12) {
            VStack(spacing: 4) {
                KeyButton(model: model, key: .up, symbol: "chevron.up", title: "Up")
                HStack(spacing: 4) {
                    KeyButton(model: model, key: .left, symbol: "chevron.left", title: "Left")
                    KeyButton(model: model, key: .select, symbol: "circle.fill", title: "Select")
                        .buttonStyle(PillButtonStyle(primary: true))
                    KeyButton(model: model, key: .right, symbol: "chevron.right", title: "Right")
                }
                KeyButton(model: model, key: .down, symbol: "chevron.down", title: "Down")
            }
            HStack {
                KeyButton(model: model, key: .back, symbol: "arrow.uturn.backward", title: "Back")
                KeyButton(model: model, key: .home, symbol: "house", title: "Home")
                KeyButton(model: model, key: .menu, symbol: "line.3.horizontal", title: "Menu")
                KeyButton(model: model, key: .allApps, symbol: "square.grid.2x2", title: "Apps")
            }
            HStack {
                KeyButton(model: model, key: .rewind, symbol: "backward.fill", title: "Rewind")
                KeyButton(model: model, key: .playPause, symbol: "playpause.fill", title: "Play or pause")
                KeyButton(model: model, key: .fastForward, symbol: "forward.fill", title: "Fast forward")
            }
            HStack {
                KeyButton(model: model, key: .volumeDown, symbol: "speaker.minus", title: "Volume down")
                KeyButton(model: model, key: .mute, symbol: "speaker.slash", title: "Mute")
                KeyButton(model: model, key: .volumeUp, symbol: "speaker.plus", title: "Volume up")
                if let volume = model.state.volume, volume.maximum > 0 {
                    Text(volume.muted ? "Muted" : "\(volume.level)/\(volume.maximum)")
                        .monospacedDigit()
                        .foregroundStyle(Theme.muted)
                }
            }
        }
    }

    private var footer: some View {
        HStack {
            Button("Keyboard") { model.showRemoteMode() }
                .help("Remote mode (\(model.preferences.hotKey.label))")
            Spacer()
            Button("Settings") { model.showSettings() }
            Button("Quit") { NSApp.terminate(nil) }
        }
    }
}

struct KeyButton: View {
    let model: AppModel
    let key: RemoteKey
    let symbol: String
    let title: String

    var body: some View {
        Button {
            model.press(key)
        } label: {
            Image(systemName: symbol).frame(width: 28, height: 20)
        }
        .help(title)
        .accessibilityLabel(title)
    }
}

struct StatusLabel: View {
    @ObservedObject var model: AppModel

    var body: some View {
        HStack(spacing: 4) {
            Circle().fill(color).frame(width: 7, height: 7)
            Text(text).font(.callout).foregroundStyle(Theme.muted)
        }
        .accessibilityElement(children: .combine)
    }

    private var asleep: Bool { model.state.isOn == false }

    private var text: String {
        switch model.status {
        case .connected: return asleep ? "Asleep" : "Online"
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

private struct PairingView: View {
    @ObservedObject var model: AppModel
    @State private var code = ""
    @State private var address = ""

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            switch model.pairingStep {
            case .idle:
                Text("Choose your TV").font(.headline)
                if model.unpaired.isEmpty {
                    Text("Searching the network…").foregroundStyle(Theme.muted)
                }
                ForEach(model.unpaired) { tv in
                    Button(tv.name) { model.pair(with: tv) }
                }
                HStack {
                    TextField("IP address", text: $address)
                        .onSubmit { model.pair(address: address) }
                    Button("Pair") { model.pair(address: address) }
                }
            case .connecting(let name):
                ProgressView("Connecting to \(name)…")
                Button("Cancel") { model.cancelPairing() }
            case .enterCode(let name):
                Text("Enter the code shown on \(name)")
                TextField("6 characters", text: $code)
                    .font(.system(.title2, design: .monospaced))
                    .onSubmit { model.submit(code: code) }
                HStack {
                    Button("Cancel") { model.cancelPairing() }
                    Spacer()
                    Button("Pair") { model.submit(code: code) }
                        .buttonStyle(PillButtonStyle(primary: true))
                        .disabled(code.count != 6)
                }
            }
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .onChange(of: model.pairingStep) { _ in code = "" }
    }
}

private struct AppGrid: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences

    var body: some View {
        LazyVGrid(columns: Array(repeating: GridItem(.flexible()), count: 3), spacing: 6) {
            ForEach(preferences.apps) { app in
                Button {
                    model.launch(app)
                } label: {
                    Text(app.name).lineLimit(1).frame(maxWidth: .infinity)
                }
            }
        }
    }
}

private struct TextEntry: View {
    let model: AppModel
    @State private var text = ""

    var body: some View {
        HStack {
            TextField("Type on the TV", text: $text)
                .onSubmit(send)
            Button("Send", action: send).disabled(text.isEmpty)
        }
    }

    private func send() {
        model.type(text)
        text = ""
    }
}
