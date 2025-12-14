import Foundation
import ServiceManagement

final class LaunchAtLoginService: Sendable {
    nonisolated(unsafe) static let shared = LaunchAtLoginService()
    
    private init() {}
    
    var isEnabled: Bool {
        get {
            // For macOS 13+, use SMAppService
            if #available(macOS 13.0, *) {
                return SMAppService.mainApp.status == .enabled
            } else {
                // Fallback for older macOS versions - check UserDefaults
                return UserDefaults.standard.bool(forKey: "launchAtLogin")
            }
        }
    }
    
    func setEnabled(_ enabled: Bool) throws {
        if #available(macOS 13.0, *) {
            if enabled {
                if SMAppService.mainApp.status == .enabled {
                    print("✅ Launch at login already enabled")
                } else {
                    try SMAppService.mainApp.register()
                    print("✅ Enabled launch at login")
                }
            } else {
                if SMAppService.mainApp.status == .enabled {
                    try SMAppService.mainApp.unregister()
                    print("🚫 Disabled launch at login")
                } else {
                    print("🚫 Launch at login already disabled")
                }
            }
        } else {
            // Fallback for older macOS versions
            UserDefaults.standard.set(enabled, forKey: "launchAtLogin")
            print("\(enabled ? "✅" : "🚫") Launch at login \(enabled ? "enabled" : "disabled") (legacy)")
        }
    }
}

