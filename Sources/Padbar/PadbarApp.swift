import AppIntents
import SwiftUI

@main
struct PadbarApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) private var delegate

    var body: some Scene {
        MenuBarExtra {
            RemoteView(model: delegate.model)
        } label: {
            Image(nsImage: MenuBarGlyph.image)
        }
        .menuBarExtraStyle(.window)
    }
}

@MainActor
final class AppDelegate: NSObject, NSApplicationDelegate {
    let model = AppModel()

    override init() {
        super.init()
        // Registered this early because an intent can be what launches the app.
        let model = model
        AppDependencyManager.shared.add(dependency: model)
    }

    func applicationDidFinishLaunching(_ notification: Notification) {
        NSApp.setActivationPolicy(.accessory)
        model.start()
    }

    func application(_ application: NSApplication, open urls: [URL]) {
        urls.forEach { model.open($0) }
    }
}
