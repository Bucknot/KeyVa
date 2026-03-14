import Foundation
import SwiftUI
import Combine
import AppKit

// MARK: - Import/Export Types

struct ExportablePair: Codable {
    let id: String
    let key: String
    let value: String // Always decrypted for export
    let isSensitive: Bool
    let isCommand: Bool
    let acceptsInput: Bool
    let modifiedDate: Date
}

struct ImportConflict: Identifiable {
    let id = UUID()
    let importedPair: ExportablePair
    let existingPair: KeyValuePair
    var resolution: ConflictResolution = .keepExisting

    enum ConflictResolution {
        case keepExisting
        case overwriteWithImported
        case keepBoth
    }
}

struct ImportResult {
    var added: Int = 0
    var skipped: Int = 0
    var conflictsResolved: Int = 0
}

@MainActor
class SettingsViewModel: ObservableObject {
    @Published var pairs: [KeyValuePair] = []
    @Published var hotkeyConfig: HotkeyConfig
    @Published var isRecordingHotkey = false
    @Published var showAlert = false
    @Published var alertMessage = ""
    @Published var alertTitle = "Error"
    @Published var editingPair: KeyValuePair?
    @Published var launchAtLogin: Bool
    @Published var confirmBeforeExecutingCommands: Bool
    @Published var copyAnimationEnabled: Bool
    @Published var preferredTerminal: TerminalApp
    @Published var availableTerminals: [TerminalApp] = []

    // Filter state
    @Published var filterQuery: String = ""

    // Import/Export state
    @Published var showExportWarning = false
    @Published var showImportConflicts = false
    @Published var importConflicts: [ImportConflict] = []
    @Published var pendingImportPairs: [ExportablePair] = []
    @Published var isExporting = false
    @Published var isImporting = false

    private let cloudKitService = CloudKitService.shared
    private let hotkeyService = HotkeyService.shared
    private let launchAtLoginService = LaunchAtLoginService.shared
    private let encryptionService = EncryptionService.shared
    private let terminalService = TerminalService.shared
    private let searchService = SearchService.shared
    private var cancellables = Set<AnyCancellable>()
    
    var syncStatus: CloudKitService.SyncStatus {
        cloudKitService.syncStatus
    }

    var filteredPairs: [KeyValuePair] {
        searchService.search(filterQuery, in: pairs)
    }

