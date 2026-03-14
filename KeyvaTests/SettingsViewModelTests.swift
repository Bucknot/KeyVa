import XCTest
import Combine
@testable import KeyVa

final class SettingsViewModelTests: XCTestCase {
    
    var viewModel: SettingsViewModel!
    var cancellables: Set<AnyCancellable>!
    
    override func setUp() {
        super.setUp()
        viewModel = MainActor.assumeIsolated { SettingsViewModel() }
        cancellables = Set<AnyCancellable>()
    }
    
    override func tearDown() {
        viewModel = nil
        cancellables = nil
        super.tearDown()
    }
    
    @MainActor
    func testInitialization() {
        XCTAssertNotNil(viewModel.hotkeyConfig)
        XCTAssertFalse(viewModel.isRecordingHotkey)
        XCTAssertFalse(viewModel.showAlert)
        XCTAssertEqual(viewModel.alertMessage, "")
    }
    
    @MainActor
    func testStartRecordingHotkey() {
        viewModel.startRecordingHotkey()
        XCTAssertTrue(viewModel.isRecordingHotkey)
    }
    
    @MainActor
    func testRecordHotkey() {
        viewModel.startRecordingHotkey()
        viewModel.recordHotkey(keyCode: 49, modifierFlags: 256)
        
        XCTAssertFalse(viewModel.isRecordingHotkey)
        XCTAssertEqual(viewModel.hotkeyConfig.keyCode, 49)
        XCTAssertEqual(viewModel.hotkeyConfig.modifierFlags, 256)
    }
    
    @MainActor
    func testCancelRecording() {
        viewModel.startRecordingHotkey()
        viewModel.cancelRecording()
        
        XCTAssertFalse(viewModel.isRecordingHotkey)
    }
    
    @MainActor
    func testValidationEmptyKey() {
        let expectation = expectation(description: "Alert should be shown")
        
        viewModel.$showAlert
            .dropFirst()
            .sink { showAlert in
                if showAlert {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)
        
        viewModel.addPair(key: "", value: "test value", isSensitive: false, isCommand: false, acceptsInput: false)

        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(viewModel.alertMessage.contains("Key"))
    }

    @MainActor
    func testValidationEmptyValue() {
        let expectation = expectation(description: "Alert should be shown")

        viewModel.$showAlert
            .dropFirst()
            .sink { showAlert in
                if showAlert {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)

        viewModel.addPair(key: "test key", value: "", isSensitive: false, isCommand: false, acceptsInput: false)

        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(viewModel.alertMessage.contains("Value"))
    }

    @MainActor
    func testValidationWhitespaceOnly() {
        let expectation = expectation(description: "Alert should be shown")

        viewModel.$showAlert
            .dropFirst()
            .sink { showAlert in
                if showAlert {
                    expectation.fulfill()
                }
            }
            .store(in: &cancellables)

        viewModel.addPair(key: "   ", value: "test", isSensitive: false, isCommand: false, acceptsInput: false)

        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(viewModel.showAlert)
    }

    // MARK: - Filter Tests

    @MainActor
    func testFilterQueryInitiallyEmpty() {
        XCTAssertEqual(viewModel.filterQuery, "")
    }

    @MainActor
    func testFilteredPairsReturnsAllWhenQueryEmpty() {
        // Manually set pairs for testing (bypassing CloudKit)
        let pairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "123-456-7890"),
            KeyValuePair(key: "address", value: "123 Main St")
        ]

        // Use SearchService directly to verify behavior
        let searchService = SearchService.shared
        let filtered = searchService.search("", in: pairs)

        XCTAssertEqual(filtered.count, 3)
    }

    @MainActor
    func testFilteredPairsWithExactMatch() {
        let pairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "123-456-7890"),
            KeyValuePair(key: "address", value: "123 Main St")
        ]

        let searchService = SearchService.shared
        let filtered = searchService.search("email", in: pairs)

        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first?.key, "email")
    }

    @MainActor
    func testFilteredPairsWithPartialMatch() {
        let pairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "123-456-7890"),
            KeyValuePair(key: "emergency_contact", value: "Jane Doe")
        ]

        let searchService = SearchService.shared
        let filtered = searchService.search("em", in: pairs)

        // Should match "email" and "emergency_contact"
        XCTAssertEqual(filtered.count, 2)
        XCTAssertTrue(filtered.contains { $0.key == "email" })
        XCTAssertTrue(filtered.contains { $0.key == "emergency_contact" })
    }

    @MainActor
    func testFilteredPairsWithNoMatch() {
        let pairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "123-456-7890")
        ]

        let searchService = SearchService.shared
        let filtered = searchService.search("xyz", in: pairs)

        XCTAssertEqual(filtered.count, 0)
    }

    @MainActor
    func testFilteredPairsFuzzyMatch() {
        let pairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "123-456-7890")
        ]

        let searchService = SearchService.shared
        let filtered = searchService.search("eml", in: pairs)

        // Should fuzzy match "email"
        XCTAssertEqual(filtered.count, 1)
        XCTAssertEqual(filtered.first?.key, "email")
    }

    @MainActor
    func testFilterQueryCanBeUpdated() {
        viewModel.filterQuery = "test"
        XCTAssertEqual(viewModel.filterQuery, "test")

        viewModel.filterQuery = ""
        XCTAssertEqual(viewModel.filterQuery, "")
    }
}
