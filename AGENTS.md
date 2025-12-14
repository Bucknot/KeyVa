# AGENTS.md - Guidelines for AI Agents

This document provides context and guidelines for AI agents (like Claude, GPT-4, etc.) working on the Keyva codebase.

## Project Overview

**Keyva** is a macOS menu bar application built with Swift and SwiftUI that allows users to store and quickly access text values (key-value pairs) via a global hotkey. Data syncs across devices using CloudKit.

### Core Functionality
- Menu bar app (no dock icon)
- Global hotkey (default: ⌘⇧Space) opens search window
- Spotlight-like search interface with fuzzy matching
- Settings window for managing keys/values and configuring hotkey
- CloudKit integration for cross-device sync
- Full keyboard navigation support

## Architecture

### Pattern: MVVM (Model-View-ViewModel)

**Models** (`Keyva/Models/`)
- `KeyValuePair.swift`: Main data model, CloudKit-compatible
- `HotkeyConfig.swift`: Hotkey configuration with display formatting

**ViewModels** (`Keyva/ViewModels/`)
- `SettingsViewModel.swift`: Settings business logic (CRUD, validation, hotkey management)
- `SearchViewModel.swift`: Search logic, keyboard navigation, clipboard copying

**Views** (`Keyva/Views/`)
- `SettingsView.swift`: Settings UI with hotkey recorder and key-value list
- `SearchView.swift`: Floating search panel with keyboard event handling

**Services** (`Keyva/Services/`)
- `CloudKitService.swift`: CloudKit operations, local caching, sync status
- `HotkeyService.swift`: Global hotkey registration using Carbon API
- `ClipboardService.swift`: NSPasteboard wrapper
- `SearchService.swift`: Fuzzy search algorithm with scoring

**App Entry** (`Keyva/`)
- `KeyvaApp.swift`: SwiftUI App entry point
- `AppDelegate.swift`: NSApplicationDelegate for menu bar and window management

## Key Technical Details

### CloudKit Integration
- Uses **private database** (user-specific data)
- Record type: `KeyValuePair` with fields: `key`, `value`, `modifiedDate`
- Local caching with UserDefaults for offline support
- Automatic conflict resolution (last-write-wins)

### Hotkey Implementation
- Uses Carbon API (`EventHotKeyRef`, `RegisterEventHotKey`)
- Requires at least one modifier key (⌘, ⇧, ⌥, or ⌃)
- Stored in UserDefaults as `HotkeyConfig`
- Re-registered when updated

### Search Algorithm
- Multi-tiered scoring system:
  - Exact match: 1000 points
  - Prefix match: 500+ points
  - Contains match: 250+ points
  - Fuzzy match: variable points based on character matches
- Case-insensitive
- Consecutive character matches get bonus scores

### Window Management
- Settings: Regular `NSWindow` with standard controls
- Search: `NSPanel` with `.floating` level, borderless, centered on screen
- Search window closes on focus loss or Escape key

## Code Style and Conventions

### Swift Style
- Use Swift 6 syntax
- Prefer `struct` over `class` for models
- Use `@MainActor` for view models
- Leverage Combine for reactive updates
- Use `async/await` for CloudKit operations

### Naming Conventions
- Models: Singular nouns (e.g., `KeyValuePair`)
- ViewModels: `[Feature]ViewModel`
- Views: `[Feature]View`
- Services: `[Feature]Service` with `.shared` singleton pattern

### File Organization
- Group related files in directories
- One primary type per file
- Keep views and view models separate

## Testing Guidelines

### Test Structure
All tests in `KeyvaTests/`:
- Model tests: CloudKit conversion, validation
- Service tests: Business logic, algorithms
- ViewModel tests: State management, user interactions

### Testing Patterns
- Use `XCTest` framework
- Mark async test methods with `async throws`
- Use `@MainActor` for view model tests
- Mock CloudKit for integration tests
- Test edge cases (empty strings, special characters, etc.)

### Running Tests
```bash
xcodebuild test -scheme Keyva -destination 'platform=macOS'
```

## Common Modification Scenarios

### Adding a New Key-Value Field
1. Update `KeyValuePair` model in `Models/KeyValuePair.swift`
2. Update `toCKRecord()` and `fromCKRecord()` methods
3. Update `SettingsView.swift` to display new field
4. Update `AddEditPairSheet` to edit new field
5. Add validation in `SettingsViewModel` if needed
6. Add tests for the new field

### Modifying Search Algorithm
1. Update `SearchService.swift` `calculateScore()` method
2. Add/update tests in `SearchServiceTests.swift`
3. Consider performance implications for large datasets
4. Maintain case-insensitive behavior

### Changing UI Behavior
1. Identify if change is in View or ViewModel
2. If ViewModel: update business logic, then update tests
3. If View: update SwiftUI code, consider keyboard navigation
4. Test with keyboard-only navigation
5. Verify window positioning and focus behavior

