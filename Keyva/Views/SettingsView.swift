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
            headerView

            // Scrollable content area
            ScrollView {
                VStack(spacing: 16) {
                    // Settings cards in a horizontal layout
                    HStack(alignment: .top, spacing: 16) {
                        // Left column: Preferences
                        SettingsCard(title: "Preferences", icon: "gearshape") {
                            VStack(alignment: .leading, spacing: 12) {
                                Toggle("Launch at Login", isOn: Binding(
                                    get: { viewModel.launchAtLogin },
                                    set: { _ in viewModel.toggleLaunchAtLogin() }
                                ))
                                .toggleStyle(.switch)

                                Toggle("Confirm Before Commands", isOn: Binding(
                                    get: { viewModel.confirmBeforeExecutingCommands },
                                    set: { _ in viewModel.toggleConfirmBeforeExecutingCommands() }
                                ))
                                .toggleStyle(.switch)

                                Toggle("Copy Animation", isOn: Binding(
                                    get: { viewModel.copyAnimationEnabled },
                                    set: { _ in viewModel.toggleCopyAnimation() }
                                ))
                                .toggleStyle(.switch)
                                
                                Divider()
                                    .padding(.vertical, 2)
                                
                                VStack(alignment: .leading, spacing: 4) {
                                    Text("Terminal App")
                                        .font(.system(size: 12, weight: .medium))
                                        .foregroundColor(.secondary)
                                    Picker("", selection: Binding(
                                        get: { viewModel.preferredTerminal },
                                        set: { viewModel.savePreferredTerminal($0) }
                                    )) {
                                        ForEach(viewModel.availableTerminals) { app in
                                            Text(app.displayName).tag(app)
                                        }
                                    }
                                    .labelsHidden()
                                    .pickerStyle(.menu)
                                    .controlSize(.small)
                                }
                            }
                        }

                        // Right column: Hotkey & Data Management
                        VStack(spacing: 16) {
                            SettingsCard(title: "Global Hotkey", icon: "keyboard") {
                                HotkeyRecorderView(
                                    config: $viewModel.hotkeyConfig,
                                    isRecording: $viewModel.isRecordingHotkey,
                                    onRecord: viewModel.recordHotkey,
                                    onStartRecording: viewModel.startRecordingHotkey,
                                    onCancelRecording: viewModel.cancelRecording
                                )
                            }

                            SettingsCard(title: "Data", icon: "externaldrive") {
                                HStack(spacing: 8) {
                                    Button(action: viewModel.initiateExport) {
                                        Label("Export", systemImage: "square.and.arrow.up")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.pairs.isEmpty || viewModel.isExporting)

                                    Button(action: viewModel.initiateImport) {
                                        Label("Import", systemImage: "square.and.arrow.down")
                                            .frame(maxWidth: .infinity)
                                    }
                                    .buttonStyle(.bordered)
                                    .disabled(viewModel.isImporting)
                                }
                            }
                        }
                    }
                    .padding(.horizontal, 20)
                    .padding(.top, 16)

                    // Key-Value Pairs Section
                    keyValuePairsSection
                        .padding(.horizontal, 20)
                        .padding(.bottom, 20)
                }
            }
        }
        .background(Color(NSColor.windowBackgroundColor))
        .frame(minWidth: 650, minHeight: 550)
        .sheet(isPresented: $showingAddSheet) {
            AddEditPairSheet(mode: .add, onSave: { key, value, isSensitive, isCommand, acceptsInput in
                viewModel.addPair(key: key, value: value, isSensitive: isSensitive, isCommand: isCommand, acceptsInput: acceptsInput)
                showingAddSheet = false
            }, onCancel: {
                showingAddSheet = false
            })
        }
        .sheet(item: $editingPair) { pair in
            AddEditPairSheet(mode: .edit(pair), onSave: { key, value, isSensitive, isCommand, acceptsInput in
                viewModel.updatePair(pair, key: key, value: value, isSensitive: isSensitive, isCommand: isCommand, acceptsInput: acceptsInput)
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
    
    // MARK: - Header View
    private var headerView: some View {
        HStack(spacing: 12) {
            Text("KeyVa Settings")
                .font(.title2)
                .fontWeight(.semibold)

            Spacer()

            syncStatusView

            Button(action: viewModel.refreshData) {
                Image(systemName: "arrow.clockwise")
                    .font(.system(size: 14, weight: .medium))
            }
            .buttonStyle(.borderless)
            .help("Refresh data")
        }
        .padding(.horizontal, 20)
        .padding(.vertical, 16)
        .background(Color(NSColor.windowBackgroundColor))
    }

    // MARK: - Sync Status View
    @ViewBuilder
    private var syncStatusView: some View {
        switch viewModel.syncStatus {
        case .idle:
            EmptyView()
        case .syncing:
            HStack(spacing: 6) {
                ProgressView()
                    .scaleEffect(0.6)
                    .controlSize(.small)
                Text("Syncing")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.accentColor.opacity(0.1))
            .cornerRadius(12)
        case .success:
            HStack(spacing: 4) {
                Image(systemName: "checkmark.circle.fill")
                    .font(.caption)
                    .foregroundColor(.green)
                Text("Synced")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.green.opacity(0.1))
            .cornerRadius(12)
        case .error:
            HStack(spacing: 4) {
                Image(systemName: "exclamationmark.triangle.fill")
                    .font(.caption)
                    .foregroundColor(.orange)
                Text("Error")
                    .font(.caption)
                    .foregroundColor(.secondary)
            }
            .padding(.horizontal, 10)
            .padding(.vertical, 4)
            .background(Color.orange.opacity(0.1))
            .cornerRadius(12)
        }
    }

    // MARK: - Key-Value Pairs Section
    private var keyValuePairsSection: some View {
        VStack(alignment: .leading, spacing: 0) {
            // Section header
            HStack {
                HStack(spacing: 6) {
                    Image(systemName: "list.bullet.rectangle")
                        .font(.system(size: 12, weight: .medium))
                        .foregroundColor(.secondary)
                    Text("Key-Value Pairs")
                        .font(.headline)
                        .fontWeight(.semibold)
                }

                Spacer()

                Text("\(viewModel.pairs.count) items")
                    .font(.caption)
                    .foregroundColor(.secondary)

                Button(action: { showingAddSheet = true }) {
                    Label("Add", systemImage: "plus")
                        .font(.system(size: 12, weight: .medium))
                }
                .buttonStyle(.borderedProminent)
                .controlSize(.small)
            }
            .padding(.horizontal, 16)
            .padding(.vertical, 12)
            .background(Color(NSColor.controlBackgroundColor))

            // Search bar
            HStack(spacing: 8) {
                Image(systemName: "magnifyingglass")
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                TextField("Filter pairs...", text: $viewModel.filterQuery)
                    .textFieldStyle(.plain)
                    .font(.system(size: 13))
                if !viewModel.filterQuery.isEmpty {
                    Button(action: { viewModel.filterQuery = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(.horizontal, 12)
            .padding(.vertical, 8)
            .background(Color(NSColor.textBackgroundColor).opacity(0.5))

            Divider()

            // Content
            if viewModel.pairs.isEmpty {
                emptyStateView(
                    icon: "tray",
                    title: "No key-value pairs yet",
                    subtitle: "Click 'Add' to create your first pair"
                )
            } else if viewModel.filteredPairs.isEmpty {
                emptyStateView(
                    icon: "magnifyingglass",
                    title: "No matching pairs",
                    subtitle: "Try a different search term"
                )
            } else {
                LazyVStack(spacing: 0) {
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

                        if pair.id != viewModel.filteredPairs.last?.id {
                            Divider()
                                .padding(.leading, 16)
                        }
                    }
                }
            }
        }
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(NSColor.separatorColor).opacity(0.5), lineWidth: 1)
        )
    }

    // MARK: - Empty State View
    private func emptyStateView(icon: String, title: String, subtitle: String) -> some View {
        VStack(spacing: 8) {
            Image(systemName: icon)
                .font(.system(size: 32))
                .foregroundColor(.secondary.opacity(0.6))
            Text(title)
                .font(.subheadline)
                .foregroundColor(.secondary)
            Text(subtitle)
                .font(.caption)
                .foregroundColor(.secondary.opacity(0.8))
        }
        .frame(maxWidth: .infinity)
        .frame(height: 150)
    }
}

// MARK: - Settings Card Component
struct SettingsCard<Content: View>: View {
    let title: String
    let icon: String
    @ViewBuilder let content: Content

    var body: some View {
        VStack(alignment: .leading, spacing: 12) {
            HStack(spacing: 6) {
                Image(systemName: icon)
                    .font(.system(size: 12, weight: .medium))
                    .foregroundColor(.secondary)
                Text(title)
                    .font(.subheadline)
                    .fontWeight(.semibold)
            }

            content
        }
        .padding(16)
        .frame(maxWidth: .infinity, alignment: .leading)
        .background(Color(NSColor.controlBackgroundColor))
        .cornerRadius(10)
        .overlay(
            RoundedRectangle(cornerRadius: 10)
                .stroke(Color(NSColor.separatorColor).opacity(0.5), lineWidth: 1)
        )
    }
}

struct KeyValueRow: View {
    let pair: KeyValuePair
    let displayValue: String
    let onEdit: () -> Void
    let onDelete: () -> Void

    @State private var isHovering = false

    var body: some View {
        HStack(spacing: 12) {
            // Key and value
            VStack(alignment: .leading, spacing: 3) {
                HStack(spacing: 6) {
                    Text(pair.key)
                        .font(.system(size: 13, weight: .medium))
                        .lineLimit(1)

                    if pair.isSensitive {
                        Image(systemName: "lock.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.orange.opacity(0.8))
                    }

                    if pair.isCommand {
                        Image(systemName: "terminal.fill")
                            .font(.system(size: 9))
                            .foregroundColor(.green.opacity(0.8))
                    }
                }

                Text(displayValue)
                    .font(.system(size: 12))
                    .foregroundColor(.secondary)
                    .lineLimit(1)
            }

            Spacer()

            // Action buttons
            HStack(spacing: 4) {
                Button(action: onEdit) {
                    Image(systemName: "pencil")
                        .font(.system(size: 11))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .contentShape(Rectangle())
                .opacity(isHovering ? 1 : 0.5)

                Button(action: onDelete) {
                    Image(systemName: "trash")
                        .font(.system(size: 11))
                        .frame(width: 24, height: 24)
                }
                .buttonStyle(.borderless)
                .foregroundColor(.red.opacity(0.8))
                .contentShape(Rectangle())
                .opacity(isHovering ? 1 : 0.5)
            }
        }
        .padding(.horizontal, 16)
        .padding(.vertical, 10)
        .background(isHovering ? Color(NSColor.controlBackgroundColor).opacity(0.5) : Color.clear)
        .onHover { hovering in
            withAnimation(.easeInOut(duration: 0.15)) {
                isHovering = hovering
            }
        }
    }
}

struct HotkeyRecorderView: View {
    @Binding var config: HotkeyConfig
    @Binding var isRecording: Bool
    let onRecord: (UInt32, UInt32) -> Void
    let onStartRecording: () -> Void
    let onCancelRecording: () -> Void

    var body: some View {
        VStack(alignment: .leading, spacing: 8) {
            if isRecording {
                ZStack {
                    HStack(spacing: 8) {
                        ProgressView()
                            .scaleEffect(0.6)
                            .controlSize(.small)
                        Text("Press any key combination...")
                            .font(.system(size: 12))
                            .foregroundColor(.secondary)

                        Spacer()

                        Button("Cancel") {
                            onCancelRecording()
                        }
                        .buttonStyle(.borderless)
                        .font(.system(size: 11))
                        .foregroundColor(.secondary)
                    }
                    .padding(10)
                    .background(Color.accentColor.opacity(0.08))
                    .cornerRadius(8)
                    .overlay(
                        RoundedRectangle(cornerRadius: 8)
                            .stroke(Color.accentColor.opacity(0.3), lineWidth: 1)
                    )

                    // Invisible overlay that captures keyboard input
                    HotkeyRecorderOverlay(
                        isRecording: $isRecording,
                        onRecord: onRecord,
                        onCancel: onCancelRecording
                    )
                    .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            } else {
                HStack(spacing: 10) {
                    Text(config.displayString)
                        .font(.system(size: 13, weight: .medium, design: .monospaced))
                        .padding(.horizontal, 10)
                        .padding(.vertical, 6)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)

                    Button("Change") {
                        onStartRecording()
                    }
                    .buttonStyle(.bordered)
                    .controlSize(.small)
                }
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
    let onSave: (String, String, Bool, Bool, Bool) -> Void
    let onCancel: () -> Void
    
    @State private var key: String
    @State private var value: String
    @State private var isSensitive: Bool
    @State private var isCommand: Bool
    @State private var acceptsInput: Bool
    
    init(mode: Mode, onSave: @escaping (String, String, Bool, Bool, Bool) -> Void, onCancel: @escaping () -> Void) {
        self.mode = mode
        self.onSave = onSave
        self.onCancel = onCancel
        
        switch mode {
        case .add:
            _key = State(initialValue: "")
            _value = State(initialValue: "")
            _isSensitive = State(initialValue: false)
            _isCommand = State(initialValue: false)
            _acceptsInput = State(initialValue: false)
        case .edit(let pair):
            _key = State(initialValue: pair.key)
            _isSensitive = State(initialValue: pair.isSensitive)
            _isCommand = State(initialValue: pair.isCommand)
            _acceptsInput = State(initialValue: pair.acceptsInput)
            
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
        VStack(spacing: 0) {
            // Header
            VStack(spacing: 4) {
                Text(mode.title)
                    .font(.title3)
                    .fontWeight(.semibold)
            }
            .padding(.top, 20)
            .padding(.bottom, 16)

            // Form content
            VStack(spacing: 16) {
                // Key field
                VStack(alignment: .leading, spacing: 6) {
                    Text("Key")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    TextField("e.g., email, phone, address", text: $key)
                        .textFieldStyle(.roundedBorder)
                }

                // Value field
                VStack(alignment: .leading, spacing: 6) {
                    Text("Value")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)
                    TextEditor(text: $value)
                        .font(.system(size: 13))
                        .frame(minHeight: 80)
                        .padding(4)
                        .background(Color(NSColor.textBackgroundColor))
                        .cornerRadius(6)
                        .overlay(
                            RoundedRectangle(cornerRadius: 6)
                                .stroke(Color(NSColor.separatorColor), lineWidth: 1)
                        )
                }

                // Options section
                VStack(alignment: .leading, spacing: 12) {
                    Text("Options")
                        .font(.subheadline)
                        .fontWeight(.medium)
                        .foregroundColor(.secondary)

                    // Command toggle
                    VStack(spacing: 8) {
                        HStack {
                            Toggle(isOn: $isCommand) {
                                HStack(spacing: 6) {
                                    Image(systemName: "terminal.fill")
                                        .font(.system(size: 11))
                                        .foregroundColor(isCommand ? .green : .secondary)
                                        .frame(width: 16)
                                    VStack(alignment: .leading, spacing: 1) {
                                        Text("Command")
                                            .font(.system(size: 13))
                                        Text("Opens a new Terminal window and runs this value as a shell command")
                                            .font(.system(size: 11))
                                            .foregroundColor(.secondary)
                                            .fixedSize(horizontal: false, vertical: true)
                                    }
                                }
                            }
                            .toggleStyle(.switch)
                            .controlSize(.small)
                        }
                        
                        if isCommand {
                            Divider()
                                .padding(.horizontal, 4)
                            
                            HStack {
                                Toggle(isOn: $acceptsInput) {
                                    HStack(spacing: 6) {
                                        Image(systemName: "keyboard")
                                            .font(.system(size: 11))
                                            .foregroundColor(acceptsInput ? .blue : .secondary)
                                            .frame(width: 16)
                                        VStack(alignment: .leading, spacing: 1) {
                                            Text("Accepts Input")
                                                .font(.system(size: 13))
                                            Text("Prompts for input before executing. Use {{{input}}} in the value above.")
                                                .font(.system(size: 11))
                                                .foregroundColor(.secondary)
                                                .fixedSize(horizontal: false, vertical: true)
                                        }
                                    }
                                }
                                .toggleStyle(.switch)
                                .controlSize(.small)
                            }
                            .padding(.leading, 8)
                        }
                    }
                    .padding(10)
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    .cornerRadius(8)

                    // Sensitive toggle
                    HStack {
                        Toggle(isOn: $isSensitive) {
                            HStack(spacing: 6) {
                                Image(systemName: "lock.fill")
                                    .font(.system(size: 11))
                                    .foregroundColor(isSensitive ? .orange : .secondary)
                                    .frame(width: 16)
                                VStack(alignment: .leading, spacing: 1) {
                                    Text("Sensitive")
                                        .font(.system(size: 13))
                                    Text("Securely stored with encryption, value hidden until used")
                                        .font(.system(size: 11))
                                        .foregroundColor(.secondary)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                            }
                        }
                        .toggleStyle(.switch)
                        .controlSize(.small)
                    }
                    .padding(10)
                    .background(Color(NSColor.controlBackgroundColor).opacity(0.5))
                    .cornerRadius(8)
                }
            }
            .padding(.horizontal, 20)

            Spacer()

            // Footer buttons
            HStack {
                Button("Cancel", action: onCancel)
                    .keyboardShortcut(.cancelAction)

                Spacer()

                Button("Save") {
                    onSave(key, value, isSensitive, isCommand, acceptsInput)
                }
                .keyboardShortcut(.defaultAction)
                .buttonStyle(.borderedProminent)
                .disabled(key.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty ||
                         value.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
            }
            .padding(20)
            .background(Color(NSColor.windowBackgroundColor))
        }
        .frame(width: 420, height: isCommand ? 520 : 480)
        .background(Color(NSColor.windowBackgroundColor))
        .animation(.easeInOut(duration: 0.2), value: isCommand)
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
