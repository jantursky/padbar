import Foundation
import PadbarKit
import Security

/// The Samsung TV that volume keys go to instead of the streaming box.
struct VolumeTV: Codable, Equatable {
    var name: String
    var host: String
}

/// Keeps the TV's token and certificate fingerprint in the login keychain.
enum SamsungKeychain {
    private static func query(_ name: String) -> [CFString: Any] {
        [kSecClass: kSecClassGenericPassword, kSecAttrService: "com.apptiary.padbar.samsung", kSecAttrAccount: name]
    }

    static func load(_ name: String) -> SamsungCredentials {
        var request = query(name)
        request[kSecReturnData] = true
        var result: CFTypeRef?
        guard SecItemCopyMatching(request as CFDictionary, &result) == errSecSuccess, let data = result as? Data,
            let credentials = try? JSONDecoder().decode(SamsungCredentials.self, from: data)
        else { return SamsungCredentials() }
        return credentials
    }

    static func save(_ credentials: SamsungCredentials, for name: String) {
        guard let data = try? JSONEncoder().encode(credentials) else { return }
        SecItemDelete(query(name) as CFDictionary)
        var item = query(name)
        item[kSecValueData] = data
        SecItemAdd(item as CFDictionary, nil)
    }

    static func remove(_ name: String) {
        SecItemDelete(query(name) as CFDictionary)
    }
}