### Adding New Settings
1. Add property to appropriate ViewModel
2. Store in UserDefaults or CloudKit as appropriate
3. Add UI in `SettingsView.swift`
4. Add validation if needed
5. Add tests for new setting

## Dependencies

### External Frameworks (Native)
- **CloudKit**: iCloud sync
- **Carbon**: Global hotkey monitoring
- **AppKit**: Menu bar integration, NSPanel
- **SwiftUI**: UI framework
- **Combine**: Reactive programming

### Build Tools
- **XcodeGen**: Project file generation from `project.yml`
- **Xcode 15.0+**: Required for Swift 6 and macOS 13 SDK

## Project Generation

The Xcode project is generated from `project.yml` using XcodeGen:

```bash
xcodegen
```

**Important**: Do NOT manually edit the `.xcodeproj` file. Always modify `project.yml` and regenerate.

### Key project.yml Sections
- `targets`: Main app and test targets
- `settings`: Swift version, deployment target
- `info`: Info.plist properties (includes `LSUIElement: true`)
- `entitlements`: CloudKit and app sandbox capabilities

## Common Pitfalls

### 1. CloudKit Permissions
- Ensure entitlements file includes CloudKit and app sandbox
- User must be signed in to iCloud
- Test both online and offline scenarios

### 2. Global Hotkey Conflicts
- Some system hotkeys can't be overridden
- Accessibility permissions required on first use
- Test with various modifier combinations

### 3. Window Focus Issues
- Search window must handle focus loss gracefully
- Ensure keyboard events are properly captured
- Test with multiple spaces/displays

### 4. Thread Safety
- Always update UI on main thread
- Use `@MainActor` for ViewModels
- CloudKit callbacks may be on background threads

### 5. Memory Management
- Avoid retain cycles with `[weak self]` in closures
- Properly remove event handlers in `deinit`
- Cancel Combine subscriptions

## Debugging Tips

### Enable CloudKit Logging
Add to scheme environment variables:
```
CK_LOGGING_LEVEL = 2
```

### View Hierarchy Debugging
For menu bar and window issues:
```bash
po NSApp.windows
po NSApp.keyWindow
```

### Hotkey Registration Issues
Check return status from `RegisterEventHotKey()`:
- `noErr` (0): Success
- `-9868`: Invalid hotkey
- `-9870`: Already registered

### Search Results Not Appearing
1. Check CloudKit fetch completion
2. Verify local cache loading
3. Check search algorithm scoring
4. Inspect `filteredPairs` in SearchViewModel

## Feature Flags and Configuration

Currently minimal configuration. Future enhancements might include:

- Search algorithm weights (in `SearchService`)
- Window dimensions (in `AppDelegate`)
- Sync frequency (in `CloudKitService`)
- Cache expiration (in `CloudKitService`)

## iOS Compatibility Notes

The current codebase is macOS-only, but designed with future iOS support in mind:

- **CloudKit models** are platform-agnostic
- **Services** use minimal platform-specific APIs
- **ViewModels** are pure Swift with Combine
- **Views** would need iOS-specific implementations

For iOS port:
1. Create iOS target in `project.yml`
2. Share Models, ViewModels, Services (create shared framework)
3. Rewrite Views for iOS (UIKit or SwiftUI)
4. Replace global hotkey with different trigger mechanism
5. Share CloudKit container identifier

## Performance Considerations

### Search Performance
- Current implementation is O(n*m) where n=pairs, m=query length
- Acceptable for <10,000 pairs
- For larger datasets, consider indexing

### CloudKit Sync
- Batch operations for efficiency
- Implement incremental sync (currently full fetch)
- Monitor CKQueryOperation result limits

### Memory Usage
- Keep local cache reasonable size
- Consider pagination for very large datasets
- Profile with Instruments for memory leaks

## Security Considerations

- **Data Privacy**: CloudKit private database ensures user data privacy
- **App Sandbox**: Enabled for App Store distribution
- **No Plain Text Secrets**: Don't store API keys or passwords in code
- **Future**: Consider encrypting sensitive values before CloudKit storage

## Accessibility

Current support:
- ✅ Full keyboard navigation
- ✅ VoiceOver-compatible system symbols
- ⚠️ Limited VoiceOver descriptions (needs improvement)
- ⚠️ No custom color schemes for visual impairments

To improve:
1. Add `.accessibilityLabel()` modifiers
2. Test with VoiceOver enabled
3. Support high contrast mode
4. Add `.accessibilityHint()` for complex interactions

## Version History

- **v1.0.0** (Current): Initial release with core functionality

## Contact and Contribution

When making changes:
1. ✅ Run tests (`xcodebuild test`)
2. ✅ Verify functionality manually
3. ✅ Update tests if adding features
4. ✅ Update this document if architecture changes
5. ✅ Regenerate project with `xcodegen` if changing `project.yml`

---

**Remember**: This is a production app. Prioritize stability, user experience, and data integrity. When in doubt, add tests and validation.





