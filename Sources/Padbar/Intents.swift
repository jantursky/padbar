import AppIntents
import PadbarKit

/// The buttons offered to Shortcuts, Siri and Vocal Shortcuts without any setup by the user.
///
/// Every intent spells out its own titles: the App Intents metadata is read from the source at build
/// time, so they have to be literals. `scripts/build-app.sh` extracts it.
protocol PressIntent: AppIntent {
    static var key: RemoteKey { get }
}

extension PressIntent {
    @MainActor
    func press(with model: AppModel) async throws {
        try await model.pressWhenConnected(Self.key).value
    }
}

struct VolumeUpIntent: PressIntent {
    static let title: LocalizedStringResource = "Volume Up"
    static let key = RemoteKey.volumeUp
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct VolumeDownIntent: PressIntent {
    static let title: LocalizedStringResource = "Volume Down"
    static let key = RemoteKey.volumeDown
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct MuteIntent: PressIntent {
    static let title: LocalizedStringResource = "Mute"
    static let key = RemoteKey.mute
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct PlayPauseIntent: PressIntent {
    static let title: LocalizedStringResource = "Play or Pause"
    static let key = RemoteKey.playPause
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct HomeIntent: PressIntent {
    static let title: LocalizedStringResource = "Home"
    static let key = RemoteKey.home
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct BackIntent: PressIntent {
    static let title: LocalizedStringResource = "Back"
    static let key = RemoteKey.back
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct PowerIntent: PressIntent {
    static let title: LocalizedStringResource = "Power"
    static let key = RemoteKey.power
    @Dependency private var model: AppModel

    func perform() async throws -> some IntentResult {
        try await press(with: model)
        return .result()
    }
}

struct PadbarShortcuts: AppShortcutsProvider {
    static var appShortcuts: [AppIntents.AppShortcut] {
        AppIntents.AppShortcut(
            intent: VolumeUpIntent(), phrases: ["Volume up in \(.applicationName)"],
            shortTitle: "Volume Up", systemImageName: "speaker.plus")
        AppIntents.AppShortcut(
            intent: VolumeDownIntent(), phrases: ["Volume down in \(.applicationName)"],
            shortTitle: "Volume Down", systemImageName: "speaker.minus")
        AppIntents.AppShortcut(
            intent: MuteIntent(), phrases: ["Mute in \(.applicationName)"],
            shortTitle: "Mute", systemImageName: "speaker.slash")
        AppIntents.AppShortcut(
            intent: PlayPauseIntent(), phrases: ["Play or pause in \(.applicationName)"],
            shortTitle: "Play or Pause", systemImageName: "playpause")
        AppIntents.AppShortcut(
            intent: HomeIntent(), phrases: ["Home in \(.applicationName)"],
            shortTitle: "Home", systemImageName: "house")
        AppIntents.AppShortcut(
            intent: BackIntent(), phrases: ["Back in \(.applicationName)"],
            shortTitle: "Back", systemImageName: "arrow.uturn.backward")
        AppIntents.AppShortcut(
            intent: PowerIntent(), phrases: ["Power in \(.applicationName)"],
            shortTitle: "Power", systemImageName: "power")
    }
}
