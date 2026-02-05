import XCTest
@testable import KeyVa

final class SearchServiceTests: XCTestCase {
    
    var searchService: SearchService!
    var testPairs: [KeyValuePair]!
    
    override func setUp() {
        super.setUp()
        searchService = SearchService.shared
        
        testPairs = [
            KeyValuePair(key: "email", value: "test@example.com"),
            KeyValuePair(key: "phone", value: "555-1234"),
            KeyValuePair(key: "address", value: "123 Main St"),
            KeyValuePair(key: "emailWork", value: "work@company.com"),
            KeyValuePair(key: "emergency", value: "911"),
        ]
    }
    
    func testEmptySearchReturnsAllPairs() {
        let results = searchService.search("", in: testPairs)
        
        XCTAssertEqual(results.count, testPairs.count)
    }
    
    func testExactMatch() {
        let results = searchService.search("email", in: testPairs)
        
        XCTAssertGreaterThan(results.count, 0)
        XCTAssertEqual(results.first?.key, "email")
    }
    
    func testPrefixMatch() {
        let results = searchService.search("em", in: testPairs)
        
        XCTAssertGreaterThan(results.count, 0)
        XCTAssertTrue(results.contains(where: { $0.key == "email" }))
        XCTAssertTrue(results.contains(where: { $0.key == "emergency" }))
    }
    
    func testPartialMatch() {
        let results = searchService.search("add", in: testPairs)
        
        XCTAssertGreaterThan(results.count, 0)
        XCTAssertTrue(results.contains(where: { $0.key == "address" }))
    }
    
    func testFuzzyMatch() {
        let results = searchService.search("eml", in: testPairs)
        
        // Should match "email" through fuzzy matching
        XCTAssertTrue(results.contains(where: { $0.key == "email" }))
    }
    
    func testCaseInsensitiveSearch() {
        let results = searchService.search("EMAIL", in: testPairs)
        
        XCTAssertGreaterThan(results.count, 0)
        XCTAssertTrue(results.contains(where: { $0.key == "email" }))
    }
    
    func testNoMatch() {
        let results = searchService.search("xyz123", in: testPairs)
        
        XCTAssertEqual(results.count, 0)
    }
    
    func testRanking() {
        let results = searchService.search("em", in: testPairs)
        
        // Exact prefix match should rank higher
        if results.count > 1 {
            let firstResult = results[0]
            XCTAssertTrue(firstResult.key.hasPrefix("em"))
        }
    }
    
    func testEmptyPairsArray() {
        let results = searchService.search("test", in: [])
        
        XCTAssertEqual(results.count, 0)
    }
}

