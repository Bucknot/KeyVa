import Foundation
import SwiftUI
import Combine

@MainActor
class SearchViewModel: ObservableObject {
    @Published var searchText = ""
    @Published var filteredPairs: [KeyValuePair] = []
    @Published var selectedIndex = 0
    @Published var shouldClose = false
    @Published var pendingInputCommand: KeyValuePair? = nil
    @Published var commandInputText: String = ""
    
    var onClose: (() -> Void)?
    var onAddPair: (() -> Void)?
    var onAnimatedClose: ((KeyValuePair, String, CGRect) -> Void)?
    var rowFrames: [Int: CGRect] = [:]
    
    private let cloudKitService = CloudKitService.shared
    private let searchService = SearchService.shared
    private let clipboardService = ClipboardService.shared
    private let encryptionService = EncryptionService.shared
    private let terminalService = TerminalService.shared
    private var cancellables = Set<AnyCancellable>()
    
    init() {
        // Subscribe to search text changes
        let isRunningTests = ProcessInfo.processInfo.environment["XCTestConfigurationFilePath"] != nil
        
        if isRunningTests {
            $searchText
                .sink { [weak self] query in
                    self?.performSearch(query)
                }
                .store(in: &cancellables)
        } else {
            $searchText
                .debounce(for: .milliseconds(100), scheduler: DispatchQueue.main)
                .sink { [weak self] query in
                    self?.performSearch(query)
                }
                .store(in: &cancellables)
        }
        
        // Subscribe to CloudKit pairs updates
        cloudKitService.$pairs
            .sink { [weak self] _ in
                guard let self = self else { return }
                self.performSearch(self.searchText)
            }
            .store(in: &cancellables)
        
        // Initial search
        performSearch("")
    }
    
    func reset() {
        searchText = ""
        selectedIndex = 0
        shouldClose = false
        performSearch("")
    }
    
    private func performSearch(_ query: String) {
        filteredPairs = searchService.search(query, in: cloudKitService.pairs)
        
        // Always reset selected index to 0 when search results change
        selectedIndex = 0
    }
    
    func moveSelectionUp() {
        guard !filteredPairs.isEmpty else { return }
        
        if selectedIndex > 0 {
            selectedIndex -= 1
        } else {
            // Wrap to bottom
            selectedIndex = filteredPairs.count - 1
        }
    }
    
    func moveSelectionDown() {
        guard !filteredPairs.isEmpty else { return }
        
        if selectedIndex < filteredPairs.count - 1 {
            selectedIndex += 1
        } else {
            // Wrap to top
            selectedIndex = 0
        }
    }
    
    func selectCurrent() {
        guard selectedIndex < filteredPairs.count else { return }
        let pair = filteredPairs[selectedIndex]
        handlePairSelection(pair)
    }
    
    func selectPair(_ pair: KeyValuePair) {
        // Update selected index to match the clicked pair
        if let index = filteredPairs.firstIndex(where: { $0.id == pair.id }) {
            selectedIndex = index
        }
        handlePairSelection(pair)
    }
    
    private func handlePairSelection(_ pair: KeyValuePair) {
        let actualValue = getActualValue(for: pair)
        
        if pair.isCommand {
            if pair.acceptsInput {
                // Show input prompt
                commandInputText = ""
                pendingInputCommand = pair
            } else {
                executeCommandFlow(actualValue: actualValue)
            }
        } else {
            // Copy to clipboard
            clipboardService.copy(actualValue)
            // Use animated close if enabled and available, otherwise regular close
            let animationEnabled = UserDefaults.standard.object(forKey: "copyAnimationEnabled") as? Bool ?? true
            let rowFrame = rowFrames[selectedIndex] ?? .zero
            if animationEnabled, let onAnimatedClose = onAnimatedClose {
                onAnimatedClose(pair, getDisplayValue(for: pair), rowFrame)
            } else {
                onClose?()
            }
        }
    }
    
    private func executeCommandFlow(actualValue: String) {
        if self.terminalService.shouldConfirmBeforeExecuting {
            self.terminalService.showConfirmationDialog(for: actualValue, onConfirm: { [weak self] in
                self?.executeCommand(actualValue)
                self?.onClose?()
            }, onCancel: { [weak self] in
                self?.onClose?()
            })
        } else {
            // Execute without confirmation
            self.executeCommand(actualValue)
            self.onClose?()
        }
    }
    
    func executeCommandWithInput() {
        guard let pair = pendingInputCommand else { return }
        let actualValue = getActualValue(for: pair)
        
        // Format command with input
        var formattedCommand = actualValue
        if actualValue.contains("{{{input}}}") {
            formattedCommand = actualValue.replacingOccurrences(of: "{{{input}}}", with: commandInputText)
        } else {
            // If {{{input}}} token is missing, just append to the end
            let separator = actualValue.hasSuffix(" ") ? "" : " "
            formattedCommand = actualValue + separator + commandInputText
        }
        
        // Reset state
        pendingInputCommand = nil
        commandInputText = ""
        
        // Proceed with flow
        executeCommandFlow(actualValue: formattedCommand)
    }
    
    func cancelCommandInput() {
        pendingInputCommand = nil
        commandInputText = ""
    }
    
    private func executeCommand(_ command: String) {
        print("🔍 executeCommand called with: \(command)")
        let success = terminalService.executeInTerminal(command)
        if !success && !terminalService.isTestingMode {
            print("🔍 Terminal execution failed, showing error alert")
            // Show error alert
            let alert = NSAlert()
            alert.messageText = "Failed to Execute Command"
            alert.informativeText = "Could not open the terminal to execute the command. Please try again."
            alert.alertStyle = .critical
            alert.addButton(withTitle: "OK")
            alert.runModal()
        }
    }
    
    func getDisplayValue(for pair: KeyValuePair) -> String {
        if pair.isSensitive {
            return encryptionService.mask(pair.value)
        }
        return pair.value
    }
    
    private func getActualValue(for pair: KeyValuePair) -> String {
        if pair.isSensitive {
            if let decrypted = try? encryptionService.decrypt(pair.value) {
                return decrypted
            }
            print("⚠️ Failed to decrypt sensitive value for key: \(pair.key)")
            return "Error: Failed to decrypt"
        }
        return pair.value
    }
    
    func close() {
        onClose?()
    }
    
    func openAddPair() {
        onAddPair?()
    }
}

