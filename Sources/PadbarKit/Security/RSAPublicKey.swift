import CryptoKit
import Foundation
import Security

/// Modulus and public exponent, big-endian without leading zeros.
struct RSAPublicKey: Equatable {
    let modulus: Data
    let exponent: Data

    init(modulus: Data, exponent: Data) {
        self.modulus = modulus
        self.exponent = exponent
    }

    init(certificate: SecCertificate) throws {
        guard let key = SecCertificateCopyKey(certificate),
            let der = SecKeyCopyExternalRepresentation(key, nil) as Data?
        else { throw PadbarError.security("certificate has no readable public key") }
        try self.init(pkcs1: der)
    }

    /// Reads `SEQUENCE { INTEGER modulus, INTEGER exponent }`.
    init(pkcs1: Data) throws {
        var reader = DERReader(bytes: [UInt8](pkcs1))
        var sequence = DERReader(bytes: try reader.read(tag: 0x30))
        let modulus = try sequence.read(tag: 0x02)
        let exponent = try sequence.read(tag: 0x02)
        self.init(
            modulus: Data(modulus.drop { $0 == 0 }),
            exponent: Data(exponent.drop { $0 == 0 })
        )
    }

    /// Stable fingerprint used to recognise the same TV on later connections.
    var fingerprint: Data {
        Data(SHA256.hash(data: modulus + exponent))
    }
}

private struct DERReader {
    let bytes: [UInt8]
    var index = 0

    mutating func read(tag: UInt8) throws -> [UInt8] {
        let malformed = PadbarError.security("malformed public key")
        guard index + 1 < bytes.count, bytes[index] == tag else { throw malformed }
        var length = Int(bytes[index + 1])
        index += 2
        if length & 0x80 != 0 {
            let count = length & 0x7F
            guard count > 0, count <= 3, index + count <= bytes.count else { throw malformed }
            length = bytes[index..<index + count].reduce(0) { $0 << 8 | Int($1) }
            index += count
        }
        guard index + length <= bytes.count else { throw malformed }
        defer { index += length }
        return Array(bytes[index..<index + length])
    }
}
