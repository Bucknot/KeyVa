import XCTest
import Carbon
@testable import KeyVa

final class HotkeyConfigTests: XCTestCase {
    
    func testDefaultHotkeyConfig() {
        let config = HotkeyConfig.default
        
        XCTAssertEqual(config.keyCode, UInt32(kVK_Space))
        XCTAssertEqual(config.modifierFlags, UInt32(cmdKey | shiftKey))
    }
    
    func testHotkeyConfigDisplayString() {
        let config = HotkeyConfig(
            keyCode: UInt32(kVK_Space),
            modifierFlags: UInt32(cmdKey | shiftKey)
        )
        
        let displayString = config.displayString
        
        XCTAssertTrue(displayString.contains("⌘"))
        XCTAssertTrue(displayString.contains("⇧"))
        XCTAssertTrue(displayString.contains("Space"))
    }
    
    func testHotkeyConfigEquality() {
        let config1 = HotkeyConfig(keyCode: 49, modifierFlags: 256)
        let config2 = HotkeyConfig(keyCode: 49, modifierFlags: 256)
        let config3 = HotkeyConfig(keyCode: 50, modifierFlags: 256)
        
        XCTAssertEqual(config1, config2)
        XCTAssertNotEqual(config1, config3)
    }
    
    func testHotkeyConfigCodable() throws {
        let config = HotkeyConfig(keyCode: 49, modifierFlags: 256)
        
        let encoded = try JSONEncoder().encode(config)
        let decoded = try JSONDecoder().decode(HotkeyConfig.self, from: encoded)
        
        XCTAssertEqual(config, decoded)
    }
}


