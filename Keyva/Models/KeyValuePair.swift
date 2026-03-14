import Foundation

struct KeyValuePair: Identifiable, Codable, Hashable {
    var id: String
    var key: String
    var value: String // Encrypted Base64 if isSensitive=true, plain text otherwise
    var isSensitive: Bool
    var isCommand: Bool
    var acceptsInput: Bool
    var modifiedDate: Date
    
    init(id: String = UUID().uuidString, key: String, value: String, isSensitive: Bool = false, isCommand: Bool = false, acceptsInput: Bool = false, modifiedDate: Date = Date()) {
        self.id = id
        self.key = key
        self.value = value
        self.isSensitive = isSensitive
        self.isCommand = isCommand
        self.acceptsInput = acceptsInput
        self.modifiedDate = modifiedDate
    }
    
    // Custom decoder to handle migration from old data format
    init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        
        id = try container.decode(String.self, forKey: .id)
        key = try container.decode(String.self, forKey: .key)
        value = try container.decode(String.self, forKey: .value)
        isSensitive = try container.decode(Bool.self, forKey: .isSensitive)
        
        // Handle missing isCommand field for backward compatibility
        isCommand = try container.decodeIfPresent(Bool.self, forKey: .isCommand) ?? false
        
        // Handle missing acceptsInput field for backward compatibility
        acceptsInput = try container.decodeIfPresent(Bool.self, forKey: .acceptsInput) ?? false
        
        modifiedDate = try container.decode(Date.self, forKey: .modifiedDate)
    }
}

