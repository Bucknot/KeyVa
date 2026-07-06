import AppKit
import SwiftUI

// Custom text view that intercepts arrow keys
class NavigableTextView: NSTextView {
    override func doCommand(by selector: Selector) {
        // Intercept navigation commands and forward to window
        switch selector {
        case #selector(NSResponder.moveUp(_:)),           // Up arrow
             #selector(NSResponder.moveDown(_:)),         // Down arrow
             #selector(NSResponder.insertNewline(_:)),    // Enter/Return
             #selector(NSResponder.cancelOperation(_:)):  // Escape
            if let event = NSApp.currentEvent {
                self.window?.keyDown(with: event)
            }
            return  // Don't call super - we handled it
        default:
            super.doCommand(by: selector)
        }
    }
    
    override func keyDown(with event: NSEvent) {
        // Also catch at keyDown level as backup
        switch event.keyCode {
        case 126, 125, 36, 76, 53: // Up, Down, Enter, Return, Escape
            self.window?.keyDown(with: event)
            return
        default:
            super.keyDown(with: event)
        }
    }
}

// Custom NSPanel that can become key window to accept keyboard input and provides custom field editor
class KeyablePanel: NSPanel {
    var escapeHandler: (() -> Void)?
    private var customFieldEditor: NavigableTextView?
    
    override var canBecomeKey: Bool {
        return true
    }
    
    override var canBecomeMain: Bool {
        return true
    }
    
    override func cancelOperation(_ sender: Any?) {
        // Called when Escape is pressed
        escapeHandler?()
    }
    
    override func keyDown(with event: NSEvent) {
        // Handle Escape key at window level
        if event.keyCode == 53 { // Escape
            escapeHandler?()
        } else {
            super.keyDown(with: event)
        }
    }
    
    // Provide custom field editor that intercepts commands
    override func fieldEditor(_ createFlag: Bool, for object: Any?) -> NSText? {
        // Check if this is for a text field that needs navigation
        let objectType = String(describing: type(of: object))
        if objectType.contains("NavigableTextField") {
            if customFieldEditor == nil && createFlag {
                let editor = NavigableTextView()
                editor.isFieldEditor = true
                customFieldEditor = editor
            }
            return customFieldEditor
        }
        return super.fieldEditor(createFlag, for: object)
    }
}

@MainActor
class AppDelegate: NSObject, NSApplicationDelegate, NSWindowDelegate {
    private struct FocusTarget {
        let processIdentifier: pid_t
        let bundleIdentifier: String
    }
    
    private var statusItem: NSStatusItem!
    private var settingsWindow: NSWindow?
    private var searchWindow: NSWindow?
    private var addPairWindow: NSWindow?
    private var eventMonitor: Any?
    private var previousFocusTarget: FocusTarget?
    private var isSearchClosing = false
    
    private let hotkeyService = HotkeyService.shared
    private let cloudKitService = CloudKitService.shared
    
    func applicationDidFinishLaunching(_ notification: Notification) {
        print("🚀 KeyVa starting...")
        
        // Initialize CloudKit
        cloudKitService.initialize()
        
        // Create menu bar item
        print("📍 Setting up menu bar...")
        setupMenuBar()
        
        // Setup hotkey listener
        print("⌨️ Setting up hotkey...")
        setupHotkey()
        
        print("✅ KeyVa initialization complete")
    }
    