    init() {
        self.hotkeyConfig = hotkeyService.getCurrentConfig()
        self.launchAtLogin = launchAtLoginService.isEnabled
        self.confirmBeforeExecutingCommands = terminalService.shouldConfirmBeforeExecuting
        self.copyAnimationEnabled = UserDefaults.standard.object(forKey: "copyAnimationEnabled") as? Bool ?? true
        
        self.preferredTerminal = terminalService.preferredTerminal
        self.availableTerminals = terminalService.availableTerminals
        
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
    
    func toggleCopyAnimation() {
        copyAnimationEnabled.toggle()
        UserDefaults.standard.set(copyAnimationEnabled, forKey: "copyAnimationEnabled")
    }
    
    func savePreferredTerminal(_ app: TerminalApp) {
        preferredTerminal = app
        terminalService.preferredTerminal = app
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
    
    func addPair(key: String, value: String, isSensitive: Bool, isCommand: Bool, acceptsInput: Bool) {
        guard validate(key: key, value: value) else { return }
        
        do {
            let finalValue = isSensitive ? try encryptionService.encrypt(value) : value
            let pair = KeyValuePair(key: key, value: finalValue, isSensitive: isSensitive, isCommand: isCommand, acceptsInput: acceptsInput)
            Task {
                await cloudKitService.add(pair)
            }
        } catch {
            showErrorAlert("Failed to encrypt value: \(error.localizedDescription)")
        }
    }
    
    func updatePair(_ pair: KeyValuePair, key: String, value: String, isSensitive: Bool, isCommand: Bool, acceptsInput: Bool) {
        guard validate(key: key, value: value) else { return }
        
        do {
            var updated = pair
            updated.key = key
            updated.isSensitive = isSensitive
            updated.isCommand = isCommand
            updated.acceptsInput = acceptsInput
            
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
        alertTitle = "Error"
        alertMessage = message
        showAlert = true
    }

    private func showSuccessAlert(_ title: String, _ message: String) {
        alertTitle = title
        alertMessage = message
        showAlert = true
    }

    // MARK: - Export/Import

    func initiateExport() {
        showExportWarning = true
    }

    func performExport() {
        isExporting = true

        // Create exportable pairs with decrypted values
        var exportablePairs: [ExportablePair] = []

        for pair in pairs {
            let decryptedValue: String
            if pair.isSensitive {
                decryptedValue = (try? encryptionService.decrypt(pair.value)) ?? ""
            } else {
                decryptedValue = pair.value
            }

            let exportable = ExportablePair(
                id: pair.id,
                key: pair.key,
                value: decryptedValue,
                isSensitive: pair.isSensitive,
                isCommand: pair.isCommand,
                acceptsInput: pair.acceptsInput,
                modifiedDate: pair.modifiedDate
            )
            exportablePairs.append(exportable)
        }

        // Create JSON
        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        encoder.dateEncodingStrategy = .iso8601

        guard let jsonData = try? encoder.encode(exportablePairs) else {
            isExporting = false
            showErrorAlert("Failed to encode data for export")
            return
        }

        // Show save panel
        let savePanel = NSSavePanel()
        savePanel.title = "Export KeyVa Data"
        savePanel.nameFieldStringValue = generateExportFilename()
        savePanel.allowedContentTypes = [.json]
        savePanel.canCreateDirectories = true

        savePanel.begin { [weak self] response in
            Task { @MainActor in
                guard let self = self else { return }
                self.isExporting = false

                if response == .OK, let url = savePanel.url {
                    do {
                        try jsonData.write(to: url)
                        self.showSuccessAlert("Export Successful", "Exported \(exportablePairs.count) items to \(url.lastPathComponent)")
                    } catch {
                        self.showErrorAlert("Failed to save file: \(error.localizedDescription)")
                    }
                }
            }
        }
    }

    private func generateExportFilename() -> String {
        let formatter = DateFormatter()
        formatter.dateFormat = "yyyy-MM-dd"
        let dateString = formatter.string(from: Date())
        return "KeyVa-Export-\(dateString).json"
    }

    func initiateImport() {
        isImporting = true

        let openPanel = NSOpenPanel()
        openPanel.title = "Import KeyVa Data"
        openPanel.allowedContentTypes = [.json]
        openPanel.allowsMultipleSelection = false
        openPanel.canChooseDirectories = false

        openPanel.begin { [weak self] response in
            Task { @MainActor in
                guard let self = self else { return }

                if response == .OK, let url = openPanel.url {
                    self.processImportFile(url)
                } else {
                    self.isImporting = false
                }
            }
        }
    }

    private func processImportFile(_ url: URL) {
        do {
            let data = try Data(contentsOf: url)
            let decoder = JSONDecoder()
            decoder.dateDecodingStrategy = .iso8601

            let importedPairs = try decoder.decode([ExportablePair].self, from: data)

            // Validate imported data
            for pair in importedPairs {
                if pair.key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw ImportError.invalidData("Found pair with empty key")
                }
                if pair.value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty {
                    throw ImportError.invalidData("Found pair with empty value for key '\(pair.key)'")
                }
            }

            // Detect conflicts
            var conflicts: [ImportConflict] = []
            var pairsToAdd: [ExportablePair] = []
            var skippedCount = 0

            for importedPair in importedPairs {
                if let existingPair = pairs.first(where: { $0.key == importedPair.key }) {
                    // Key exists - check if values are the same
                    let existingValue = existingPair.isSensitive
                        ? (try? encryptionService.decrypt(existingPair.value)) ?? ""
                        : existingPair.value

                    if existingValue == importedPair.value &&
                       existingPair.isSensitive == importedPair.isSensitive &&
                       existingPair.isCommand == importedPair.isCommand &&
                       existingPair.acceptsInput == importedPair.acceptsInput {
                        // Same value, skip
                        skippedCount += 1
                    } else {
                        // Different value, conflict
                        conflicts.append(ImportConflict(
                            importedPair: importedPair,
                            existingPair: existingPair
                        ))
                    }
                } else {
                    // New key, add directly
                    pairsToAdd.append(importedPair)
                }
            }

            if conflicts.isEmpty {
                // No conflicts, import directly
                finalizeImport(pairsToAdd: pairsToAdd, conflicts: [], skippedCount: skippedCount)
            } else {
                // Show conflict resolution dialog
                pendingImportPairs = pairsToAdd
                importConflicts = conflicts
                showImportConflicts = true
            }

        } catch let error as ImportError {
            isImporting = false
            showErrorAlert(error.localizedDescription)
        } catch let error as DecodingError {
            isImporting = false
            showErrorAlert("Invalid JSON format: \(error.localizedDescription)")
        } catch {
            isImporting = false
            showErrorAlert("Failed to read file: \(error.localizedDescription)")
        }
    }

    func resolveConflictsAndImport() {
        let skippedCount = pairs.count - pendingImportPairs.count - importConflicts.count
        finalizeImport(
            pairsToAdd: pendingImportPairs,
            conflicts: importConflicts,
            skippedCount: max(0, skippedCount)
        )
    }

    func cancelImport() {
        isImporting = false
        showImportConflicts = false
        importConflicts = []
        pendingImportPairs = []
    }

    private func finalizeImport(pairsToAdd: [ExportablePair], conflicts: [ImportConflict], skippedCount: Int) {
        var result = ImportResult()
        result.skipped = skippedCount

        Task {
            // Add new pairs
            for exportable in pairsToAdd {
                let pair = createKeyValuePair(from: exportable)
                await cloudKitService.add(pair)
                result.added += 1
            }

            // Process conflicts based on resolution
            for conflict in conflicts {
                switch conflict.resolution {
                case .keepExisting:
                    result.skipped += 1

                case .overwriteWithImported:
                    var updated = conflict.existingPair
                    updated.value = conflict.importedPair.isSensitive
                        ? (try? encryptionService.encrypt(conflict.importedPair.value)) ?? ""
                        : conflict.importedPair.value
                    updated.isSensitive = conflict.importedPair.isSensitive
                    updated.isCommand = conflict.importedPair.isCommand
                    updated.acceptsInput = conflict.importedPair.acceptsInput
                    updated.modifiedDate = Date()
                    await cloudKitService.update(updated)
                    result.conflictsResolved += 1

                case .keepBoth:
                    // Add imported pair with renamed key
                    let newKey = "\(conflict.importedPair.key)_imported"
                    let pair = KeyValuePair(
                        key: newKey,
                        value: conflict.importedPair.isSensitive
                            ? (try? encryptionService.encrypt(conflict.importedPair.value)) ?? ""
                            : conflict.importedPair.value,
                        isSensitive: conflict.importedPair.isSensitive,
                        isCommand: conflict.importedPair.isCommand,
                        acceptsInput: conflict.importedPair.acceptsInput,
                        modifiedDate: Date()
                    )
                    await cloudKitService.add(pair)
                    result.added += 1
                    result.conflictsResolved += 1
                }
            }

            // Reset state
            isImporting = false
            showImportConflicts = false
            importConflicts = []
            pendingImportPairs = []

            // Show success message
            showSuccessAlert(
                "Import Successful",
                "Imported \(result.added) items, skipped \(result.skipped) duplicates, resolved \(result.conflictsResolved) conflicts"
            )
        }
    }

    private func createKeyValuePair(from exportable: ExportablePair) -> KeyValuePair {
        let value = exportable.isSensitive
            ? (try? encryptionService.encrypt(exportable.value)) ?? ""
            : exportable.value

        return KeyValuePair(
            id: UUID().uuidString, // Generate new ID to avoid conflicts
            key: exportable.key,
            value: value,
            isSensitive: exportable.isSensitive,
            isCommand: exportable.isCommand,
            acceptsInput: exportable.acceptsInput,
            modifiedDate: Date()
        )
    }

    func getMaskedValue(for value: String, isSensitive: Bool) -> String {
        if isSensitive {
            return encryptionService.mask(value)
        }
        return value
    }
}

// MARK: - Import Error

enum ImportError: LocalizedError {
    case invalidData(String)

    var errorDescription: String? {
        switch self {
        case .invalidData(let message):
            return "Invalid import data: \(message)"
        }
    }
}

