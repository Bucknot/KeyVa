import XCTest
import Combine
@testable import KeyVa

final class SearchViewModelTests: XCTestCase {
    
    var viewModel: SearchViewModel!
    
    @MainActor
    override func setUp() async throws {
        try await super.setUp()
        viewModel = SearchViewModel()
    }
    
    @MainActor
    override func tearDown() async throws {
        viewModel = nil
        try await super.tearDown()
    }
    
    @MainActor
    func testEmpty() {
        XCTAssertTrue(true)
    }
    
    @MainActor
    func testInitialization() {
        XCTAssertEqual(viewModel.searchText, "")
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    @MainActor
    func testReset() {
        viewModel.searchText = "test"
        viewModel.selectedIndex = 5
        
        viewModel.reset()
        
        XCTAssertEqual(viewModel.searchText, "")
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    @MainActor
    func testMoveSelectionUp() {
        // Setup filtered pairs
        CloudKitService.shared.pairs = [
            KeyValuePair(key: "one", value: "1"),
            KeyValuePair(key: "two", value: "2"),
            KeyValuePair(key: "three", value: "3"),
        ]
        viewModel.reset()
        
        viewModel.selectedIndex = 2
        viewModel.moveSelectionUp()
        
        XCTAssertEqual(viewModel.selectedIndex, 1)
    }
    
    @MainActor
    func testMoveSelectionUpAtTop() {
        // Setup filtered pairs for wrapping behavior
        CloudKitService.shared.pairs = [
            KeyValuePair(key: "one", value: "1"),
            KeyValuePair(key: "two", value: "2"),
            KeyValuePair(key: "three", value: "3"),
        ]
        viewModel.reset()

        viewModel.selectedIndex = 0
        viewModel.moveSelectionUp()

        // Should wrap to bottom (index 2)
        XCTAssertEqual(viewModel.selectedIndex, 2)
    }
    
    @MainActor
    func testMoveSelectionDown() {
        // Setup filtered pairs
        CloudKitService.shared.pairs = [
            KeyValuePair(key: "one", value: "1"),
            KeyValuePair(key: "two", value: "2"),
            KeyValuePair(key: "three", value: "3"),
        ]
        viewModel.reset()
        
        viewModel.selectedIndex = 0
        viewModel.moveSelectionDown()
        
        XCTAssertEqual(viewModel.selectedIndex, 1)
    }
    
    @MainActor
    func testMoveSelectionDownAtBottom() {
        // Setup filtered pairs
        CloudKitService.shared.pairs = [
            KeyValuePair(key: "one", value: "1"),
            KeyValuePair(key: "two", value: "2"),
        ]
        viewModel.reset()

        viewModel.selectedIndex = 1
        viewModel.moveSelectionDown()

        // Should wrap to top (index 0)
        XCTAssertEqual(viewModel.selectedIndex, 0)
    }
    
    @MainActor
    func testSelectCurrent() async throws {
        // Setup filtered pairs
        CloudKitService.shared.pairs = [
            KeyValuePair(key: "test", value: "test value"),
        ]
        viewModel.reset()
        
        // Set up expectation for close callback
        let expectation = XCTestExpectation(description: "Close called")
        viewModel.onClose = { expectation.fulfill() }
        
        viewModel.selectedIndex = 0
        viewModel.selectCurrent()
        
        // Wait for the async close callback
        await fulfillment(of: [expectation], timeout: 1.0)
        
        // Verify clipboard content
        let clipboardContent = ClipboardService.shared.getCurrentContent()
        XCTAssertEqual(clipboardContent, "test value")
    }
    
    @MainActor
    func testSelectPair() async throws {
        let pair = KeyValuePair(key: "test", value: "test value")
        
        // Set up expectation for close callback
        let expectation = XCTestExpectation(description: "Close called")
        viewModel.onClose = { expectation.fulfill() }
        
        viewModel.selectPair(pair)
        
        // Wait for the async close callback
        await fulfillment(of: [expectation], timeout: 1.0)
        
        // Verify clipboard content
        let clipboardContent = ClipboardService.shared.getCurrentContent()
        XCTAssertEqual(clipboardContent, "test value")
    }
    
    @MainActor
    func testCommandWithInputPrompt() {
        let pair = KeyValuePair(key: "test command", value: "echo {{{input}}}", isSensitive: false, isCommand: true, acceptsInput: true)
        
        viewModel.selectPair(pair)
        
        XCTAssertEqual(viewModel.pendingInputCommand?.key, "test command")
        XCTAssertEqual(viewModel.commandInputText, "")
    }
    
//    @MainActor
//    func testExecuteCommandWithInput_ReplacesToken() async throws {
//        let pair = KeyValuePair(key: "test command", value: "echo {{{input}}}", isSensitive: false, isCommand: true, acceptsInput: true)
//        
//        viewModel.pendingInputCommand = pair
//        viewModel.commandInputText = "hello world"
//        
//        let expectation = XCTestExpectation(description: "Close called")
//        viewModel.onClose = { expectation.fulfill() }
//        
//        TerminalService.shared.setConfirmBeforeExecuting(false)
//        TerminalService.shared.isTestingMode = true
//        TerminalService.shared.lastExecutedCommand = nil
//        
//        viewModel.executeCommandWithInput()
//        
//        XCTAssertNil(viewModel.pendingInputCommand)
//        XCTAssertEqual(viewModel.commandInputText, "")
//        XCTAssertEqual(TerminalService.shared.lastExecutedCommand, "echo hello world")
//        
//        // Wait for the async close callback
//        await fulfillment(of: [expectation], timeout: 1.0)
//    }
//    
//    @MainActor
//    func testExecuteCommandWithInput_AppendsToken() async throws {
//        let pair = KeyValuePair(key: "test command", value: "echo", isSensitive: false, isCommand: true, acceptsInput: true)
//        
//        viewModel.pendingInputCommand = pair
//        viewModel.commandInputText = "hello world"
//        
//        let expectation = XCTestExpectation(description: "Close called")
//        viewModel.onClose = { expectation.fulfill() }
//        
//        TerminalService.shared.setConfirmBeforeExecuting(false)
//        TerminalService.shared.isTestingMode = true
//        TerminalService.shared.lastExecutedCommand = nil
//        
//        viewModel.executeCommandWithInput()
//        
//        XCTAssertNil(viewModel.pendingInputCommand)
//        XCTAssertEqual(viewModel.commandInputText, "")
//        XCTAssertEqual(TerminalService.shared.lastExecutedCommand, "echo hello world")
//        
//        // Wait for the async close callback
//        await fulfillment(of: [expectation], timeout: 1.0)
//    }
    
    @MainActor
    func testCancelCommandInput() {
        let pair = KeyValuePair(key: "test command", value: "echo {{{input}}}", isSensitive: false, isCommand: true, acceptsInput: true)
        
        viewModel.pendingInputCommand = pair
        viewModel.commandInputText = "hello world"
        
        viewModel.cancelCommandInput()
        
        XCTAssertNil(viewModel.pendingInputCommand)
        XCTAssertEqual(viewModel.commandInputText, "")
    }
}
