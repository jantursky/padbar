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
                contentViewController: NSHostingController(
                    rootView: SettingsView(model: model, preferences: model.preferences)
                ))
            new.title = "Padbar Settings"
            new.styleMask = [.titled, .closable]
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

    var body: some View {
        TabView {
            GeneralSettings(model: model, preferences: preferences)
                .tabItem { Text("General") }
            KeySettings(preferences: preferences)
                .tabItem { Text("Keys") }
            AppSettings(preferences: preferences)
                .tabItem { Text("Apps") }
            DeviceSettings(model: model)
                .tabItem { Text("Devices") }
        }
        .frame(width: 420, height: 380)
        .padding()
    }
}

private struct GeneralSettings: View {
    let model: AppModel
    @ObservedObject var preferences: Preferences
    @State private var launchAtLogin = SMAppService.mainApp.status == .enabled
    @State private var error: String?

    var body: some View {
        Form {
            Toggle("Launch at login", isOn: $launchAtLogin)
                .onChange(of: launchAtLogin, perform: setLaunchAtLogin)
            LabeledContent("Remote mode shortcut") {
                KeyRecorder(title: preferences.hotKey.label) { event in
                    guard let shortcut = Shortcut(event: event) else { return false }
                    preferences.hotKey = shortcut
                    model.registerHotKey()
                    return true
                }
            }
            if let error { Text(error).foregroundStyle(.red) }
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

/// Shows the current value and, after a click, hands the next key press to `capture`.
private struct KeyRecorder: View {
    let title: String
    let capture: (NSEvent) -> Bool
    @State private var monitor: Any?

    var body: some View {
        Button(monitor == nil ? title : "Press keys…") {
            guard monitor == nil else { return stop() }
            monitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { event in
                if capture(event) { stop() }
                return nil
            }
        }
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
        VStack(alignment: .leading) {
            Text("Click a button, then press the Mac key to use for it.")
            List(RemoteKey.allCases, id: \.self) { key in
                HStack {
                    Text(key.name)
                    Spacer()
                    KeyRecorder(title: assigned(key)) { event in
                        preferences.mapping.bind(event.keyCode, to: key)
                        return true
                    }
                    Button("Clear") {
                        for code in codes(key) { preferences.mapping.bind(code, to: nil) }
                    }
                    .disabled(codes(key).isEmpty)
                }
            }
            Button("Restore defaults") { preferences.mapping = .standard }
        }
    }

    private func codes(_ key: RemoteKey) -> [UInt16] {
        preferences.mapping.bindings.filter { $0.value == key }.keys.sorted()
    }

    private func assigned(_ key: RemoteKey) -> String {
        let count = codes(key).count
        return count == 0 ? "Add" : count == 1 ? "1 key" : "\(count) keys"
    }
}

private struct AppSettings: View {
    @ObservedObject var preferences: Preferences

    var body: some View {
        VStack(alignment: .leading) {
            Text("A link is a URL or an Android package name.")
            List {
                ForEach($preferences.apps) { $app in
                    HStack {
                        TextField("Name", text: $app.name).frame(width: 110)
                        TextField("Link", text: $app.link)
                        Button("Remove") { preferences.apps.removeAll { $0.id == app.id } }
                    }
                }
                .onMove { preferences.apps.move(fromOffsets: $0, toOffset: $1) }
            }
            HStack {
                Button("Add app") { preferences.apps.append(AppShortcut(name: "New app", link: "")) }
                Spacer()
                Button("Restore defaults") { preferences.apps = AppShortcut.defaults }
            }
        }
    }
}

private struct DeviceSettings: View {
    @ObservedObject var model: AppModel

    var body: some View {
        List(model.list.devices) { device in
            HStack {
                VStack(alignment: .leading) {
                    Text(device.name)
                    Text(device.host).font(.callout).foregroundStyle(.secondary)
                }
                Spacer()
                Button("Forget") { model.forget(device) }
            }
        }
    }
}
