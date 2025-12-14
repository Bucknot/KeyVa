import Foundation
import SwiftUI
import Combine

@MainActor
class SettingsViewModel: ObservableObject {
    @Published var pairs: [KeyValuePair] = []
    @Published var hotkeyConfig: HotkeyConfig
    @Published var isRecordingHotkey = false
    @Published var showAlert = false
    @Published var alertMessage = ""
    @Published var editingPair: KeyValuePair?
    @Published var launchAtLogin: Bool
    @Published var confirmBeforeExecutingCommands: Bool
    
    private let cloudKitService = CloudKitService.shared
    private let hotkeyService = HotkeyService.shared
    private let launchAtLoginService = LaunchAtLoginService.shared
    private let encryptionService = EncryptionService.shared
    private let terminalService = TerminalService.shared
    private var cancellables = Set<AnyCancellable>()
    
    var syncStatus: CloudKitService.SyncStatus {
        cloudKitService.syncStatus
    }
    
    init() {
        self.hotkeyConfig = hotkeyService.getCurrentConfig()
        self.launchAtLogin = launchAtLoginService.isEnabled
        self.confirmBeforeExecutingCommands = terminalService.shouldConfirmBeforeExecuting
        
        // Subscribe to CloudKit updates
        cloudKitService.$pairs
            .assign(to: &$pairs)
        
        cloudKitService.$errorMessage
            .compactMap { $0 }
            .sink { [weak self] message in
                self?.showErrorAlert(message)
            }
            .store(in: &cancellables)
    }
    
    // MARK: - Launch at Login
    
    func toggleLaunchAtLogin() {
        do {
            try launchAtLoginService.setEnabled(!launchAtLogin)
            launchAtLogin = launchAtLoginService.isEnabled
        } catch {
            showErrorAlert("Failed to update launch at login: \(error.localizedDescription)")
        }
    }
    
    func toggleConfirmBeforeExecutingCommands() {
        confirmBeforeExecutingCommands.toggle()
        terminalService.setConfirmBeforeExecuting(confirmBeforeExecutingCommands)
    }
    
    // MARK: - Hotkey Management
    
    func startRecordingHotkey() {
        isRecordingHotkey = true
    }
    
    func recordHotkey(keyCode: UInt32, modifierFlags: UInt32) {
        let newConfig = HotkeyConfig(keyCode: keyCode, modifierFlags: modifierFlags)
        hotkeyConfig = newConfig
        hotkeyService.updateHotkey(newConfig)
        isRecordingHotkey = false
    }
    
    func cancelRecording() {
        isRecordingHotkey = false
    }
    
    // MARK: - Pair Management
    
    func addPair(key: String, value: String, isSensitive: Bool, isCommand: Bool) {
        guard validate(key: key, value: value) else { return }
        
        do {
            let finalValue = isSensitive ? try encryptionService.encrypt(value) : value
            let pair = KeyValuePair(key: key, value: finalValue, isSensitive: isSensitive, isCommand: isCommand)
            Task {
                await cloudKitService.add(pair)
            }
        } catch {
            showErrorAlert("Failed to encrypt value: \(error.localizedDescription)")
        }
    }
    
    func updatePair(_ pair: KeyValuePair, key: String, value: String, isSensitive: Bool, isCommand: Bool) {
        guard validate(key: key, value: value) else { return }
        
        do {
            var updated = pair
            updated.key = key
            updated.isSensitive = isSensitive
            updated.isCommand = isCommand
            
            // If sensitivity changed or value changed, re-encrypt/decrypt as needed
            if isSensitive {
                // Encrypt the value
                updated.value = try encryptionService.encrypt(value)
            } else {
                // Store as plain text
                updated.value = value
            }
            
            updated.modifiedDate = Date()
            
            Task {
                await cloudKitService.update(updated)
            }
        } catch {
            showErrorAlert("Failed to process value: \(error.localizedDescription)")
        }
    }
    
    func getDisplayValue(for pair: KeyValuePair) -> String {
        if pair.isSensitive {
            return encryptionService.mask(pair.value)
        }
        return pair.value
    }
    
    func getActualValue(for pair: KeyValuePair) -> String? {
        if pair.isSensitive {
            return try? encryptionService.decrypt(pair.value)
        }
        return pair.value
    }
    
    func deletePair(_ pair: KeyValuePair) {
        Task {
            await cloudKitService.delete(pair)
        }
    }
    
    func refreshData() {
        Task {
            await cloudKitService.fetchAll()
        }
    }
    
    // MARK: - Validation
    
    private func validate(key: String, value: String) -> Bool {
        let trimmedKey = key.trimmingCharacters(in: .whitespacesAndNewlines)
        let trimmedValue = value.trimmingCharacters(in: .whitespacesAndNewlines)
        
        if trimmedKey.isEmpty {
            showErrorAlert("Key cannot be empty")
            return false
        }
        
        if trimmedValue.isEmpty {
            showErrorAlert("Value cannot be empty")
            return false
        }
        
        // Check for duplicate keys (excluding the one being edited)
        if let editingPair = editingPair {
            if pairs.contains(where: { $0.key == trimmedKey && $0.id != editingPair.id }) {
                showErrorAlert("A pair with this key already exists")
                return false
            }
        } else {
            if pairs.contains(where: { $0.key == trimmedKey }) {
                showErrorAlert("A pair with this key already exists")
                return false
            }
        }
        
        return true
    }
    
    private func showErrorAlert(_ message: String) {
        alertMessage = message
        showAlert = true
    }
}

