import AppKit
import PadbarKit
import ServiceManagement
import SwiftUI

@MainActor
final class SettingsWindowController {
    private unowned let model: AppModel
    private var window: NSWindow?

    init(model: AppModel) {
        self.model = model
    }

    func show() {
        if window == nil {
            let new = NSWindow(
                contentRect: NSRect(x: 0, y: 0, width: 460, height: 440),
                styleMask: [.titled, .closable, .fullSizeContentView],
                backing: .buffered,
                defer: false
            )
            new.title = "Padbar Settings"
            new.titlebarAppearsTransparent = true
            new.contentView = glassContent(SettingsView(model: model, preferences: model.preferences))
            new.isReleasedWhenClosed = false
            new.center()
            window = new
        }
        NSApp.activate(ignoringOtherApps: true)
        window?.makeKeyAndOrderFront(nil)
    }
}

struct SettingsView: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences
    @State private var tab = Tab.general

    private enum Tab: String, CaseIterable {
        case general = "General"
        case keys = "Keys"
        case apps = "Apps"
        case voice = "Voice"
        case devices = "Devices"
    }

    var body: some View {
        VStack(spacing: 16) {
            Picker("Section", selection: $tab) {
                ForEach(Tab.allCases, id: \.self) { Text($0.rawValue).tag($0) }
            }
            .pickerStyle(.segmented)
            .labelsHidden()
            .fixedSize()
            Group {
                switch tab {
                case .general: GeneralSettings(model: model, preferences: preferences)
                case .keys: KeySettings(preferences: preferences)
                case .apps: AppSettings(preferences: preferences)
                case .voice: VoiceSettings()
                case .devices: DeviceSettings(model: model)
                }
            }
            .frame(maxHeight: .infinity, alignment: .top)
        }
        .padding(22)
        .frame(width: 460, height: 410)
        .tint(Theme.iris)
    }
}

private struct Caption: View {
    let text: String

    init(_ text: String) {
        self.text = text
    }

    var body: some View {
        Text(text)
            .font(.system(size: 11))
            .foregroundStyle(.secondary)
            .frame(maxWidth: .infinity, alignment: .leading)
    }
}

private struct GeneralSettings: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var error: String?

    var body: some View {
        VStack(spacing: 12) {
            VStack(spacing: 0) {
                HStack {
                    Text("Launch at login")
                    Spacer()
                    Toggle("Launch at login", isOn: $launchAtLogin)
                        .toggleStyle(.switch)
                        .labelsHidden()
                        .onChange(of: launchAtLogin, perform: setLaunchAtLogin)
                }
                .frame(height: 48)
                Divider()
                HStack {
                    Text("Remote mode shortcut")
                    Spacer()
                    KeyRecorder(title: preferences.hotKey.label) { event in
                        guard let shortcut = Shortcut(event: event) else { return false }
                        preferences.hotKey = shortcut
                        model.registerHotKey()
                        return true
                    }
                }
                .frame(height: 48)
                Divider()
                HStack {
                    Text("Type on the TV")
                    Spacer()
                    Toggle("Type on the TV", isOn: Binding(get: { preferences.textInput }, set: model.setTextInput))
                        .toggleStyle(.switch)
                        .labelsHidden()
                }
                .frame(height: 48)
            }
            .card()
            Caption("Turn off if the TV switches its keyboard when Padbar connects.")
            VolumeSettings(model: model, preferences: preferences)
            if let error { Text(error).foregroundStyle(.red) }
            Caption("No account, no cloud. Everything stays on this Mac.")
        }
    }

    private func setLaunchAtLogin(_ enabled: Bool) {
        guard enabled != (SMAppService.mainApp.status == .enabled) else { return }
        do {
            try enabled ? SMAppService.mainApp.register() : SMAppService.mainApp.unregister()
            error = nil
        } catch {
            self.error = error.localizedDescription
            launchAtLogin = SMAppService.mainApp.status == .enabled
        }
    }
}

private struct VolumeSettings: View {
    @ObservedObject var model: AppModel
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Volume goes to")
                Spacer()
                Picker("Volume goes to", selection: selection) {
                    Text(model.selected?.name ?? "The paired TV").tag(String?.none)
                    ForEach(names, id: \.self) { Text($0).tag(String?.some($0)) }
                }
                .labelsHidden()
                .fixedSize()
            }
            .frame(height: 48)
            .card()
            Caption(model.volumeNote ?? "Pick your Samsung TV if the volume keys do nothing.")
        }
    }

    private var names: [String] {
        let found = model.samsungTVs.map(\.name)
        guard let current = preferences.volumeTV?.name, !found.contains(current) else { return found }
        return found + [current]
    }

    private var selection: Binding<String?> {
        Binding(get: { preferences.volumeTV?.name }, set: { model.chooseVolumeTV(named: $0) })
    }
}

/// Shows the current value and, after a click, hands the next key press to `capture`.
private struct KeyRecorder: View {
    let title: String
    let capture: (NSEvent) -> Bool
    @State private var monitor: Any?

    var body: some View {
        Button {
            guard monitor == nil else { return stop() }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if capture(event) { stop() }
                return nil
            }
        } label: {
            KeyChip(label: monitor == nil ? title : "Press keys…")
        }
        .buttonStyle(.plain)
        .onDisappear(perform: stop)
    }

    private func stop() {
        monitor.map(NSEvent.removeMonitor)
        monitor = nil
    }
}

