import Foundation

/// A launcher entry. `link` is a deep link or an Android package name.
public struct AppShortcut: Codable, Hashable, Sendable, Identifiable {
    public var id: UUID
    public var name: String
    public var link: String

    public init(id: UUID = UUID(), name: String, link: String) {
        self.id = id
        self.name = name
        self.link = link
    }

    public var url: String {
        Self.url(for: link)
    }

    /// Package names are opened through the Play Store's launch link.
    public static func url(for link: String) -> String {
        let link = link.trimmingCharacters(in: .whitespacesAndNewlines)
        return link.contains(":") ? link : "market://launch?id=\(link)"
    }

    public static let defaults = [
        AppShortcut(name: "YouTube", link: "https://www.youtube.com"),
        AppShortcut(name: "Netflix", link: "https://www.netflix.com"),
        AppShortcut(name: "Disney+", link: "https://www.disneyplus.com"),
        AppShortcut(name: "Plex", link: "com.plexapp.android"),
        AppShortcut(name: "Kodi", link: "org.xbmc.kodi"),
        AppShortcut(name: "GeForce NOW", link: "com.nvidia.geforcenow"),
    ]
}
