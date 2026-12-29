import XCTest
@testable import Glossia

final class SeedLexiconTests: XCTestCase {
    @MainActor
    func testBundledSeedLexiconLoadsAndIsWellFormed() {
        let service = DictionaryService(bundle: .main)
        XCTAssertGreaterThanOrEqual(service.curatedEntries.count, 30, "SeedLexicon.json should load curated advanced words")

        var seenIDs = Set<String>()
        for entry in service.curatedEntries {
            XCTAssertTrue(seenIDs.insert(entry.id).inserted, "Duplicate word found: \(entry.word)")
            XCTAssertFalse(entry.phoneticUS.isEmpty, "Missing phonetic for \(entry.word)")
            XCTAssertFalse(entry.senses.isEmpty, "Missing senses for \(entry.word)")
            XCTAssertFalse(entry.primaryDefinition.isEmpty, "Missing primary definition for \(entry.word)")
            XCTAssertFalse(entry.primaryExample.isEmpty, "Missing example sentence for \(entry.word)")
            XCTAssertNotNil(ClozeGenerator.generate(for: entry), "Failed to build cloze exercise for \(entry.word)")
        }
    }

    @MainActor
    func testWordOfTheDayIsDeterministicForSameDate() {
        let service = DictionaryService(bundle: .main)
        let date = Date(timeIntervalSince1970: 1_750_000_000)
        XCTAssertEqual(service.wordOfTheDay(for: date)?.id, service.wordOfTheDay(for: date)?.id)
    }
}