private struct KeySettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(spacing: 10) {
            Caption("Click a key, then press the Mac key to use for it.")
            ScrollView {
                VStack(spacing: 0) {
                    ForEach(RemoteKey.allCases, id: \.self) { key in
                        HStack(spacing: 10) {
                            Text(key.name.replacingOccurrences(of: "-", with: " ").capitalized)
                            Spacer()
                            KeyRecorder(title: assigned(key)) { event in
                                preferences.mapping.bind(event.keyCode, to: key)
                                return true
                            }
                            Button("Clear") {
                                for code in codes(key) { preferences.mapping.bind(code, to: nil) }
                            }
                            .buttonStyle(.plain)
                            .font(.system(size: 12))
                            .foregroundStyle(.secondary)
                            .disabled(codes(key).isEmpty)
                        }
                        .frame(height: 36)
                        Divider()
                    }
                }
                .card()
            }
            HStack {
                Button("Restore defaults") { preferences.mapping = .standard }
                Spacer()
            }
        }
    }

    private func codes(_ key: RemoteKey) -> [UInt16] {
        preferences.mapping.bindings.filter { $0.value == key }.keys.sorted()
    }

    private func assigned(_ key: RemoteKey) -> String {
        codes(key).isEmpty ? "Add" : codes(key).map(keyLabel).joined(separator: ", ")
    }
}

private struct AppSettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(spacing: 10) {
            Caption("A link is a URL or an Android package name. Drag to reorder.")
            List {
                ForEach($preferences.apps) { $app in
                    HStack(spacing: 10) {
                        Image(systemName: "line.3.horizontal").foregroundStyle(.tertiary)
                        TextField("Name", text: $app.name)
                            .font(.system(size: 12, weight: .semibold))
                            .frame(width: 90)
                        TextField("Link", text: $app.link).foregroundStyle(.secondary)
                        Button("Remove") { preferences.apps.removeAll { $0.id == app.id } }
                            .buttonStyle(.plain)
                            .foregroundStyle(.red)
                    }
                    .textFieldStyle(.plain)
                    .frame(height: 30)
                }
                .onMove { preferences.apps.move(fromOffsets: $0, toOffset: $1) }
            }
            .scrollContentBackground(.hidden)
            .background(RoundedRectangle(cornerRadius: 16, style: .continuous).fill(Color.primary.opacity(0.06)))
            HStack {
                Button("Add app") { preferences.apps.append(AppShortcut(name: "New app", link: "")) }
                Spacer()
                Button("Restore defaults") { preferences.apps = AppShortcut.defaults }
            }
        }
    }
}

private struct VoiceSettings: View {
    private static let commands = PadbarShortcuts.appShortcuts.count

    var body: some View {
        VStack(spacing: 12) {
            VStack(alignment: .leading, spacing: 10) {
                Text("Say a command from any app")
                    .font(.system(size: 13, weight: .semibold))
                Text("1. Open Accessibility settings and choose Vocal Shortcuts.")
                Text("2. Add one and pick a Padbar action, such as Volume Up.")
                Text("3. Type your phrase, such as “Hey Padbar, volume up”, then say it when asked.")
            }
            .font(.system(size: 12))
            .fixedSize(horizontal: false, vertical: true)
            .frame(maxWidth: .infinity, alignment: .leading)
            .padding(.vertical, 12)
            .card()
            HStack {
                Button("Open Accessibility settings") { open("x-apple.systempreferences:com.apple.Accessibility-Settings.extension") }
                Button("Open Shortcuts") { open("shortcuts://") }
                Spacer()
            }
            Caption(
                "Padbar has \(Self.commands) ready actions, so there is nothing to build in Shortcuts. Vocal Shortcuts needs a Mac with Apple silicon."
            )
        }
    }

    private func open(_ address: String) {
        if let url = URL(string: address) { NSWorkspace.shared.open(url) }
    }
}

private struct DeviceSettings: View {
    @ObservedObject var model: AppModel

    var body: some View {
        VStack(spacing: 10) {
            if model.list.devices.isEmpty {
                Caption("No TV paired yet. Pick one from the menu bar.")
            } else {
                ScrollView {
                    VStack(spacing: 0) {
                        ForEach(model.list.devices) { device in
                            HStack(spacing: 12) {
                                VStack(alignment: .leading, spacing: 2) {
                                    Text(device.name).font(.system(size: 13, weight: .semibold))
                                    Text(device.host).font(.system(size: 11)).foregroundStyle(.secondary)
                                    MACField(model: model, device: device)
                                }
                                Spacer()
                                if device.id == model.selected?.id { StatusLabel(model: model) }
                                Button("Forget", role: .destructive) { model.forget(device) }
                            }
                            .frame(height: 56)
                            Divider()
                        }
                    }
                    .card()
                }
                Caption(
                    "Forgetting a TV removes its key from your Keychain. Wake needs the TV's MAC address, which is in its network settings."
                )
            }
        }
    }
}

/// Edits a TV's MAC address. Empty clears it; anything else must be a MAC address.
private struct MACField: View {
    @ObservedObject var model: AppModel
    let device: Device
    @State private var text = ""
    @State private var invalid = false

    var body: some View {
        HStack(spacing: 6) {
            TextField("MAC address", text: $text)
                .textFieldStyle(.roundedBorder)
                .font(.system(size: 11))
                .frame(width: 150)
                .onSubmit(save)
            if invalid {
                Text("Not a MAC address").font(.system(size: 11)).foregroundStyle(.red)
            }
        }
        .onAppear { text = device.mac ?? "" }
        .help("Find the Ethernet or Wi-Fi MAC address in the TV's network settings.")
    }

    private func save() {
        if text.trimmingCharacters(in: .whitespaces).isEmpty {
            invalid = false
            model.setMAC(nil, for: device.id)
        } else if let mac = Device.normalizedMAC(text) {
            invalid = false
            model.setMAC(mac, for: device.id)
        } else {
            invalid = true
        }
    }
}
