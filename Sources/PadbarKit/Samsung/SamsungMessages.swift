import Foundation

/// The JSON a Samsung (Tizen) TV speaks on its remote control WebSocket.
enum SamsungMessages {
    /// What the TV says after a client connects.
    enum Reply: Equatable {
        /// `token` is only sent when the TV issues or renews it.
        case accepted(token: String?)
        case refused
        case other
    }

    static func url(host: String, token: String?) -> URL? {
        var components = URLComponents()
        components.scheme = "wss"
        components.host = host
        components.port = 8002
        components.path = "/api/v2/channels/samsung.remote.control"
        // The TV shows this name when it asks the user to allow the client.
        components.queryItems = [URLQueryItem(name: "name", value: Data("Padbar".utf8).base64EncodedString())]
        if let token {
            components.queryItems?.append(URLQueryItem(name: "token", value: token))
        }
        return components.url
    }

    static func reply(_ text: String) -> Reply {
        guard let object = try? JSONSerialization.jsonObject(with: Data(text.utf8)) as? [String: Any],
            let event = object["event"] as? String
        else { return .other }
        switch event {
        case "ms.channel.connect":
            return .accepted(token: (object["data"] as? [String: Any])?["token"] as? String)
        case "ms.channel.unauthorized", "ms.channel.timeOut":
            return .refused
        default:
            return .other
        }
    }

    /// `nil` for keys that have no place on the TV's own remote.
    static func key(_ key: RemoteKey, press: KeyAction) -> String? {
        let codes: [RemoteKey: String] = [.volumeUp: "KEY_VOLUP", .volumeDown: "KEY_VOLDOWN", .mute: "KEY_MUTE"]
        guard let code = codes[key] else { return nil }
        let command =
            switch press {
            case .short: "Click"
            case .down: "Press"
            case .up: "Release"
            }
        let parameters = [
            "Cmd": command, "DataOfCmd": code, "Option": "false", "TypeOfRemote": "SendRemoteKey",
        ]
        let message: [String: Any] = ["method": "ms.remote.control", "params": parameters]
        let data = try? JSONSerialization.data(withJSONObject: message, options: .sortedKeys)
        return data.map { String(decoding: $0, as: UTF8.self) }
    }
}
