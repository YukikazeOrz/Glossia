import XCTest
@testable import Glossia

final class TextTokenizerTests: XCTestCase {
    func testNormalizeStripsPunctuationAndLowercases() {
        XCTAssertEqual(TextTokenizer.normalizeWord("  “Ephemeral,” "), "ephemeral")
        XCTAssertEqual(TextTokenizer.normalizeWord("double-edged!"), "double-edged")
    }

    func testLookupCandidatesHandleCommonInflections() {
        XCTAssertTrue(TextTokenizer.lookupCandidates(for: "ameliorated").contains("ameliorate"))
        XCTAssertTrue(TextTokenizer.lookupCandidates(for: "studies").contains("study"))
        XCTAssertTrue(TextTokenizer.lookupCandidates(for: "running").contains("run"))
        XCTAssertTrue(TextTokenizer.lookupCandidates(for: "quickly").contains("quick"))
    }

    func testLookupURLRoundTrip() {
        let attributed = TextTokenizer.attributedTappableText(
            "Transient beauty fades quickly.",
            excludedWord: "transient"
        )
        let links = attributed.runs.compactMap(\.link)
        let words = links.compactMap(TextTokenizer.word(fromLookupURL:))

        XCTAssertFalse(words.contains("transient"))
        XCTAssertTrue(words.contains("beauty"))
        XCTAssertTrue(words.contains("fades"))
        XCTAssertTrue(words.contains("quickly"))
    }

    func testDeepLinkRouterParsesWordURL() throws {
        let url = try XCTUnwrap(GlossiaSharedConstants.wordDeepLink(for: "perspicacious"))
        XCTAssertEqual(DeepLinkRouter.parse(url), .word("perspicacious"))
    }
}
