import Foundation

final class SearchService: Sendable {
    static let shared = SearchService()
    
    private init() {}
    
    func search(_ query: String, in pairs: [KeyValuePair]) -> [KeyValuePair] {
        guard !query.isEmpty else {
            return pairs.sorted { $0.key < $1.key }
        }
        
        let lowercaseQuery = query.lowercased()
        
        // Score each pair
        let scoredPairs = pairs.compactMap { pair -> (pair: KeyValuePair, score: Int)? in
            let score = calculateScore(query: lowercaseQuery, key: pair.key.lowercased())
            return score > 0 ? (pair, score) : nil
        }
        
        // Sort by score (descending) and then by key (ascending)
        return scoredPairs
            .sorted { 
                if $0.score == $1.score {
                    return $0.pair.key < $1.pair.key
                }
                return $0.score > $1.score
            }
            .map { $0.pair }
    }
    
    private func calculateScore(query: String, key: String) -> Int {
        var score = 0
        
        // Exact match - highest priority
        if key == query {
            return 1000
        }
        
        // Starts with query - very high priority
        if key.hasPrefix(query) {
            return 500 + (100 - query.count)
        }
        
        // Contains query - high priority
        if key.contains(query) {
            return 250 + (100 - query.count)
        }
        
        // Fuzzy match - character by character
        var queryIndex = query.startIndex
        var keyIndex = key.startIndex
        var lastMatchIndex = key.startIndex
        var consecutiveMatches = 0
        
        while queryIndex < query.endIndex && keyIndex < key.endIndex {
            if query[queryIndex] == key[keyIndex] {
                score += 10
                
                // Bonus for consecutive matches
                if keyIndex == key.index(after: lastMatchIndex) {
                    consecutiveMatches += 1
                    score += consecutiveMatches * 5
                } else {
                    consecutiveMatches = 0
                }
                
                lastMatchIndex = keyIndex
                queryIndex = query.index(after: queryIndex)
            }
            keyIndex = key.index(after: keyIndex)
        }
        
        // If we matched all query characters, it's a fuzzy match
        if queryIndex == query.endIndex {
            return score
        }
        
        return 0
    }
}

