import SwiftUI

@main
struct KeyvaApp: App {
    @NSApplicationDelegateAdaptor(AppDelegate.self) var appDelegate
    
    var body: some Scene {
        Settings {
            EmptyView()
        }
    }
}

// Note: This app uses local storage (UserDefaults) only.
// No iCloud/CloudKit - works without Apple Developer account!

