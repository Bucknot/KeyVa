import XCTest
import AppKit
@testable import KeyVa

final class ClipboardServiceTests: XCTestCase {
    
    var clipboardService: ClipboardService!
    
    override func setUp() {
        super.setUp()
        clipboardService = ClipboardService.shared
    }
    
    func testCopyToClipboard() {
        let testString = "Test clipboard content"
        
        clipboardService.copy(testString)
        
        let clipboardContent = clipboardService.getCurrentContent()
        XCTAssertEqual(clipboardContent, testString)
    }
    
    func testCopyMultipleTimes() {
        clipboardService.copy("First")
        clipboardService.copy("Second")
        clipboardService.copy("Third")
        
        let clipboardContent = clipboardService.getCurrentContent()
        XCTAssertEqual(clipboardContent, "Third")
    }
    
    func testCopyEmptyString() {
        clipboardService.copy("")
        
        let clipboardContent = clipboardService.getCurrentContent()
        XCTAssertEqual(clipboardContent, "")
    }
    
    func testCopyMultilineString() {
        let multilineString = """
        Line 1
        Line 2
        Line 3
        """
        
        clipboardService.copy(multilineString)
        
        let clipboardContent = clipboardService.getCurrentContent()
        XCTAssertEqual(clipboardContent, multilineString)
    }
    
    func testCopySpecialCharacters() {
        let specialString = "Special: !@#$%^&*()_+-=[]{}|;:',.<>?/~`"
        
        clipboardService.copy(specialString)
        
        let clipboardContent = clipboardService.getCurrentContent()
        XCTAssertEqual(clipboardContent, specialString)
    }
}

