import CryptoKit
import Foundation
import ShowKit

/// A pre-shared key and the name it goes by in the handshake.
struct SyncKey: Sendable, Equatable {
    var secret: [UInt8]
    /// Derived from the key, so both ends agree without exchanging anything. Reveals nothing useful about a random key.
    var identity: String { SyncNames.hex(Array(Self.derive(secret, "identity").prefix(8))) }

    init(secret: [UInt8]) { self.secret = secret }
    /// From the typed code: its 110 random bits stretched to 256. The strength stays 110 bits; see `PairingCode`.
    init(typed code: String) { secret = Self.derive(Array(code.utf8), "typed code") }
    static func random() -> SyncKey { SyncKey(secret: (0..<32).map { _ in UInt8.random(in: .min ... .max) }) }

    /// Shows that the phone holds THIS key, not just some key the Mac accepts.
    func proof(nonce: [UInt8], macID: String, deviceID: String) -> [UInt8] {
        let message = nonce + Array("|\(macID)|\(deviceID)".utf8)
        return Array(HMAC<SHA256>.authenticationCode(for: message, using: SymmetricKey(data: Self.derive(secret, "proof"))))
    }
    func accepts(_ proof: [UInt8], nonce: [UInt8], macID: String, deviceID: String) -> Bool {
        let message = nonce + Array("|\(macID)|\(deviceID)".utf8)
        return HMAC<SHA256>.isValidAuthenticationCode(proof, authenticating: message, using: SymmetricKey(data: Self.derive(secret, "proof")))
    }

    private static func derive(_ secret: [UInt8], _ purpose: String) -> [UInt8] {
        HKDF<SHA256>.deriveKey(inputKeyMaterial: SymmetricKey(data: secret), salt: Data("show copy v1".utf8),
                               info: Data(purpose.utf8), outputByteCount: 32).withUnsafeBytes(Array.init)
    }
}

/// Where the key of each paired device is kept.
protocol SyncSecrets: Sendable {
    func key(for device: String) throws -> SyncKey?
    func save(_ key: SyncKey, for device: String) throws
    func remove(_ device: String) throws
}
