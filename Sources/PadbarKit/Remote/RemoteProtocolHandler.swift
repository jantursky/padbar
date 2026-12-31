/// The session's message logic, free of networking: feed it what the TV sent,
/// send what it returns.
struct RemoteProtocolHandler {
    private struct Features: OptionSet {
        let rawValue: Int32
        static let ping = Features(rawValue: 1 << 0)
        static let key = Features(rawValue: 1 << 1)
        static let ime = Features(rawValue: 1 << 2)
        static let power = Features(rawValue: 1 << 5)
        static let volume = Features(rawValue: 1 << 6)
        static let appLink = Features(rawValue: 1 << 9)
    }

    private var features: Features = [.ping, .key, .ime, .power, .volume, .appLink]
    private var imeCounter: Int32 = 0
    private var fieldCounter: Int32 = 0
    /// The focused field's content as the TV last reported it. Nil when the TV has not said.
    private var fieldValue: String?
    private(set) var state = RemoteState()
    /// True once the TV has finished the handshake and accepts commands.
    private(set) var isReady = false

    /// Without `textInput` the TV is not offered the IME feature, so it leaves its keyboard alone.
    init(textInput: Bool = true) {
        if !textInput { features.remove(.ime) }
    }

    mutating func handle(_ message: Padbar_Remote_RemoteMessage) -> Padbar_Remote_RemoteMessage? {
        var reply = Padbar_Remote_RemoteMessage()
        if message.hasConfigure {
            state.model = message.configure.deviceInfo.model
            state.vendor = message.configure.deviceInfo.vendor
            features.formIntersection(Features(rawValue: message.configure.code1))
            reply.configure.code1 = features.rawValue
            reply.configure.deviceInfo.unknown1 = 1
            reply.configure.deviceInfo.unknown2 = "1"
            reply.configure.deviceInfo.packageName = "atvremote"
            reply.configure.deviceInfo.appVersion = "1.0.0"
        } else if message.hasSetActive {
            reply.setActive.active = features.rawValue
        } else if message.hasPingRequest {
            reply.pingResponse.val1 = message.pingRequest.val1
        } else if message.hasStart {
            isReady = true
            state.isOn = message.start.started
        } else if message.hasSetVolumeLevel {
            let volume = message.setVolumeLevel
            state.volume = Volume(level: Int(volume.volumeLevel), maximum: Int(volume.volumeMax), muted: volume.volumeMuted)
        } else if message.hasImeKeyInject {
            let inject = message.imeKeyInject
            state.currentApp = inject.appInfo.appPackage
            imeCounter = inject.appInfo.counter
            fieldCounter = inject.textFieldStatus.counterField
            if inject.hasTextFieldStatus { fieldValue = inject.textFieldStatus.value }
        } else if message.hasImeShowRequest, message.imeShowRequest.hasTextFieldStatus {
            fieldCounter = message.imeShowRequest.textFieldStatus.counterField
            fieldValue = message.imeShowRequest.textFieldStatus.value
        } else if message.hasImeBatchEdit {
            // Every new batch edit carries the counters the TV is now on, so the latest value always wins.
            imeCounter = message.imeBatchEdit.imeCounter
            fieldCounter = message.imeBatchEdit.fieldCounter
        }
        return reply == Padbar_Remote_RemoteMessage() ? nil : reply
    }

    static func key(_ key: RemoteKey, press: KeyAction) -> Padbar_Remote_RemoteMessage {
        var message = Padbar_Remote_RemoteMessage()
        message.keyInject.keyCode = key.rawValue
        switch press {
        case .short: message.keyInject.direction = .short
        case .down: message.keyInject.direction = .startLong
        case .up: message.keyInject.direction = .endLong
        }
        return message
    }

    static func appLink(_ link: String) -> Padbar_Remote_RemoteMessage {
        var message = Padbar_Remote_RemoteMessage()
        message.appLinkLaunchRequest.appLink = link
        return message
    }

    /// Inserts `text` at the cursor, or replaces the field's content when `mode` is `.replace` and the field's value is known.
    mutating func text(_ text: String, mode: TextEditMode = .insert) -> Padbar_Remote_RemoteMessage {
        let replacing = mode == .replace ? fieldValue : nil
        var object = Padbar_Remote_ImeObject()
        var edit = Padbar_Remote_EditInfo()
        if let current = replacing {
            object.start = 0
            object.end = Int32(current.utf16.count)
            edit.insert = 0
        } else {
            object.start = Int32(text.utf16.count)
            object.end = Int32(text.utf16.count)
            edit.insert = 1
        }
        object.value = text
        edit.textFieldStatus = object
        var message = Padbar_Remote_RemoteMessage()
        message.imeBatchEdit.imeCounter = imeCounter
        message.imeBatchEdit.fieldCounter = fieldCounter
        message.imeBatchEdit.editInfo = [edit]
        // A replace leaves exactly `text` in the field. An insert leaves the content unknown until the TV reports it.
        fieldValue = replacing == nil ? nil : text
        return message
    }
}
