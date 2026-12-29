import Foundation
import SwiftData

/// Offline cache for English-to-English entries fetched from the Free Dictionary API.
@Model
public final class CachedWordRecord {
    @Attribute(.unique) public var wordKey: String
    public var payloadJSON: Data
    public var fetchedAt: Date
    public var lookupCount: Int

    public init(wordKey: String, payloadJSON: Data, fetchedAt: Date = Date(), lookupCount: Int = 1) {
        self.wordKey = wordKey.lowercased()
        self.payloadJSON = payloadJSON
        self.fetchedAt = fetchedAt
        self.lookupCount = lookupCount
    }

    public func decodeEntry() -> WordEntry? {
        try? JSONDecoder().decode(WordEntry.self, from: payloadJSON)
    }
}
