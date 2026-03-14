import Foundation
import AppKit

enum TerminalApp: String, CaseIterable, Identifiable, Codable {
    case systemDefault
    case terminal
    case iterm
    case warp
    case alacritty
    case kitty
    case wezterm
    case ghostty
    
    var id: String { rawValue }
    
    var displayName: String {
        switch self {
        case .systemDefault: return "System Default"
        case .terminal: return "Terminal (macOS)"
        case .iterm: return "iTerm2"
        case .warp: return "Warp"
        case .alacritty: return "Alacritty"
        case .kitty: return "Kitty"
        case .wezterm: return "WezTerm"
        case .ghostty: return "Ghostty"
        }
    }
    
    var bundleIdentifier: String? {
        switch self {
        case .systemDefault: return nil
        case .terminal: return "com.apple.Terminal"
        case .iterm: return "com.googlecode.iterm2"
        case .warp: return "dev.warp.Warp-Stable"
        case .alacritty: return "org.alacritty"
        case .kitty: return "net.kovidgoyal.kitty"
        case .wezterm: return "com.github.wez.wezterm"
        case .ghostty: return "com.mitchellh.ghostty"
        }
    }
    
    var isInstalled: Bool {
        guard let bundleId = bundleIdentifier else { return true }
        return NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) != nil
    }
}

class TerminalService {
    nonisolated(unsafe) static let shared = TerminalService()
    
    // Properties for testing
    var isTestingMode = false
    var lastExecutedCommand: String? = nil
    
    private init() {}
    
    /// Executes a command in the user's default terminal
    /// - Parameter command: The command string to execute
    /// - Returns: True if the terminal was successfully opened, false otherwise
    @MainActor
    @discardableResult
    func executeInTerminal(_ command: String) -> Bool {
        if isTestingMode {
            lastExecutedCommand = command
            return true
        }
        
        print("🔵 Attempting to execute command: \(command)")
        
        // Use Process to launch default terminal with the command
        return executeViaProcess(command)
    }
    
    private func executeViaProcess(_ command: String) -> Bool {
        print("🔵 executeViaProcess called with command: '\(command)'")
        
        // Create a temporary init script that will be sourced
        let tempDir = FileManager.default.temporaryDirectory
        let initScriptPath = tempDir.appendingPathComponent("keyva_init_\(UUID().uuidString).sh")
        
        do {
            // Write the command to an init script
            let initScriptContent = """
            # KeyVa command execution
            \(command)
            
            # Clean up this init script
            rm -f "\(initScriptPath.path)"
            """
            
            try initScriptContent.write(to: initScriptPath, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: initScriptPath.path)
            
            // Create the main script that sources the init script and starts an interactive shell
            let scriptPath = tempDir.appendingPathComponent("keyva_launch_\(UUID().uuidString).command")
            let scriptContent = """
            #!/bin/bash
            # Source the command in the current shell
            source "\(initScriptPath.path)"
            
            # Start an interactive bash shell (inherits the sourced environment)
            exec bash -i
            """
            
            print("🔵 Script content:\n\(scriptContent)")
            
            try scriptContent.write(to: scriptPath, atomically: true, encoding: .utf8)
            try FileManager.default.setAttributes([.posixPermissions: 0o755], ofItemAtPath: scriptPath.path)
            
            // Open the appropriate terminal with the script
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            
            let preferred = preferredTerminal
            if preferred != .systemDefault, let bundleId = preferred.bundleIdentifier, let appUrl = NSWorkspace.shared.urlForApplication(withBundleIdentifier: bundleId) {
                // If a specific terminal is selected and installed, use it explicitly
                process.arguments = ["-a", appUrl.path, scriptPath.path]
                print("🔵 Using preferred terminal: \(preferred.displayName) at \(appUrl.path)")
            } else {
                process.arguments = [scriptPath.path]
                print("🔵 Using system default terminal")
            }
            
            try process.run()
            
            // Clean up the launch script after a delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                try? FileManager.default.removeItem(at: scriptPath)
            }
            
            print("✅ Successfully launched default terminal via Process")
            return true
        } catch {
            print("❌ Process method failed: \(error)")
            return false
        }
    }
    
    /// Shows a confirmation dialog before executing a command
    /// - Parameters:
    ///   - command: The command to execute
    ///   - onConfirm: Callback when user confirms
    ///   - onCancel: Callback when user cancels
    @MainActor
    func showConfirmationDialog(for command: String, onConfirm: @escaping () -> Void, onCancel: @escaping () -> Void) {
        if isTestingMode {
            onConfirm()
            return
        }
        
        // Ensure we're on the main thread and the app is active
        NSApp.activate(ignoringOtherApps: true)
        
        let alert = NSAlert()
        alert.messageText = "Execute Command?"
        alert.informativeText = "This will run the following command in a new terminal window:\n\n\(command)"
        alert.alertStyle = .warning
        alert.addButton(withTitle: "Execute")
        alert.addButton(withTitle: "Cancel")
        
        // Add "Don't ask again" checkbox
        alert.showsSuppressionButton = true
        alert.suppressionButton?.title = "Don't ask again"
        
        // Show as modal dialog
        let response = alert.runModal()
        
        // Save the "don't ask again" preference
        if alert.suppressionButton?.state == .on {
            UserDefaults.standard.set(false, forKey: "confirmBeforeExecutingCommands")
        }
        
        if response == .alertFirstButtonReturn {
            onConfirm()
        } else {
            onCancel()
        }
    }
    
    /// Check if confirmation is required before executing commands
    var shouldConfirmBeforeExecuting: Bool {
        // Default to true (ask for confirmation) if the key doesn't exist
        UserDefaults.standard.object(forKey: "confirmBeforeExecutingCommands") as? Bool ?? true
    }
    
    /// Sets whether to confirm before executing commands
    func setConfirmBeforeExecuting(_ enabled: Bool) {
        UserDefaults.standard.set(enabled, forKey: "confirmBeforeExecutingCommands")
    }

    /// Gets or sets the preferred terminal application
    var preferredTerminal: TerminalApp {
        get {
            if let rawValue = UserDefaults.standard.string(forKey: "preferredTerminalApp"),
               let app = TerminalApp(rawValue: rawValue) {
                return app
            }
            return .systemDefault
        }
        set {
            UserDefaults.standard.set(newValue.rawValue, forKey: "preferredTerminalApp")
        }
    }
    
    /// Gets a list of installed terminal applications including the system default
    var availableTerminals: [TerminalApp] {
        TerminalApp.allCases.filter { $0.isInstalled }
    }
}


