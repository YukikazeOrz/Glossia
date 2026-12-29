import XCTest
@testable import Glossia

final class FSRSEngineTests: XCTestCase {
    private let engine = FSRSEngine()
    private let baseDate = Date(timeIntervalSince1970: 1_700_000_000)

    func testNewCardRatingsProduceMonotonicIntervals() {
        let card = FSRSCardSnapshot(dueDate: baseDate)
        let previews = engine.previewAll(card: card, now: baseDate)

        guard let again = previews[.again],
              let hard = previews[.hard],
              let good = previews[.good],
              let easy = previews[.easy] else {
            return XCTFail("Expected previews for all four ratings")
        }

        XCTAssertLessThan(again.updatedCard.dueDate, hard.updatedCard.dueDate)
        XCTAssertLessThan(hard.updatedCard.dueDate, good.updatedCard.dueDate)
        XCTAssertLessThan(good.updatedCard.dueDate, easy.updatedCard.dueDate)
        XCTAssertEqual(easy.updatedCard.state, .review)
        XCTAssertGreaterThanOrEqual(easy.updatedCard.scheduledDays, 1)
    }

    func testReviewCardGrowthAndLapseHandling() {
        // Graduate a card to review state first.
        let initial = engine.schedule(card: FSRSCardSnapshot(dueDate: baseDate), rating: .easy, now: baseDate)
        XCTAssertEqual(initial.updatedCard.state, .review)

        let laterDate = baseDate.addingTimeInterval(initial.updatedCard.scheduledDays * 86_400)
        let goodReview = engine.schedule(card: initial.updatedCard, rating: .good, now: laterDate)
        XCTAssertGreaterThan(goodReview.updatedCard.stability, initial.updatedCard.stability)
        XCTAssertGreaterThan(goodReview.updatedCard.scheduledDays, initial.updatedCard.scheduledDays)

        let forgotReview = engine.schedule(card: goodReview.updatedCard, rating: .again, now: laterDate.addingTimeInterval(86_400 * 5))
        XCTAssertEqual(forgotReview.updatedCard.state, .relearning)
        XCTAssertEqual(forgotReview.updatedCard.lapses, 1)
        XCTAssertLessThanOrEqual(forgotReview.updatedCard.stability, goodReview.updatedCard.stability)
    }

    func testRetrievabilityDecaysOverTime() {
        let r0 = engine.retrievability(elapsedDays: 0, stability: 10)
        let r5 = engine.retrievability(elapsedDays: 5, stability: 10)
        let r10 = engine.retrievability(elapsedDays: 10, stability: 10)

        XCTAssertEqual(r0, 1.0, accuracy: 0.0001)
        XCTAssertGreaterThan(r0, r5)
        XCTAssertGreaterThan(r5, r10)
        XCTAssertEqual(r10, 0.90, accuracy: 0.01)
    }

    func testIntervalFormatting() {
        XCTAssertEqual(FSRSEngine.formatInterval(seconds: 60), "1m")
        XCTAssertEqual(FSRSEngine.formatInterval(seconds: 600), "10m")
        XCTAssertEqual(FSRSEngine.formatInterval(seconds: 86_400 * 4), "4d")
        XCTAssertEqual(FSRSEngine.formatInterval(seconds: 86_400 * 60), "2mo")
        XCTAssertEqual(FSRSEngine.formatInterval(seconds: 86_400 * 365), "1y")
    }
}
