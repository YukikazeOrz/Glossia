import Foundation
import SwiftData

/// Records individual flashcard or cloze review events for streaks and activity analytics.
@Model
public final class ReviewLog {
    public var wordKey: String
    public var ratingRawValue: Int
    public var modeRawValue: String
    public var scheduledDays: Double
    public var reviewedAt: Date

    public init(
        wordKey: String,
        rating: FSRSRating,
        mode: String,
        scheduledDays: Double,
        reviewedAt: Date = Date()
    ) {
        self.wordKey = wordKey.lowercased()
        self.ratingRawValue = rating.rawValue
        self.modeRawValue = mode
        self.scheduledDays = scheduledDays
        self.reviewedAt = reviewedAt
    }

    public var rating: FSRSRating {
        FSRSRating(rawValue: ratingRawValue) ?? .good
    }
}
