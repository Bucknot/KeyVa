import Foundation
import Security

enum KeychainError: Error {
    case unableToStore
    case unableToRetrieve
    case unableToDelete
    case itemNotFound
}

final class KeychainService: Sendable {
    nonisolated(unsafe) static let shared = KeychainService()

    private let service = "com.keyva.KeyVa.encryption"
    private let account = "master-encryption-key"

    private init() {}

    /// Retrieves the encryption key from Keychain, or generates and stores a new one
    func getOrCreateEncryptionKey() throws -> Data {
        // Check if we need to recreate the keychain item with "always allow" access
        // This migration ensures no password prompts after the first access
        if !UserDefaults.standard.bool(forKey: "didMigrateToAlwaysAllowAccess") {
            print("🔄 Migrating keychain item to always-allow access...")

            // Try to get the existing key
            if let existingKey = try? retrieveKey() {
                // Delete and recreate with always-allow access
                try? deleteKey()
                try storeKeyWithAlwaysAllowAccess(existingKey)
                UserDefaults.standard.set(true, forKey: "didMigrateToAlwaysAllowAccess")
                print("✅ Keychain item migrated to always-allow access")
                return existingKey
            }

            // If no existing key, mark migration as done anyway
            UserDefaults.standard.set(true, forKey: "didMigrateToAlwaysAllowAccess")
        }

        // Try to retrieve existing key
        if let existingKey = try? retrieveKey() {
            print("✅ Retrieved existing encryption key from Keychain")
            return existingKey
        }

        // Try to migrate from old Keyva service identifier
        if let oldKey = try? retrieveKeyFromOldService() {
            print("🔄 Migrating encryption key from Keyva to KeyVa...")
            try storeKeyWithAlwaysAllowAccess(oldKey)
            print("✅ Migrated encryption key successfully")
            return oldKey
        }

        // Generate new 256-bit key
        var keyData = Data(count: 32) // 256 bits
        let result = keyData.withUnsafeMutableBytes { pointer in
            SecRandomCopyBytes(kSecRandomDefault, 32, pointer.baseAddress!)
        }

        guard result == errSecSuccess else {
            throw KeychainError.unableToStore
        }

        // Store in Keychain with always-allow access
        try storeKeyWithAlwaysAllowAccess(keyData)
        print("✅ Generated and stored new encryption key in Keychain")

        return keyData
    }

    private func retrieveKeyFromOldService() throws -> Data {
        let oldService = "com.keyva.Keyva.encryption"
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: oldService,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                throw KeychainError.itemNotFound
            }
            throw KeychainError.unableToRetrieve
        }

        guard let keyData = result as? Data else {
            throw KeychainError.unableToRetrieve
        }

        return keyData
    }

    /// Stores key with "always allow this application" access control
    /// This prevents repeated password prompts
    private func storeKeyWithAlwaysAllowAccess(_ keyData: Data) throws {
        // First, delete any existing item to ensure clean state
        let deleteQuery: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]
        SecItemDelete(deleteQuery as CFDictionary)

        // Store with kSecAttrAccessibleAfterFirstUnlock - no ACL means no prompts
        // The key is accessible after device unlock without additional authentication
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecValueData as String: keyData,
            kSecAttrAccessible as String: kSecAttrAccessibleAfterFirstUnlock,
            kSecAttrSynchronizable as String: false  // Don't sync to iCloud Keychain
        ]

        let status = SecItemAdd(query as CFDictionary, nil)

        guard status == errSecSuccess else {
            print("❌ Failed to store key in Keychain (status: \(status))")
            throw KeychainError.unableToStore
        }

        print("✅ Stored encryption key in Keychain (no password prompts)")
    }

    private func retrieveKey() throws -> Data {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account,
            kSecReturnData as String: true,
            kSecMatchLimit as String: kSecMatchLimitOne
        ]

        var result: AnyObject?
        let status = SecItemCopyMatching(query as CFDictionary, &result)

        guard status == errSecSuccess else {
            if status == errSecItemNotFound {
                throw KeychainError.itemNotFound
            }
            throw KeychainError.unableToRetrieve
        }

        guard let keyData = result as? Data else {
            throw KeychainError.unableToRetrieve
        }

        return keyData
    }

    /// Deletes the encryption key from Keychain (use with caution!)
    func deleteKey() throws {
        let query: [String: Any] = [
            kSecClass as String: kSecClassGenericPassword,
            kSecAttrService as String: service,
            kSecAttrAccount as String: account
        ]

        let status = SecItemDelete(query as CFDictionary)

        guard status == errSecSuccess || status == errSecItemNotFound else {
            throw KeychainError.unableToDelete
        }

        print("🗑️ Deleted encryption key from Keychain")
    }
}
