import XCTest
@testable import Glossia

final class ClozeGeneratorTests: XCTestCase {
    func testGenerateBlanksInflectedVerbInContext() throws {
        let entry = WordEntry(
            word: "exacerbate",
            phoneticUS: "/ɪɡˈzæs.ɚ.beɪt/",
            senses: [
                WordSense(
                    partOfSpeech: "verb",
                    definition: "To make a bad situation worse.",
                    examples: ["Prolonged drought has exacerbated water shortages."]
                )
            ]
        )

        let exercise = try XCTUnwrap(ClozeGenerator.generate(for: entry))
        XCTAssertEqual(exercise.expectedSurfaceForm, "exacerbated")
        XCTAssertTrue(exercise.promptSentence.contains("________"))
        XCTAssertFalse(exercise.promptSentence.contains("exacerbated"))
        XCTAssertTrue(exercise.isCorrectAnswer("exacerbated"))
        XCTAssertTrue(exercise.isCorrectAnswer("EXACERBATE"))
        XCTAssertFalse(exercise.isCorrectAnswer("ameliorate"))
    }

    func testProgressiveMaskedHints() throws {
        let entry = WordEntry(
            word: "cogent",
            phoneticUS: "/ˈkoʊ.dʒənt/",
            senses: [
                WordSense(
                    partOfSpeech: "adjective",
                    definition: "Clear, logical, and convincing.",
                    examples: ["She made a cogent argument."]
                )
            ]
        )

        let exercise = try XCTUnwrap(ClozeGenerator.generate(for: entry))
        XCTAssertEqual(exercise.maskedHint(level: 1), "c _ _ _ _ _")
        XCTAssertEqual(exercise.maskedHint(level: 2), "c o _ _ _ t")
    }
}
