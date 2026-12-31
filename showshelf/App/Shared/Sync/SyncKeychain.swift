import Foundation
import Security

struct KeychainProblem: LocalizedError, Equatable {
    var status: OSStatus
    var errorDescription: String? {
        "The Keychain could not be used: \(SecCopyErrorMessageString(status, nil) as String? ?? "no reason given") (\(status))"
    }
}

/// Keys never leave this device: not in backups, not in iCloud. Readable after the first unlock, so copying can go on
/// while the phone is locked.
struct SyncKeychain: SyncSecrets {
    var service = (Bundle.main.bundleIdentifier ?? "show") + ".pairing"

    private func query(_ device: String, shared: Bool) -> [CFString: Any] {
        var q: [CFString: Any] = [kSecClass: kSecClassGenericPassword, kSecAttrService: service, kSecAttrAccount: device]
        // The iPhone-style keychain. On a Mac it needs a signed app; unsigned builds and tests use the older one.
        if shared { q[kSecUseDataProtectionKeychain] = true }
        return q
    }

    private func attempt(_ body: (Bool) -> OSStatus) throws -> OSStatus {
        var status = body(true)
        #if os(macOS)
        // Without that signature, adding is refused but looking just finds nothing.
        if status == errSecMissingEntitlement || status == errSecItemNotFound { status = body(false) }
        #endif
        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainProblem(status: status)
        }
        return status
    }

    func key(for device: String) throws -> SyncKey? {
        var found: CFTypeRef?
        let status = try attempt { shared in
            var q = query(device, shared: shared)
            q[kSecReturnData] = true
            return SecItemCopyMatching(q as CFDictionary, &found)
        }
        guard status == errSecSuccess else { return nil }
        guard let data = found as? Data, data.count == 32 else { throw KeychainProblem(status: errSecDecode) }
        return SyncKey(secret: [UInt8](data))
    }

    func save(_ key: SyncKey, for device: String) throws {
        _ = try attempt { shared in
            let q = query(device, shared: shared)
            let value: [CFString: Any] = [kSecValueData: Data(key.secret)]
            let status = SecItemUpdate(q as CFDictionary, value as CFDictionary)
            guard status == errSecItemNotFound else { return status }
            var new = q.merging(value) { _, b in b }
            if shared { new[kSecAttrAccessible] = kSecAttrAccessibleAfterFirstUnlockThisDeviceOnly }
            return SecItemAdd(new as CFDictionary, nil)
        }
    }

    func remove(_ device: String) throws {
        _ = try attempt { SecItemDelete(query(device, shared: $0) as CFDictionary) }
    }
}
