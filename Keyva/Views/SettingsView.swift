import SwiftUI
import Carbon

struct SettingsView: View {
    @EnvironmentObject var viewModel: SettingsViewModel
    @State private var showingAddSheet = false
    @State private var editingPair: KeyValuePair?
    @State private var pairToDelete: KeyValuePair?

    var body: some View {
        VStack(spacing: 0) {
            // Header
            HStack {
                Text("KeyVa Settings")
                    .font(.title)
                    .fontWeight(.bold)
                
                Spacer()
                
                // Sync status indicator
                syncStatusView
                
                Button(action: viewModel.refreshData) {
                    Image(systemName: "arrow.clockwise")
                }
                .buttonStyle(.borderless)
            }
            .padding()
            
            Divider()
            
            // Hotkey Configuration
            VStack(alignment: .leading, spacing: 12) {
                Text("Global Hotkey")
                    .font(.headline)
                
                HotkeyRecorderView(
                    config: $viewModel.hotkeyConfig,
                    isRecording: $viewModel.isRecordingHotkey,
                    onRecord: viewModel.recordHotkey,
                    onStartRecording: viewModel.startRecordingHotkey,
                    onCancelRecording: viewModel.cancelRecording
                )
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))
            
            Divider()
            
            // App Preferences
            VStack(alignment: .leading, spacing: 12) {
                Text("Preferences")
                    .font(.headline)
                
                Toggle("Launch at Login", isOn: Binding(
                    get: { viewModel.launchAtLogin },
                    set: { _ in viewModel.toggleLaunchAtLogin() }
                ))
                .toggleStyle(.switch)
                
                Toggle("Confirm Before Executing Commands", isOn: Binding(
                    get: { viewModel.confirmBeforeExecutingCommands },
                    set: { _ in viewModel.toggleConfirmBeforeExecutingCommands() }
                ))
                .toggleStyle(.switch)
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Data Management
            VStack(alignment: .leading, spacing: 12) {
                Text("Data Management")
                    .font(.headline)

                HStack(spacing: 12) {
                    Button(action: viewModel.initiateExport) {
                        Label("Export Data...", systemImage: "square.and.arrow.up")
                    }
                    .disabled(viewModel.pairs.isEmpty || viewModel.isExporting)

                    Button(action: viewModel.initiateImport) {
                        Label("Import Data...", systemImage: "square.and.arrow.down")
                    }
                    .disabled(viewModel.isImporting)
                }
            }
            .padding()
            .background(Color(NSColor.controlBackgroundColor))

            Divider()

            // Key-Value Pairs List
            VStack(alignment: .leading, spacing: 12) {
                HStack {
                    Text("Key-Value Pairs")
                        .font(.headline)

                    Spacer()

                    Button(action: { showingAddSheet = true }) {
                        Label("Add", systemImage: "plus")
                    }
                }

                // Filter search bar
                HStack {
                    Image(systemName: "magnifyingglass")
                        .foregroundColor(.secondary)
                    TextField("Filter pairs...", text: $viewModel.filterQuery)
                        .textFieldStyle(.plain)
                    if !viewModel.filterQuery.isEmpty {
                        Button(action: { viewModel.filterQuery = "" }) {
                            Image(systemName: "xmark.circle.fill")
                                .foregroundColor(.secondary)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(8)
                .background(Color(NSColor.textBackgroundColor))
                .cornerRadius(8)

                if viewModel.pairs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "tray")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        Text("No key-value pairs yet")
                            .foregroundColor(.secondary)
                        Text("Click the + button to add your first pair")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else if viewModel.filteredPairs.isEmpty {
                    VStack(spacing: 12) {
                        Image(systemName: "magnifyingglass")
                            .font(.system(size: 48))
                            .foregroundColor(.secondary)
                        Text("No matching pairs")
                            .foregroundColor(.secondary)
                        Text("Try a different search term")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                } else {
                    List {
                        ForEach(viewModel.filteredPairs) { pair in
                            KeyValueRow(
                                pair: pair,
                                displayValue: viewModel.getDisplayValue(for: pair),
                                onEdit: {
                                    editingPair = pair
                                    viewModel.editingPair = pair
                                },
                                onDelete: {
                                    pairToDelete = pair
                                }
                            )
                        }
                    }
                }
            }
            .padding()
        }
        .frame(minWidth: 600, minHeight: 500)
        .sheet(isPresented: $showingAddSheet) {
            AddEditPairSheet(mode: .add, onSave: { key, value, isSensitive, isCommand in
                viewModel.addPair(key: key, value: value, isSensitive: isSensitive, isCommand: isCommand)
                showingAddSheet = false
            }, onCancel: {
                showingAddSheet = false
            })
        }
        .sheet(item: $editingPair) { pair in
            AddEditPairSheet(mode: .edit(pair), onSave: { key, value, isSensitive, isCommand in
                viewModel.updatePair(pair, key: key, value: value, isSensitive: isSensitive, isCommand: isCommand)
                editingPair = nil
                viewModel.editingPair = nil
            }, onCancel: {
                editingPair = nil
                viewModel.editingPair = nil
            })
        }
        .alert(viewModel.alertTitle, isPresented: $viewModel.showAlert) {
            Button("OK", role: .cancel) {}
        } message: {
            Text(viewModel.alertMessage)
        }
        .alert("Export Unencrypted Data", isPresented: $viewModel.showExportWarning) {
            Button("Cancel", role: .cancel) {}
            Button("Export Anyway") {
                viewModel.performExport()
            }
        } message: {
            Text("The exported file will contain all your data in plain text format, including sensitive values that are normally encrypted. Store this file securely.")
        }
        .alert("Delete Pair", isPresented: Binding(
            get: { pairToDelete != nil },
            set: { if !$0 { pairToDelete = nil } }
        )) {
            Button("Cancel", role: .cancel) {
                pairToDelete = nil
            }
            Button("Delete", role: .destructive) {
                if let pair = pairToDelete {
                    viewModel.deletePair(pair)
                    pairToDelete = nil
                }
            }
        } message: {
            if let pair = pairToDelete {
                Text("Are you sure you want to delete \"\(pair.key)\"? This action cannot be undone.")
            }
        }
        .sheet(isPresented: $viewModel.showImportConflicts) {
            ImportConflictSheet(
                conflicts: $viewModel.importConflicts,
                onApply: viewModel.resolveConflictsAndImport,
                onCancel: viewModel.cancelImport,
                getMaskedValue: viewModel.getMaskedValue
            )
        }
    }
    
    @ViewBuilder
    private var syncStatusView: some View {
        switch viewModel.syncStatus {
        case .idle:
            EmptyView()
        case .syncing:
            HStack(spacing: 6) {
                ProgressView()
                    .scaleEffect(0.7)
                Text("Syncing...")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        case .success:
            HStack(spacing: 6) {
                Image(systemName: "checkmark.circle.fill")
                    .foregroundColor(.green)
                Text("Synced")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        case .error:
            HStack(spacing: 6) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .foregroundColor(.red)
                Text("Error")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
        }
    }
}

struct KeyValueRow: View {
    let pair: KeyValuePair
    let displayValue: String
    let onEdit: () -> Void
    let onDelete: () -> Void
    
    var body: some View {
        HStack {
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(pair.key)
                        .font(.headline)
                    
                    if pair.isSensitive {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                
                Text(displayValue)
                    .font(.subheadline)
                    .foregroundColor(.secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            HStack(spacing: 8) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                }
                .buttonStyle(.borderless)
                
                Button(action: onDelete) {
                    Image(systemName: "trash")
                }
                .buttonStyle(.borderless)
                .foregroundColor(.red)
            }
        }
        .padding(.vertical, 4)
    }
}

struct HotkeyRecorderView: View {
    @Binding var config: HotkeyConfig
    @Binding var isRecording: Bool
    let onRecord: (UInt32, UInt32) -> Void
    let onStartRecording: () -> Void
    let onCancelRecording: () -> Void
    
    var body: some View {
        HStack {
            Text("Current Hotkey:")
            
            if isRecording {
                HStack {
                    ProgressView()
                        .scaleEffect(0.7)
                    Text("Press any key combination...")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color.accentColor.opacity(0.1))
                .cornerRadius(6)
                .overlay(
                    HotkeyRecorderOverlay(
                        isRecording: $isRecording,
                        onRecord: onRecord,
                        onCancel: onCancelRecording
                    )
                )
            } else {
                Button(config.displayString) {
                    onStartRecording()
                }
                .frame(maxWidth: .infinity, alignment: .leading)
                .padding(8)
                .background(Color(NSColor.controlBackgroundColor))
                .cornerRadius(6)
            }
        }
    }
}

struct HotkeyRecorderOverlay: NSViewRepresentable {
    @Binding var isRecording: Bool
    let onRecord: (UInt32, UInt32) -> Void
    let onCancel: () -> Void
    
    func makeNSView(context: Context) -> NSView {
        let view = HotkeyRecorderNSView()
        view.onKeyPress = { keyCode, modifierFlags in
            onRecord(keyCode, modifierFlags)
        }
        view.onEscape = {
            onCancel()
        }
        return view
    }
    
    func updateNSView(_ nsView: NSView, context: Context) {
        if isRecording {
            nsView.window?.makeFirstResponder(nsView)
        }
    }
}

class HotkeyRecorderNSView: NSView {
    var onKeyPress: ((UInt32, UInt32) -> Void)?
    var onEscape: (() -> Void)?
    
    override var acceptsFirstResponder: Bool { true }
    
    override func keyDown(with event: NSEvent) {
        if event.keyCode == 53 { // Escape key
            onEscape?()
            return
        }
        
        let modifierFlags = event.modifierFlags
        var carbonModifiers: UInt32 = 0
        
        if modifierFlags.contains(.command) {
            carbonModifiers |= UInt32(cmdKey)
        }
        if modifierFlags.contains(.shift) {
            carbonModifiers |= UInt32(shiftKey)
        }
        if modifierFlags.contains(.option) {
            carbonModifiers |= UInt32(optionKey)
        }
        if modifierFlags.contains(.control) {
            carbonModifiers |= UInt32(controlKey)
        }
        
        // Require at least one modifier
        if carbonModifiers != 0 {
            onKeyPress?(UInt32(event.keyCode), carbonModifiers)
        }
    }
}

struct AddEditPairSheet: View {
    enum Mode {
        case add
        case edit(KeyValuePair)
        
        var title: String {
            switch self {
            case .add: return "Add New Pair"
            case .edit: return "Edit Pair"
            }
        }
    }
    
    let mode: Mode
    let onSave: (String, String, Bool, Bool) -> Void
    let onCancel: () -> Void
    
    @State private var key: String
    @State private var value: String
    @State private var isSensitive: Bool
    @State private var isCommand: Bool
    
    init(mode: Mode, onSave: @escaping (String, String, Bool, Bool) -> Void, onCancel: @escaping () -> Void) {
        self.mode = mode
        self.onSave = onSave
        self.onCancel = onCancel
        
        switch mode {
        case .add:
            _key = State(initialValue: "")
            _value = State(initialValue: "")
            _isSensitive = State(initialValue: false)
            _isCommand = State(initialValue: false)
        case .edit(let pair):
            _key = State(initialValue: pair.key)
            _isSensitive = State(initialValue: pair.isSensitive)
            _isCommand = State(initialValue: pair.isCommand)
            
            // Decrypt value if sensitive for editing
            if pair.isSensitive {
                let decrypted = try? EncryptionService.shared.decrypt(pair.value)
                _value = State(initialValue: decrypted ?? "")
            } else {
                _value = State(initialValue: pair.value)
            }
        }
    }
    
    var body: some View {
        VStack(spacing: 20) {
            Text(mode.title)
                .font(.title2)
                .fontWeight(.bold)
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Key:")
                    .font(.headline)
                TextField("e.g., email, phone, address", text: $key)
                    .textFieldStyle(.roundedBorder)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Text("Value:")
                    .font(.headline)
                TextEditor(text: $value)
                    .font(.body)
                    .frame(minHeight: 100)
                    .border(Color.gray.opacity(0.3), width: 1)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $isCommand) {
                    HStack(spacing: 4) {
                        Image(systemName: "terminal.fill")
                            .font(.caption)
                            .foregroundColor(isCommand ? .green : .secondary)
                        Text("Command")
                        Text("(executable)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
                
                Text("Enable this for terminal commands. When selected, the command will be executed in a new terminal window instead of copied to clipboard.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            VStack(alignment: .leading, spacing: 8) {
                Toggle(isOn: $isSensitive) {
                    HStack(spacing: 4) {
                        Image(systemName: "lock.fill")
                            .font(.caption)
                            .foregroundColor(isSensitive ? .accentColor : .secondary)
                        Text("Sensitive Value")
                        Text("(encrypted)")
                            .font(.caption)
                            .foregroundColor(.secondary)
                    }
                }
                .toggleStyle(.switch)
                
                Text("Enable this for passwords, API keys, or other sensitive data. Values will be encrypted and displayed as •••••.")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            
            HStack {
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)
                
                Spacer()
                
                Button("Save") {
                    onSave(key, value, isSensitive, isCommand)
                }
                .keyboardShortcut(.defaultAction)
                .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                         value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
        }
        .padding()
        .frame(width: 400)
    }
}

struct ImportConflictSheet: View {
    @Binding var conflicts: [ImportConflict]
    let onApply: () -> Void
    let onCancel: () -> Void
    let getMaskedValue: (String, Bool) -> String

    var body: some View {
        VStack(spacing: 20) {
            Text("Resolve Import Conflicts")
                .font(.title2)
                .fontWeight(.bold)

            Text("The following keys already exist with different values. Choose how to handle each conflict:")
                .font(.subheadline)
                .foregroundColor(.secondary)
                .multilineTextAlignment(.center)

            ScrollView {
                VStack(spacing: 16) {
                    ForEach($conflicts) { $conflict in
                        ConflictRow(
                            conflict: $conflict,
                            getMaskedValue: getMaskedValue
                        )
                    }
                }
                .padding(.horizontal)
            }
            .frame(maxHeight: 300)

            HStack {
                Button("Cancel Import", action: onCancel)
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Apply Selected Actions") {
                    onApply()
                }
                .keyboardShortcut(.defaultAction)
            }
        }
        .padding()
        .frame(width: 550, height: 450)
    }
}

struct ConflictRow: View {
    @Binding var conflict: ImportConflict
    let getMaskedValue: (String, Bool) -> String

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(conflict.importedPair.key)
                    .font(.headline)

                if conflict.existingPair.isSensitive || conflict.importedPair.isSensitive {
                    Image(systemName: "lock.fill")
                        .font(.caption)
                        .foregroundColor(.secondary)
                }
            }

            HStack(alignment: .top, spacing: 16) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("Existing:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(getMaskedValue(conflict.existingPair.value, conflict.existingPair.isSensitive))
                        .font(.subheadline)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)

                VStack(alignment: .leading, spacing: 4) {
                    Text("Imported:")
                        .font(.caption)
                        .foregroundColor(.secondary)
                    Text(getMaskedValue(conflict.importedPair.value, conflict.importedPair.isSensitive))
                        .font(.subheadline)
                        .lineLimit(2)
                }
                .frame(maxWidth: .infinity, alignment: .leading)
            }

            Picker("Resolution:", selection: $conflict.resolution) {
                Text("Keep Existing").tag(ImportConflict.ConflictResolution.keepExisting)
                Text("Overwrite with Imported").tag(ImportConflict.ConflictResolution.overwriteWithImported)
                Text("Keep Both (rename imported)").tag(ImportConflict.ConflictResolution.keepBoth)
            }
            .pickerStyle(.segmented)
        }
        .padding()
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(8)
    }
}
