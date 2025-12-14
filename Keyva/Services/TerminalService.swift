import Foundation
import AppKit

class TerminalService {
    nonisolated(unsafe) static let shared = TerminalService()
    
    private init() {}
    
    /// Executes a command in the user's default terminal (Terminal.app)
    /// - Parameter command: The command string to execute
    /// - Returns: True if the terminal was successfully opened, false otherwise
    @MainActor
    @discardableResult
    func executeInTerminal(_ command: String) -> Bool {
        print("🔵 Attempting to execute command: \(command)")
        
        // Try AppleScript first (requires Automation permission)
        if executeViaAppleScript(command) {
            return true
        }
        
        print("⚠️ AppleScript failed, trying Process method...")
        
        // Fallback: Use Process to launch Terminal with the command
        return executeViaProcess(command)
    }
    
    private func executeViaAppleScript(_ command: String) -> Bool {
        // Escape backslashes first, then double quotes
        let escapedCommand = command
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
        
        let script = """
        tell application "Terminal"
            activate
            do script "\(escapedCommand)"
        end tell
        """
        
        print("🔵 AppleScript:\n\(script)")
        
        guard let appleScript = NSAppleScript(source: script) else {
            print("❌ Failed to create AppleScript")
            return false
        }
        
        var error: NSDictionary?
        let result = appleScript.executeAndReturnError(&error)
        
        if let error = error {
            print("❌ AppleScript failed: \(error)")
            if let message = error["NSAppleScriptErrorMessage"] as? String {
                print("❌ Error message: \(message)")
            }
            return false
        }
        
        print("✅ Successfully executed via AppleScript")
        return true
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
            
            // Open Terminal with the script
            let process = Process()
            process.executableURL = URL(fileURLWithPath: "/usr/bin/open")
            process.arguments = ["-a", "Terminal", scriptPath.path]
            
            try process.run()
            
            // Clean up the launch script after a delay
            DispatchQueue.main.asyncAfter(deadline: .now() + 30) {
                try? FileManager.default.removeItem(at: scriptPath)
            }
            
            print("✅ Successfully launched Terminal via Process")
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
}


