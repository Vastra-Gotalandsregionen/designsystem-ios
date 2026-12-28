import Foundation
import Security
import OSLog

/// Storage for the message center: one `Data` value per key.
/// The message center stores which messages are read and when threshold warnings started,
/// which is health related, so production uses the Keychain and not UserDefaults.
public protocol VGRMessageStorage: AnyObject {
    func data(for key: String) -> Data?
    /// Stores `data` under `key`. nil removes the value
    func set(_ data: Data?, for key: String)
}

/// Keychain storage that stays on this device and is only readable while the device is unlocked.
public final class VGRKeychainMessageStorage: VGRMessageStorage {
    private let logger = Logger(subsystem: "VGRMessageCenter", category: "Storage")
    private let service: String

    /// - Parameter service: The Keychain service, for example "se.vgregion.migraine.message_center"
    public init(service: String) {
        self.service = service
    }

    private func query(for key: String) -> [String: Any] {
        [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: key
        ]
    }

    public func data(for key: String) -> Data? {
        var request = query(for: key)
        request[kSecReturnData as String] = true
        request[kSecMatchLimit as String] = kSecMatchLimitOne

        var result: AnyObject?
        let status = SecItemCopyMatching(request as CFDictionary, &result)
        guard status == errSecSuccess else {
            if status != errSecItemNotFound {
                logger.error("Keychain read failed with status \(status)")
            }
            return nil
        }
        return result as? Data
    }

    public func set(_ data: Data?, for key: String) {
        SecItemDelete(query(for: key) as CFDictionary)
        guard let data else { return }

        var item = query(for: key)
        item[kSecValueData as String] = data
        item[kSecAttrAccessible as String] = kSecAttrAccessibleWhenUnlockedThisDeviceOnly

        let status = SecItemAdd(item as CFDictionary, nil)
        if status != errSecSuccess {
            logger.error("Keychain write failed with status \(status)")
        }
    }
}

/// Storage kept in memory, for tests and previews.
public final class VGRInMemoryMessageStorage: VGRMessageStorage {
    private var values: [String: Data] = [:]

    public init() {}

    public func data(for key: String) -> Data? {
        values[key]
    }

    public func set(_ data: Data?, for key: String) {
        values[key] = data
    }
}
