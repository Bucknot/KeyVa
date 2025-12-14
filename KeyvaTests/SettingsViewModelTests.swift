import XCTest
import Combine
@testable import Keyva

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
        
        viewModel.addPair(key: "", value: "test value")
        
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
        
        viewModel.addPair(key: "test key", value: "")
        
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
        
        viewModel.addPair(key: "   ", value: "test")
        
        wait(for: [expectation], timeout: 1.0)
        XCTAssertTrue(viewModel.showAlert)
    }
}
