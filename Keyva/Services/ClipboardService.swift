import AppKit

final class ClipboardService: @unchecked Sendable {
    static let shared = ClipboardService()
    
    private let pasteboard = NSPasteboard.general
    
    private init() {}
    
    func copy(_ text: String) {
        pasteboard.clearContents()
        pasteboard.setString(text, forType: .string)
    }
    
    func getCurrentContent() -> String? {
        return pasteboard.string(forType: .string)
    }
}

