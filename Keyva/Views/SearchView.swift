import SwiftUI
import AppKit

private struct RowFrameKey: PreferenceKey {
    nonisolated(unsafe) static var defaultValue: [Int: CGRect] = [:]
    static func reduce(value: inout [Int: CGRect], nextValue: () -> [Int: CGRect]) {
        value.merge(nextValue(), uniquingKeysWith: { $1 })
    }
}

struct SearchView: View {
    @EnvironmentObject var viewModel: SearchViewModel
    
    var body: some View {
        VStack(spacing: 0) {
            // Search Bar
            HStack {
                Image(systemName: "magnifyingglass")
                    .foregroundColor(.secondary)
                
                SearchTextField(text: $viewModel.searchText)
                    .frame(height: 24)
                
                if !viewModel.searchText.isEmpty {
                    Button(action: { viewModel.searchText = "" }) {
                        Image(systemName: "xmark.circle.fill")
                            .foregroundColor(.secondary)
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding()
            .background(.ultraThinMaterial)
            
            Divider()
            
            // Results List
            if viewModel.filteredPairs.isEmpty {
                VStack(spacing: 12) {
                    Image(systemName: viewModel.searchText.isEmpty ? "key" : "magnifyingglass")
                        .font(.system(size: 48))
                        .foregroundColor(.secondary)
                    Text(viewModel.searchText.isEmpty ? "Type to search" : "No results found")
                        .foregroundColor(.secondary)
                }
                .frame(maxWidth: .infinity, maxHeight: .infinity)
                .padding()
            } else {
                ScrollViewReader { proxy in
                    ScrollView {
                        LazyVStack(spacing: 0) {
                            ForEach(0..<viewModel.filteredPairs.count, id: \.self) { index in
                                let pair = viewModel.filteredPairs[index]
                                SearchResultRow(
                                    pair: pair,
                                    displayValue: viewModel.getDisplayValue(for: pair),
                                    isSelected: index == viewModel.selectedIndex
                                )
                                .id(index)
                                .background(
                                    GeometryReader { geo in
                                        Color.clear
                                            .preference(key: RowFrameKey.self, value: [index: geo.frame(in: .named("searchWindow"))])
                                    }
                                )
                                .onTapGesture {
                                    viewModel.selectPair(pair)
                                }
                                
                                if index < viewModel.filteredPairs.count - 1 {
                                    Divider()
                                }
                            }
                        }
                    }
                    .onChange(of: viewModel.selectedIndex) { newValue in
                        withAnimation(.easeInOut(duration: 0.2)) {
                            proxy.scrollTo(newValue, anchor: .center)
                        }
                    }
                }
            }
            
            Divider()
            
            // Add New Pair Button
            Button(action: { viewModel.openAddPair() }) {
                HStack {
                    Image(systemName: "plus.circle.fill")
                    Text("Add New Pair")
                }
                .frame(maxWidth: .infinity)
                .padding(.vertical, 8)
            }
            .buttonStyle(.plain)
            .foregroundColor(.accentColor)
            .background(.ultraThinMaterial)
        }
        .background(.thinMaterial)
        .cornerRadius(20)
        .shadow(color: Color.black.opacity(0.3), radius: 40, x: 0, y: 20)
        .frame(width: 600, height: 400)
        .coordinateSpace(name: "searchWindow")
        .onPreferenceChange(RowFrameKey.self) { frames in
            viewModel.rowFrames = frames
        }
    }
}

// Custom text field delegate handler for navigation
class NavigableTextFieldDelegate: NSObject, NSTextFieldDelegate {
    weak var actualDelegate: NSTextFieldDelegate?
    
    func controlTextDidChange(_ obj: Notification) {
        actualDelegate?.controlTextDidChange?(obj)
    }
    
    // Intercept arrow keys and Enter before the text field processes them
    func control(_ control: NSControl, textView: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        switch commandSelector {
        case #selector(NSResponder.moveUp(_:)),           // Up arrow
             #selector(NSResponder.moveDown(_:)),         // Down arrow
             #selector(NSResponder.insertNewline(_:)),    // Enter/Return
             #selector(NSResponder.cancelOperation(_:)):  // Escape
            // Pass to window's event handling
            if let window = control.window, let event = NSApp.currentEvent {
                window.keyDown(with: event)
            }
            return true  // Command handled
        default:
            // Check if actual delegate wants to handle
            if let actual = actualDelegate {
                return actual.control?(control, textView: textView, doCommandBy: commandSelector) ?? false
            }
            return false
        }
    }
}

// Custom text field that allows arrow keys and Enter to pass through to window
class NavigableTextField: NSTextField {
    private let navDelegate = NavigableTextFieldDelegate()
    
    func setActualDelegate(_ delegate: NSTextFieldDelegate?) {
        navDelegate.actualDelegate = delegate
        self.delegate = navDelegate
    }
    
    // Provide custom field editor that intercepts commands  
    func textView(_ view: NSTextView, doCommandBy commandSelector: Selector) -> Bool {
        return navDelegate.control(self, textView: view, doCommandBy: commandSelector)
    }
    
    override func performKeyEquivalent(with event: NSEvent) -> Bool {
        // Let arrow keys, Enter, and Escape pass through
        switch event.keyCode {
        case 126, 125, 36, 76, 53: // Up, Down, Enter, Return, Escape
            return false
        default:
            return super.performKeyEquivalent(with: event)
        }
    }
    
    override func keyDown(with event: NSEvent) {
        // Let arrow keys, Enter, and Escape pass through to the event monitor
        switch event.keyCode {
        case 126, 125, 36, 76, 53: // Up, Down, Enter, Return, Escape
            self.window?.keyDown(with: event)
        default:
            super.keyDown(with: event)
        }
    }
}

// Simple TextField - keyboard navigation is handled by event monitor in AppDelegate
struct SearchTextField: NSViewRepresentable {
    @Binding var text: String
    
    func makeNSView(context: Context) -> NSTextField {
        let textField = NavigableTextField()
        textField.setActualDelegate(context.coordinator)
        textField.placeholderAttributedString = NSAttributedString(string: "Search keys...", attributes: [.foregroundColor: NSColor.lightGray, .font: NSFont.systemFont(ofSize: 18)])
        textField.textColor = .white
        textField.isBordered = false
        textField.backgroundColor = .clear
        textField.focusRingType = .none
        textField.font = NSFont.systemFont(ofSize: 18)
        
        // Focus after window is shown - try multiple times to ensure it works
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.05) {
            if let window = textField.window {
                window.makeFirstResponder(textField)
            }
        }
        
        DispatchQueue.main.asyncAfter(deadline: .now() + 0.15) {
            if let window = textField.window, window.firstResponder != textField {
                window.makeFirstResponder(textField)
            }
        }
        
        return textField
    }
    
    func updateNSView(_ nsView: NSTextField, context: Context) {
        if nsView.stringValue != text {
            nsView.stringValue = text
        }
    }
    
    func makeCoordinator() -> Coordinator {
        Coordinator(self)
    }
    
    class Coordinator: NSObject, NSTextFieldDelegate {
        let parent: SearchTextField
        
        init(_ parent: SearchTextField) {
            self.parent = parent
        }
        
        func controlTextDidChange(_ obj: Notification) {
            guard let textField = obj.object as? NSTextField else { return }
            parent.text = textField.stringValue
        }
    }
}

struct SearchResultRow: View {
    let pair: KeyValuePair
    let displayValue: String
    let isSelected: Bool
    
    var body: some View {
        HStack(alignment: .top, spacing: 12) {
            Image(systemName: pair.isCommand ? "terminal.fill" : (pair.isSensitive ? "lock.fill" : "key.fill"))
                .foregroundColor(pair.isCommand ? .green : (isSelected ? .white : .accentColor))
                .font(.title3)
            
            VStack(alignment: .leading, spacing: 4) {
                HStack(spacing: 4) {
                    Text(pair.key)
                        .font(.headline)
                        .foregroundColor(isSelected ? .white : .primary)
                    
                    if pair.isSensitive {
                        Image(systemName: "lock.fill")
                            .font(.caption2)
                            .foregroundColor(isSelected ? .white.opacity(0.7) : .secondary)
                    }
                }
                
                Text(displayValue)
                    .font(.subheadline)
                    .foregroundColor(isSelected ? .white.opacity(0.9) : .secondary)
                    .lineLimit(2)
            }
            
            Spacer()
            
            if isSelected {
                Image(systemName: "return")
                    .foregroundColor(.white.opacity(0.7))
                    .font(.caption)
            }
        }
        .padding()
        .background(
            RoundedRectangle(cornerRadius: 8)
                .fill(isSelected ? Color.accentColor : Color.clear)
        )
        .contentShape(Rectangle())
    }
}
