import Foundation
import Security

private struct StoredPairing: Codable {
    let certificate: Data
    let privateKey: Data
    let serverFingerprint: Data

    init(_ pairing: Pairing) {
        certificate = pairing.identity.certificateDER
        privateKey = pairing.identity.privateKeyData
        serverFingerprint = pairing.serverFingerprint
    }

    func pairing() throws -> Pairing {
        Pairing(
            identity: try ClientIdentity(certificateDER: certificate, privateKeyData: privateKey),
            serverFingerprint: serverFingerprint
        )
    }
}

/// Stores one generic password item per TV in the login keychain.
public struct KeychainIdentityStore: IdentityStore {
    private let service: String

    public init(service: String = "com.apptiary.padbar.pairing") {
        self.service = service
    }

    private func query(_ deviceID: String) -> [CFString: Any] {
        [
            kSecClass: kSecClassGenericPassword,
            kSecAttrService: service,
            kSecAttrAccount: deviceID,
        ]
    }

    public func pairing(for deviceID: String) throws -> Pairing? {
        var query = query(deviceID)
        query[kSecReturnData] = true
        var result: CFTypeRef?
        let status = SecItemCopyMatching(query as CFDictionary, &result)
        if status == errSecItemNotFound { return nil }
        guard status == errSecSuccess, let data = result as? Data else { throw keychainError(status) }
        return try JSONDecoder().decode(StoredPairing.self, from: data).pairing()
    }

    public func save(_ pairing: Pairing, for deviceID: String) throws {
        let data = try JSONEncoder().encode(StoredPairing(pairing))
        var status = SecItemUpdate(query(deviceID) as CFDictionary, [kSecValueData: data] as CFDictionary)
        if status == errSecItemNotFound {
            var item = query(deviceID)
            item[kSecValueData] = data
            status = SecItemAdd(item as CFDictionary, nil)
        }
        guard status == errSecSuccess else { throw keychainError(status) }
    }

    public func removePairing(for deviceID: String) throws {
        let status = SecItemDelete(query(deviceID) as CFDictionary)
        guard status == errSecSuccess || status == errSecItemNotFound else { throw keychainError(status) }
    }

    private func keychainError(_ status: OSStatus) -> PadbarError {
        .security(SecCopyErrorMessageString(status, nil) as String? ?? "keychain status \(status)")
    }
}
