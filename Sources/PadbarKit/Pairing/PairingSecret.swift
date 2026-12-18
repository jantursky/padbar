import CryptoKit
import Foundation

enum PairingSecret {
    /// The six hex digits on the TV are a check byte followed by two nonce bytes.
    /// The secret is SHA-256 over both RSA keys and the nonce; its first byte must
    /// equal the check byte, which catches typos before anything is sent.
    static func make(code: String, client: RSAPublicKey, server: RSAPublicKey) throws -> Data {
        let code = code.trimmingCharacters(in: .whitespacesAndNewlines)
        guard code.count == 6, code.allSatisfy(\.isHexDigit), let value = UInt32(code, radix: 16) else {
            throw PadbarError.wrongCode
        }
        var hash = SHA256()
        hash.update(data: client.modulus)
        hash.update(data: client.exponent)
        hash.update(data: server.modulus)
        hash.update(data: server.exponent)
        hash.update(data: Data([UInt8(value >> 8 & 0xFF), UInt8(value & 0xFF)]))
        let secret = Data(hash.finalize())
        guard secret.first == UInt8(value >> 16) else { throw PadbarError.wrongCode }
        return secret
    }
}