    private func setupMenuBar() {
        // Create status item with fixed length
        statusItem = NSStatusBar.system.statusItem(withLength: NSStatusItem.squareLength)
        
        guard let button = statusItem.button else {
            print("❌ Failed to create status bar button")
            // Fallback: show in dock if menu bar fails
            NSApp.setActivationPolicy(.regular)
            return
        }
        
        // Set icon
        if let icon = NSImage(systemSymbolName: "key.fill", accessibilityDescription: "KeyVa") {
            button.image = icon
        } else {
            // Fallback to text if icon fails
            button.title = "KeyVa"
        }
        
        // Create menu
        let menu = NSMenu()
        menu.addItem(NSMenuItem(title: "Search", action: #selector(toggleSearch), keyEquivalent: ""))
        menu.addItem(NSMenuItem(title: "Settings", action: #selector(openSettings), keyEquivalent: ""))
        menu.addItem(NSMenuItem.separator())
        menu.addItem(NSMenuItem(title: "Quit", action: #selector(NSApplication.terminate(_:)), keyEquivalent: "q"))
        
        statusItem.menu = menu
        
        // Make the status item visible
        statusItem.isVisible = true
        
        print("✅ Menu bar icon created successfully")
    }
    
    private func setupHotkey() {
        hotkeyService.onHotkeyPressed = { [weak self] frontmostApp in
            self?.showSearch(preferredFrontmost: frontmostApp)
        }
        hotkeyService.startMonitoring()
    }
    
    @objc private func toggleSearch() {
        showSearch(preferredFrontmost: nil)
    }
    
    private func showSearch(preferredFrontmost: NSRunningApplication?) {
        if searchWindow != nil && searchWindow?.isVisible == true {
            closeSearch()
        } else {
            openSearch(preferredFrontmost: preferredFrontmost)
        }
    }
    
    @objc private func openSettings() {
        if settingsWindow == nil {
            let settingsView = SettingsView()
                .environmentObject(SettingsViewModel())
            
            let hostingController = NSHostingController(rootView: settingsView)
            
            let window = NSWindow(contentViewController: hostingController)
            window.title = "KeyVa Settings"
            window.setContentSize(NSSize(width: 650, height: 550))
            window.styleMask = [.titled, .closable, .miniaturizable, .resizable]
            window.center()
            window.setFrameAutosaveName("Settings")
            window.isReleasedWhenClosed = false
            
            settingsWindow = window
        }
        
        settingsWindow?.makeKeyAndOrderFront(nil)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    @objc private func openAddPair() {
        // Close add pair window if already open
        addPairWindow?.close()
        addPairWindow = nil
        
        let addPairView = AddEditPairSheet(
            mode: .add,
            onSave: { [weak self] key, value, isSensitive, isCommand, acceptsInput in
                // Add the pair directly
                let viewModel = SettingsViewModel()
                viewModel.addPair(key: key, value: value, isSensitive: isSensitive, isCommand: isCommand, acceptsInput: false)
                self?.addPairWindow?.close()
                self?.addPairWindow = nil
            },
            onCancel: { [weak self] in
                self?.addPairWindow?.close()
                self?.addPairWindow = nil
            }
        )
        
        let hostingController = NSHostingController(rootView: addPairView)
        
        let window = NSWindow(contentViewController: hostingController)
        window.title = "Add New Pair"
        window.styleMask = [NSWindow.StyleMask.titled, NSWindow.StyleMask.closable]
        window.level = NSWindow.Level.floating
        window.center()
        window.isReleasedWhenClosed = false
        
        addPairWindow = window
        window.makeKeyAndOrderFront(nil as Any?)
        NSApp.activate(ignoringOtherApps: true)
    }
    
    private func openSearch(preferredFrontmost: NSRunningApplication?) {
        rememberFocusTarget(preferred: preferredFrontmost)
        
        // Close existing search window if any
        closeSearch(restoreFocus: false)
        
        // Create fresh search view and view model
        let searchViewModel = SearchViewModel()
        searchViewModel.onClose = { [weak self] in
            self?.closeSearch()
        }
        searchViewModel.onAddPair = { [weak self] in
            self?.openAddPair()
        }
        searchViewModel.onAnimatedClose = { [weak self] pair, displayValue, rowFrame in
            self?.closeSearchWithCopyAnimation(pair: pair, displayValue: displayValue, rowFrame: rowFrame)
        }
        
        let searchView = SearchView()
            .environmentObject(searchViewModel)
        
        let hostingController = NSHostingController(rootView: searchView)
        
        // Create custom panel that can become key window without activating the app
        let window = KeyablePanel(contentViewController: hostingController)
        window.styleMask = [.borderless, .nonactivatingPanel]
        window.level = .floating
        window.backgroundColor = .clear
        window.isOpaque = false
        window.hasShadow = false // Using SwiftUI shadow instead
        window.collectionBehavior = [.canJoinAllSpaces, .fullScreenAuxiliary]
        window.hidesOnDeactivate = false
        window.isReleasedWhenClosed = false
        window.delegate = self
        
        // Set escape handler at window level
        window.escapeHandler = { [weak self] in
            self?.closeSearch()
        }
        
        // Set size and center
        let size = NSSize(width: 600, height: 400)
        if let screen = NSScreen.main {
            let visibleFrame = screen.visibleFrame
            let x = visibleFrame.midX - size.width / 2
            let y = visibleFrame.midY - size.height / 2
            window.setFrame(NSRect(origin: NSPoint(x: x, y: y), size: size), display: true)
        }
        
        searchWindow = window
        
        // Setup event monitor to intercept keyboard events
        setupEventMonitor(for: searchViewModel)
        
        // Show window; nonactivating panel receives key events without stealing app activation
        window.alphaValue = 0.0
        window.makeKeyAndOrderFront(nil)
        
        NSAnimationContext.runAnimationGroup { context in
            context.duration = 0.15
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().alphaValue = 1.0
        }
    }
    
    private func setupEventMonitor(for viewModel: SearchViewModel) {
        // Remove existing monitor
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        
        // Monitor local key events for the search window
        eventMonitor = NSEvent.addLocalMonitorForEvents(matching: .keyDown) { [weak self, weak viewModel] event in
            guard let self = self else { return event }
            guard let viewModel = viewModel else { return event }
            guard self.searchWindow != nil && self.searchWindow?.isKeyWindow == true else { return event }
            
            // If the command input modal is active, route keys through it
            if viewModel.pendingInputCommand != nil {
                switch event.keyCode {
                case 36, 76: // Enter/Return — execute with input
                    viewModel.executeCommandWithInput()
                    return nil
                case 53: // Escape — cancel the input, don't close the window
                    viewModel.cancelCommandInput()
                    return nil
                default:
                    return event // Let all other keys (typing) reach the text field
                }
            }
            
            switch event.keyCode {
            case 126: // Up Arrow
                viewModel.moveSelectionUp()
                return nil // Consume event
            case 125: // Down Arrow
                viewModel.moveSelectionDown()
                return nil // Consume event
            case 36, 76: // Enter/Return
                // Call the ViewModel's select method which handles both regular pairs and commands
                viewModel.selectCurrent()
                return nil // Consume event
            case 53: // Escape
                // Close window immediately
                self.closeSearch()
                return nil // Consume event
            default:
                return event // Allow other keys to pass through
            }
        }
    }
    
    private func rememberFocusTarget(preferred: NSRunningApplication?) {
        let candidate = preferred ?? NSWorkspace.shared.frontmostApplication
        guard let app = candidate,
              let bundleId = app.bundleIdentifier,
              bundleId != Bundle.main.bundleIdentifier,
              !app.isTerminated else { return }
        
        previousFocusTarget = FocusTarget(
            processIdentifier: app.processIdentifier,
            bundleIdentifier: bundleId
        )
    }
    
    private func closeSearch(restoreFocus: Bool = true, skipFade: Bool = false) {
        if isSearchClosing { return }
        isSearchClosing = true
        
        // Remove event monitor first to stop receiving events
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        
        searchWindow?.delegate = nil
        
        guard let window = searchWindow else {
            isSearchClosing = false
            if restoreFocus {
                restorePreviousAppFocus()
            }
            return
        }
        
        window.resignKey()
        
        let finishClosing = { [weak self] in
            window.orderOut(nil)
            
            DispatchQueue.main.async {
                window.close()
                self?.searchWindow = nil
                self?.isSearchClosing = false
                if restoreFocus {
                    self?.restorePreviousAppFocus()
                }
            }
        }
        
        if skipFade || window.alphaValue <= 0.01 {
            finishClosing()
        } else {
            NSAnimationContext.runAnimationGroup({ context in
                context.duration = 0.17
                context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
                window.animator().alphaValue = 0.0
            }, completionHandler: finishClosing)
        }
    }
    
    private func restorePreviousAppFocus() {
        guard let target = previousFocusTarget else { return }
        restoreFocus(to: target, attempt: 0)
    }
    
    private func restoreFocus(to target: FocusTarget, attempt: Int) {
        NSApp.hide(nil)
        
        guard let app = runningApplication(for: target), !app.isTerminated else {
            previousFocusTarget = nil
            return
        }
        
        app.activate(options: [.activateIgnoringOtherApps, .activateAllWindows])
        
        let restored = {
            guard let frontmost = NSWorkspace.shared.frontmostApplication else { return false }
            return frontmost.processIdentifier == target.processIdentifier
                || frontmost.bundleIdentifier == target.bundleIdentifier
        }()
        
        if restored || attempt >= 2 {
            previousFocusTarget = nil
            return
        }
        
        let delay = 0.05 + (Double(attempt) * 0.05)
        DispatchQueue.main.asyncAfter(deadline: .now() + delay) { [weak self] in
            self?.restoreFocus(to: target, attempt: attempt + 1)
        }
    }
    
    private func runningApplication(for target: FocusTarget) -> NSRunningApplication? {
        if let app = NSRunningApplication(processIdentifier: target.processIdentifier),
           !app.isTerminated {
            return app
        }
        
        return NSRunningApplication
            .runningApplications(withBundleIdentifier: target.bundleIdentifier)
            .first { !$0.isTerminated }
    }
    
    private func closeSearchWithCopyAnimation(pair: KeyValuePair, displayValue: String, rowFrame: CGRect) {
        guard let window = searchWindow else {
            closeSearch()
            return
        }
        
        // Remove event monitor immediately to prevent double-triggers
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
        
        // Prevent windowDidResignKey from interfering during animation
        window.delegate = nil
        
        // Get target: top center of screen (menu bar area)
        guard let screen = NSScreen.main else {
            closeSearch()
            return
        }
        let targetPoint = NSPoint(x: screen.frame.midX, y: screen.frame.maxY - 12)
        
        // Convert SwiftUI frame (origin at top-left, y down) to screen coords (origin at bottom-left, y up)
        let windowFrame = window.frame
        let rowWidth: CGFloat = 560
        let rowDisplayHeight: CGFloat = 70
        
        let rowScreenX: CGFloat
        let rowScreenY: CGFloat
        
        if rowFrame != .zero {
            // Use actual position from GeometryReader
            rowScreenX = windowFrame.origin.x + rowFrame.midX - rowWidth / 2
            rowScreenY = windowFrame.maxY - rowFrame.midY - rowDisplayHeight / 2
        } else {
            // Fallback: center of window
            rowScreenX = windowFrame.midX - rowWidth / 2
            rowScreenY = windowFrame.midY - rowDisplayHeight / 2
        }
        
        // Create SwiftUI row view and render to bitmap for smooth animation
        let rowView = SearchResultRow(pair: pair, displayValue: displayValue, isSelected: true)
            .frame(width: rowWidth, height: rowDisplayHeight)
            .clipShape(RoundedRectangle(cornerRadius: 10))
        
        let renderView = NSHostingView(rootView: AnyView(rowView))
        renderView.frame = NSRect(origin: .zero, size: NSSize(width: rowWidth, height: rowDisplayHeight))
        
        // Snapshot the rendered view for smooth scaling animation
        guard let bitmapRep = renderView.bitmapImageRepForCachingDisplay(in: renderView.bounds) else {
            closeSearch()
            return
        }
        renderView.cacheDisplay(in: renderView.bounds, to: bitmapRep)
        let snapshotImage = NSImage(size: renderView.bounds.size)
        snapshotImage.addRepresentation(bitmapRep)
        
        // Create overlay window for the flying row
        let startFrame = NSRect(x: rowScreenX, y: rowScreenY, width: rowWidth, height: rowDisplayHeight)
        let overlayWindow = NSWindow(
            contentRect: startFrame,
            styleMask: [.borderless],
            backing: .buffered,
            defer: false
        )
        overlayWindow.backgroundColor = .clear
        overlayWindow.isOpaque = false
        overlayWindow.hasShadow = false
        overlayWindow.level = NSWindow.Level(rawValue: NSWindow.Level.floating.rawValue + 1)
        
        let imageView = NSImageView(frame: NSRect(origin: .zero, size: startFrame.size))
        imageView.image = snapshotImage
        imageView.imageScaling = .scaleAxesIndependently
        overlayWindow.contentView = imageView
        overlayWindow.orderFront(nil)
        
        // Target: small, at top center of screen
        let targetSize = NSSize(width: 40, height: 24)
        let targetFrame = NSRect(
            x: targetPoint.x - targetSize.width / 2,
            y: targetPoint.y - targetSize.height / 2,
            width: targetSize.width,
            height: targetSize.height
        )
        
        // Quick fade for the search window
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.17
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            window.animator().alphaValue = 0
        })
        
        // Longer, smoother suck animation for the flying row
        NSAnimationContext.runAnimationGroup({ context in
            context.duration = 0.35
            context.timingFunction = CAMediaTimingFunction(name: .easeInEaseOut)
            overlayWindow.animator().setFrame(targetFrame, display: true)
            overlayWindow.animator().alphaValue = 0
        }, completionHandler: { [weak self] in
            overlayWindow.orderOut(nil)
            self?.closeSearch(skipFade: true)
        })
    }
    
    func applicationWillTerminate(_ notification: Notification) {
        hotkeyService.stopMonitoring()
        
        // Clean up event monitor
        if let monitor = eventMonitor {
            NSEvent.removeMonitor(monitor)
            eventMonitor = nil
        }
    }
    
    // MARK: - NSWindowDelegate
    
    func windowDidResignKey(_ notification: Notification) {
        // Close search window when it loses focus (user clicked outside)
        guard !isSearchClosing else { return }
        if notification.object as? NSWindow === searchWindow {
            closeSearch()
        }
    }
}
