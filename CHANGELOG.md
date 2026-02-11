# Changelog

All notable changes to KeyVa will be documented in this file.

The format is based on [Keep a Changelog](https://keepachangelog.com/en/1.0.0/),
and this project adheres to [Semantic Versioning](https://semver.org/spec/v2.0.0.html).

## [1.3.0] - 2026-02-11

### Added
- **Copy Animation** - When selecting a key-value pair, the selected row visually flies up toward the menu bar while the search window fades out, providing clear feedback that the value was copied
- **Copy Animation Toggle** - New setting in Preferences to enable/disable the copy animation (enabled by default)

### Changed
- **Settings Layout** - Swapped Preferences and Global Hotkey card positions to minimize empty space

## [1.2.0] - 2026-02-05

### Changed
- **Redesigned Settings Window** - Complete UI overhaul with a modern card-based layout
  - New horizontal arrangement with dedicated sections for Hotkey, Preferences, and Data Management
  - Improved visual hierarchy with consistent styling across all settings cards
  - Enhanced hover effects on key-value list items
  - Cleaner hotkey recorder design with better visual feedback
- **Improved Add/Edit Pair Sheet** - Better form layout with more descriptive option text
  - Command option: "Opens a new Terminal window and runs this value as a shell command"
  - Sensitive option: "Securely stored with encryption, value hidden until used"
- **Increased Settings Window Size** - Minimum size now 650x550 for better content display

### Fixed
- Fixed hotkey recorder not capturing keyboard input in certain scenarios

## [1.1.0] - 2024-12-14

### Added
- **Filter Search Bar** - Quickly filter through your key-value pairs in Settings
- **Delete Confirmation** - Confirmation dialog before deleting entries to prevent accidents
- **Import/Export Functionality** - Backup and restore your data
  - Export all key-value pairs to JSON format
  - Import from JSON files to restore or migrate data

## [1.0.0] - 2024-12-01

### Added
- Initial release of KeyVa
- **Global Hotkey** - Customizable keyboard shortcut to open search (default: ⌘⇧Space)
- **Smart Fuzzy Search** - Find entries even with typos
- **Key-Value Storage** - Store and organize text snippets
- **Secure Storage** - Mark entries as sensitive for encrypted Keychain storage
- **Command Execution** - Option to execute values as terminal commands
- **Menu Bar Integration** - Lives in your menu bar for quick access
- **Full Keyboard Navigation** - Use the app entirely without a mouse
- **macOS Native** - Built with SwiftUI for a native macOS experience

