import XCTest
@testable import KeyVa

final class KeyValuePairTests: XCTestCase {
    
    func testKeyValuePairInitialization() {
        let pair = KeyValuePair(key: "email", value: "test@example.com")
        
        XCTAssertFalse(pair.id.isEmpty)
        XCTAssertEqual(pair.key, "email")
        XCTAssertEqual(pair.value, "test@example.com")
        XCTAssertNotNil(pair.modifiedDate)
    }
    
    func testKeyValuePairEquality() {
        let id = UUID().uuidString
        let date = Date()
        
        let pair1 = KeyValuePair(id: id, key: "test", value: "value", modifiedDate: date)
        let pair2 = KeyValuePair(id: id, key: "test", value: "value", modifiedDate: date)
        
        XCTAssertEqual(pair1, pair2)
    }
    
    func testKeyValuePairCodable() throws {
        let pair = KeyValuePair(id: "test-id", key: "email", value: "test@example.com")
        
        // Test encoding
        let encoded = try JSONEncoder().encode(pair)
        XCTAssertFalse(encoded.isEmpty)
        
        // Test decoding
        let decoded = try JSONDecoder().decode(KeyValuePair.self, from: encoded)
        XCTAssertEqual(decoded.id, "test-id")
        XCTAssertEqual(decoded.key, "email")
        XCTAssertEqual(decoded.value, "test@example.com")
    }
}

