import CryptoKit
import Foundation
import Security
import X509
import SwiftASN1

/// A self-signed RSA certificate and its private key, used as the TLS client identity.
public struct ClientIdentity: @unchecked Sendable {
    public let certificateDER: Data
    /// PKCS#1 representation of the RSA private key.
    public let privateKeyData: Data
    public let certificate: SecCertificate
    let identity: SecIdentity

    public init(certificateDER: Data, privateKeyData: Data) throws {
        guard let certificate = SecCertificateCreateWithData(nil, certificateDER as CFData) else {
            throw PadbarError.security("unreadable certificate")
        }
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeyClass: kSecAttrKeyClassPrivate,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateWithData(privateKeyData as CFData, attributes as CFDictionary, &error) else {
            throw PadbarError.security("unreadable private key")
        }
        guard let identity = SecIdentityCreate(nil, certificate, key) else {
            throw PadbarError.security("certificate and key do not match")
        }
        self.certificateDER = certificateDER
        self.privateKeyData = privateKeyData
        self.certificate = certificate
        self.identity = identity
    }

    /// Creates a new 2048-bit identity whose common name is shown by the TV.
    public static func generate(commonName: String) throws -> ClientIdentity {
        let attributes: [CFString: Any] = [
            kSecAttrKeyType: kSecAttrKeyTypeRSA,
            kSecAttrKeySizeInBits: 2048,
        ]
        var error: Unmanaged<CFError>?
        guard let key = SecKeyCreateRandomKey(attributes as CFDictionary, &error),
            let keyData = SecKeyCopyExternalRepresentation(key, &error) as Data?
        else { throw PadbarError.security("could not create an RSA key") }

        let signingKey = try Certificate.PrivateKey(key)
        let name = try DistinguishedName { CommonName(commonName) }
        let now = Date()
        let certificate = try Certificate(
            version: .v3,
            serialNumber: Certificate.SerialNumber(),
            publicKey: signingKey.publicKey,
            notValidBefore: now.addingTimeInterval(-86_400),
            notValidAfter: now.addingTimeInterval(10 * 365 * 86_400),
            issuer: name,
            subject: name,
            signatureAlgorithm: .sha256WithRSAEncryption,
            extensions: Certificate.Extensions {},
            issuerPrivateKey: signingKey
        )
        var serializer = DER.Serializer()
        try serializer.serialize(certificate)
        return try ClientIdentity(certificateDER: Data(serializer.serializedBytes), privateKeyData: keyData)
    }
}
