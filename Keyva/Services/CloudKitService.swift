import Foundation
import Combine

@MainActor
class CloudKitService: ObservableObject {
    nonisolated(unsafe) static let shared = CloudKitService()
    
    @Published var pairs: [KeyValuePair] = []
    @Published var syncStatus: SyncStatus = .idle
    @Published var errorMessage: String?
    
    private var cancellables = Set<AnyCancellable>()
    
    enum SyncStatus {
        case idle
        case syncing
        case success
        case error
    }
    
    nonisolated private init() {
        // Local storage only - no CloudKit needed
    }
    
    func initialize() {
        // Migrate data from old bundle identifier if needed
        migrateFromOldBundleIdentifier()
        
        // Load cached data from UserDefaults
        loadLocalCache()
    }
    
    private func migrateFromOldBundleIdentifier() {
        // Check if we've already migrated
        if UserDefaults.standard.bool(forKey: "didMigrateFromKeyva") {
            return
        }
        
        // Try to access old UserDefaults under the old bundle ID
        if let oldDefaults = UserDefaults(suiteName: "com.keyva.Keyva") {
            print("🔄 Migrating data from Keyva to KeyVa...")
            
            // Migrate cached pairs
            if let oldData = oldDefaults.data(forKey: "cachedPairs") {
                UserDefaults.standard.set(oldData, forKey: "cachedPairs")
                print("✅ Migrated key-value pairs")
            }
            
            // Migrate hotkey config
            if let oldHotkeyData = oldDefaults.data(forKey: "hotkeyConfig") {
                UserDefaults.standard.set(oldHotkeyData, forKey: "hotkeyConfig")
                print("✅ Migrated hotkey config")
            }
            
            // Migrate launch at login setting
            if oldDefaults.object(forKey: "launchAtLogin") != nil {
                let launchAtLogin = oldDefaults.bool(forKey: "launchAtLogin")
                UserDefaults.standard.set(launchAtLogin, forKey: "launchAtLogin")
                print("✅ Migrated launch at login setting")
            }
            
            // Mark migration as complete
            UserDefaults.standard.set(true, forKey: "didMigrateFromKeyva")
            print("🎉 Migration complete!")
        } else {
            // No old data found, mark as migrated anyway
            UserDefaults.standard.set(true, forKey: "didMigrateFromKeyva")
        }
    }
    
    // MARK: - CRUD Operations (Local Storage Only)
    
    func add(_ pair: KeyValuePair) async {
        pairs.append(pair)
        saveLocalCache()
    }
    
    func update(_ pair: KeyValuePair) async {
        if let index = pairs.firstIndex(where: { $0.id == pair.id }) {
            pairs[index] = pair
            saveLocalCache()
        }
    }
    
    func delete(_ pair: KeyValuePair) async {
        pairs.removeAll { $0.id == pair.id }
        saveLocalCache()
    }
    
    func fetchAll() async {
        // Data is always loaded from local cache
        loadLocalCache()
    }
    
    // MARK: - Local Cache
    
    private func saveLocalCache() {
        if let encoded = try? JSONEncoder().encode(pairs) {
            UserDefaults.standard.set(encoded, forKey: "cachedPairs")
        }
    }
    
    private func loadLocalCache() {
        if let data = UserDefaults.standard.data(forKey: "cachedPairs"),
           let decoded = try? JSONDecoder().decode([KeyValuePair].self, from: data) {
            pairs = decoded
        }
    }
}
