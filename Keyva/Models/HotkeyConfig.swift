import Foundation
import Carbon

struct HotkeyConfig: Codable, Equatable {
    var keyCode: UInt32
    var modifierFlags: UInt32
    
    static let `default` = HotkeyConfig(
        keyCode: UInt32(kVK_Space), // Space key
        modifierFlags: UInt32(cmdKey | shiftKey) // Cmd+Shift
    )
    
    var displayString: String {
        var parts: [String] = []
        
        if modifierFlags & UInt32(cmdKey) != 0 {
            parts.append("⌘")
        }
        if modifierFlags & UInt32(shiftKey) != 0 {
            parts.append("⇧")
        }
        if modifierFlags & UInt32(optionKey) != 0 {
            parts.append("⌥")
        }
        if modifierFlags & UInt32(controlKey) != 0 {
            parts.append("⌃")
        }
        
        parts.append(keyCodeToString(keyCode))
        
        return parts.joined(separator: "")
    }
    
    private func keyCodeToString(_ keyCode: UInt32) -> String {
        switch Int(keyCode) {
        case kVK_Space: return "Space"
        case kVK_Return: return "↩"
        case kVK_Delete: return "⌫"
        case kVK_Escape: return "⎋"
        case kVK_Tab: return "⇥"
        case kVK_ANSI_A...kVK_ANSI_Z:
            let char = Character(UnicodeScalar(Int(keyCode) - kVK_ANSI_A + 65)!)
            return String(char)
        case kVK_ANSI_0...kVK_ANSI_9:
            return String(keyCode - UInt32(kVK_ANSI_0))
        default:
            return "?"
        }
    }
}


