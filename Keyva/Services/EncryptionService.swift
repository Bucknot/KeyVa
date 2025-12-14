import Foundation
import CryptoKit

enum EncryptionError: Error {
    case encryptionFailed
    case decryptionFailed
    case invalidData
}

final class EncryptionService: Sendable {
    nonisolated(unsafe) static let shared = EncryptionService()
    
    private let keychainService = KeychainService.shared
    private let symmetricKey: SymmetricKey
    
    private init() {
        do {
            let keyData = try keychainService.getOrCreateEncryptionKey()
            self.symmetricKey = SymmetricKey(data: keyData)
        } catch {
            fatalError("Failed to initialize encryption key: \(error)")
        }
    }
    
    /// Encrypts a string and returns Base64-encoded encrypted data
    func encrypt(_ plaintext: String) throws -> String {
        guard let data = plaintext.data(using: .utf8) else {
            throw EncryptionError.invalidData
        }
        
        do {
            let sealedBox = try AES.GCM.seal(data, using: symmetricKey)
            
            // Combine nonce + ciphertext + tag for storage
            guard let combined = sealedBox.combined else {
                throw EncryptionError.encryptionFailed
            }
            
            return combined.base64EncodedString()
        } catch {
            print("❌ Encryption failed: \(error)")
            throw EncryptionError.encryptionFailed
        }
    }
    
    /// Decrypts a Base64-encoded encrypted string
    func decrypt(_ encryptedBase64: String) throws -> String {
        guard let combined = Data(base64Encoded: encryptedBase64) else {
            throw EncryptionError.invalidData
        }
        
        do {
            let sealedBox = try AES.GCM.SealedBox(combined: combined)
            let decryptedData = try AES.GCM.open(sealedBox, using: symmetricKey)
            
            guard let plaintext = String(data: decryptedData, encoding: .utf8) else {
                throw EncryptionError.decryptionFailed
            }
            
            return plaintext
        } catch {
            print("❌ Decryption failed: \(error)")
            throw EncryptionError.decryptionFailed
        }
    }
    
    /// Returns a masked version of the value (asterisks)
    func mask(_ value: String) -> String {
        return String(repeating: "•", count: min(value.count, 20))
    }
}


