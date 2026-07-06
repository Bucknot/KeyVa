import Foundation
import Carbon
import AppKit

final class HotkeyService: @unchecked Sendable {
    static let shared = HotkeyService()
    
    var onHotkeyPressed: ((NSRunningApplication?) -> Void)?
    
    private var eventHotKeyRef: EventHotKeyRef?
    private var eventHandler: EventHandlerRef?
    private var currentConfig: HotkeyConfig
    
    private init() {
        // Load saved hotkey config or use default
        if let data = UserDefaults.standard.data(forKey: "hotkeyConfig"),
           let config = try? JSONDecoder().decode(HotkeyConfig.self, from: data) {
            currentConfig = config
            print("✅ Loaded hotkey from UserDefaults: \(config.displayString) (modifiers: \(config.modifierFlags))")
        } else {
            // Use default and save it to UserDefaults
            currentConfig = .default
            if let encoded = try? JSONEncoder().encode(HotkeyConfig.default) {
                UserDefaults.standard.set(encoded, forKey: "hotkeyConfig")
                print("✅ Saved default hotkey to UserDefaults: \(HotkeyConfig.default.displayString) (modifiers: \(HotkeyConfig.default.modifierFlags))")
            }
        }
    }
    
    func startMonitoring() {
        stopMonitoring() // Clear any existing handlers
        registerHotkey(config: currentConfig)
    }
    
    func stopMonitoring() {
        if let eventHotKeyRef = eventHotKeyRef {
            UnregisterEventHotKey(eventHotKeyRef)
            self.eventHotKeyRef = nil
        }
        if let eventHandler = eventHandler {
            RemoveEventHandler(eventHandler)
            self.eventHandler = nil
        }
    }
    
    func updateHotkey(_ config: HotkeyConfig) {
        currentConfig = config
        print("🔄 Updating hotkey to: \(config.displayString) (modifiers: \(config.modifierFlags))")
        
        // Save to UserDefaults
        if let encoded = try? JSONEncoder().encode(config) {
            UserDefaults.standard.set(encoded, forKey: "hotkeyConfig")
            print("💾 Saved updated hotkey to UserDefaults")
        }
        
        // Re-register hotkey
        stopMonitoring()
        registerHotkey(config: config)
    }
    
    func getCurrentConfig() -> HotkeyConfig {
        return currentConfig
    }
    
    private func registerHotkey(config: HotkeyConfig) {
        var hotKeyID = EventHotKeyID()
        hotKeyID.signature = OSType(0x4B595641) // 'KYVA'
        hotKeyID.id = 1
        
        var eventType = EventTypeSpec()
        eventType.eventClass = OSType(kEventClassKeyboard)
        eventType.eventKind = OSType(kEventHotKeyPressed)
        
        let handler: EventHandlerUPP = { (nextHandler, theEvent, userData) -> OSStatus in
            guard let userData = userData else { return noErr }
            let service = Unmanaged<HotkeyService>.fromOpaque(userData).takeUnretainedValue()
            
            // Capture synchronously — async dispatch can race and record Keyva as frontmost.
            let frontmostApp = NSWorkspace.shared.frontmostApplication
            
            DispatchQueue.main.async {
                service.onHotkeyPressed?(frontmostApp)
            }
            
            return noErr
        }
        
        let selfPointer = UnsafeMutableRawPointer(Unmanaged.passUnretained(self).toOpaque())
        
        InstallEventHandler(
            GetApplicationEventTarget(),
            handler,
            1,
            &eventType,
            selfPointer,
            &eventHandler
        )
        
        let status = RegisterEventHotKey(
            config.keyCode,
            config.modifierFlags,
            hotKeyID,
            GetApplicationEventTarget(),
            0,
            &eventHotKeyRef
        )
        
        if status != noErr {
            print("Failed to register hotkey: \(status)")
        }
    }
}

