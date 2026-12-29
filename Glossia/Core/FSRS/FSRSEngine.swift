import Foundation

/// Learning state within the FSRS spaced repetition lifecycle.
public enum FSRSState: String, Codable, CaseIterable, Sendable {
    case new
    case learning
    case review
    case relearning
}

/// Four-point recall rating used by FSRS.
public enum FSRSRating: Int, Codable, CaseIterable, Sendable, Identifiable {
    case again = 1
    case hard = 2
    case good = 3
    case easy = 4

    public var id: Int { rawValue }

    public var title: String {
        switch self {
        case .again: return "Again"
        case .hard: return "Hard"
        case .good: return "Good"
        case .easy: return "Easy"
        }
    }

    public var hint: String {
        switch self {
        case .again: return "Forgot"
        case .hard: return "Struggled"
        case .good: return "Recalled"
        case .easy: return "Effortless"
        }
    }
}

/// Value-type memory snapshot passed into and returned from `FSRSEngine`.
public struct FSRSCardSnapshot: Codable, Equatable, Sendable {
    public var state: FSRSState
    public var stability: Double
    public var difficulty: Double
    public var elapsedDays: Double
    public var scheduledDays: Double
    public var reps: Int
    public var lapses: Int
    public var dueDate: Date
    public var lastReviewDate: Date?

    public init(
        state: FSRSState = .new,
        stability: Double = 0,
        difficulty: Double = 0,
        elapsedDays: Double = 0,
        scheduledDays: Double = 0,
        reps: Int = 0,
        lapses: Int = 0,
        dueDate: Date = Date(),
        lastReviewDate: Date? = nil
    ) {
        self.state = state
        self.stability = stability
        self.difficulty = difficulty
        self.elapsedDays = elapsedDays
        self.scheduledDays = scheduledDays
        self.reps = reps
        self.lapses = lapses
        self.dueDate = dueDate
        self.lastReviewDate = lastReviewDate
    }
}

public struct FSRSParameters: Sendable, Equatable {
    /// FSRS v4.5 default 17 weights trained on large-scale spaced repetition datasets.
    public let weights: [Double]
    public let requestRetention: Double
    public let maximumIntervalDays: Double

    public static let `default` = FSRSParameters(
        weights: [
            0.4072, 1.1829, 3.1262, 15.4722,
            7.2102, 0.5316, 1.0651, 0.0234,
            1.6160, 0.1544, 1.0824, 1.9813,
            0.0953, 0.2975, 2.2042, 0.2407,
            2.9466
        ],
        requestRetention: 0.90,
        maximumIntervalDays: 36500
    )

    public init(
        weights: [Double] = FSRSParameters.default.weights,
        requestRetention: Double = 0.90,
        maximumIntervalDays: Double = 36500
    ) {
        self.weights = weights
        self.requestRetention = min(max(requestRetention, 0.70), 0.98)
        self.maximumIntervalDays = max(maximumIntervalDays, 1.0)
    }
}

public struct FSRSSchedulingResult: Equatable, Sendable {
    public let rating: FSRSRating
    public let updatedCard: FSRSCardSnapshot
    public let intervalDescription: String
}

/// Pure Swift implementation of the Free Spaced Repetition Scheduler (FSRS v4.5).
public struct FSRSEngine: Sendable {
    private static let decay: Double = -0.5
    private static let factor: Double = 19.0 / 81.0

    public let parameters: FSRSParameters

    public init(parameters: FSRSParameters = .default) {
        self.parameters = parameters
    }

    /// Computes predicted recall probability R(t, S) in [0, 1].
    public func retrievability(elapsedDays: Double, stability: Double) -> Double {
        guard stability > 0 else { return 0 }
        let clampedElapsed = max(0, elapsedDays)
        return pow(1.0 + Self.factor * (clampedElapsed / stability), Self.decay)
    }

    /// Schedules a card for all four ratings so the UI can preview intervals before the user taps.
    public func previewAll(card: FSRSCardSnapshot, now: Date = Date()) -> [FSRSRating: FSRSSchedulingResult] {
        var results: [FSRSRating: FSRSSchedulingResult] = [:]
        for rating in FSRSRating.allCases {
            results[rating] = schedule(card: card, rating: rating, now: now)
        }
        return results
    }

    /// Advances a card's FSRS memory state given a review rating at `now`.
    public func schedule(
        card: FSRSCardSnapshot,
        rating: FSRSRating,
        now: Date = Date()
    ) -> FSRSSchedulingResult {
        var next = card
        let elapsed: Double
        if let lastReview = card.lastReviewDate {
            elapsed = max(0, now.timeIntervalSince(lastReview) / 86_400.0)
        } else {
            elapsed = 0
        }

        next.elapsedDays = elapsed
        next.lastReviewDate = now
        next.reps += 1

        let nextIntervalSeconds: TimeInterval

        switch card.state {
        case .new:
            next.difficulty = initDifficulty(for: rating)
            next.stability = initStability(for: rating)

            switch rating {
            case .again:
                next.state = .learning
                next.scheduledDays = 0
                nextIntervalSeconds = 60 // 1 min
            case .hard:
                next.state = .learning
                next.scheduledDays = 0
                nextIntervalSeconds = 5 * 60 // 5 min
            case .good:
                next.state = .learning
                next.scheduledDays = 0
                nextIntervalSeconds = 10 * 60 // 10 min
            case .easy:
                next.state = .review
                let days = nextIntervalDays(stability: next.stability)
                next.scheduledDays = days
                nextIntervalSeconds = days * 86_400.0
            }

        case .learning, .relearning:
            let baseStability = max(card.stability, initStability(for: rating))
            let baseDifficulty = card.difficulty > 0 ? card.difficulty : initDifficulty(for: rating)

            switch rating {
            case .again:
                next.state = card.state == .relearning ? .relearning : .learning
                next.stability = max(0.1, initStability(for: .again))
                next.difficulty = nextDifficulty(current: baseDifficulty, rating: .again)
                next.scheduledDays = 0
                nextIntervalSeconds = 5 * 60 // 5 min
            case .hard:
                next.state = card.state == .relearning ? .relearning : .learning
                next.stability = baseStability
                next.difficulty = nextDifficulty(current: baseDifficulty, rating: .hard)
                next.scheduledDays = 0
                nextIntervalSeconds = 10 * 60 // 10 min
            case .good:
                next.state = .review
                next.stability = baseStability
                next.difficulty = nextDifficulty(current: baseDifficulty, rating: .good)
                let days = nextIntervalDays(stability: next.stability)
                next.scheduledDays = days
                nextIntervalSeconds = days * 86_400.0
            case .easy:
                next.state = .review
                next.difficulty = nextDifficulty(current: baseDifficulty, rating: .easy)
                next.stability = max(baseStability, initStability(for: .easy))
                let goodDays = nextIntervalDays(stability: baseStability)
                let easyDays = max(nextIntervalDays(stability: next.stability), goodDays + 1)
                next.scheduledDays = easyDays
                nextIntervalSeconds = easyDays * 86_400.0
            }

        case .review:
            let currentStability = max(card.stability, 0.1)
            let currentDifficulty = clampDifficulty(card.difficulty > 0 ? card.difficulty : 5.0)
            let r = retrievability(elapsedDays: elapsed, stability: currentStability)

            next.difficulty = nextDifficulty(current: currentDifficulty, rating: rating)

            if rating == .again {
                next.lapses += 1
                next.state = .relearning
                next.stability = nextForgetStability(
                    difficulty: currentDifficulty,
                    stability: currentStability,
                    retrievability: r
                )
                next.scheduledDays = 0
                nextIntervalSeconds = 5 * 60 // 5 min
            } else {
                next.state = .review
                next.stability = nextRecallStability(
                    difficulty: currentDifficulty,
                    stability: currentStability,
                    retrievability: r,
                    rating: rating
                )

                let hardInterval = nextIntervalDays(
                    stability: nextRecallStability(
                        difficulty: currentDifficulty,
                        stability: currentStability,
                        retrievability: r,
                        rating: .hard
                    )
                )
                let goodInterval = max(
                    nextIntervalDays(
                        stability: nextRecallStability(
                            difficulty: currentDifficulty,
                            stability: currentStability,
                            retrievability: r,
                            rating: .good
                        )
                    ),
                    hardInterval + 1
                )
                let easyInterval = max(
                    nextIntervalDays(
                        stability: nextRecallStability(
                            difficulty: currentDifficulty,
                            stability: currentStability,
                            retrievability: r,
                            rating: .easy
                        )
                    ),
                    goodInterval + 1
                )

                let chosenDays: Double
                switch rating {
                case .hard: chosenDays = hardInterval
                case .good: chosenDays = goodInterval
                case .easy: chosenDays = easyInterval
                case .again: chosenDays = 0
                }
                next.scheduledDays = chosenDays
                nextIntervalSeconds = chosenDays * 86_400.0
            }
        }

        next.dueDate = now.addingTimeInterval(nextIntervalSeconds)
        return FSRSSchedulingResult(
            rating: rating,
            updatedCard: next,
            intervalDescription: Self.formatInterval(seconds: nextIntervalSeconds)
        )
    }

    // MARK: - Core FSRS Equations

    private func initStability(for rating: FSRSRating) -> Double {
        max(parameters.weights[rating.rawValue - 1], 0.1)
    }

    private func initDifficulty(for rating: FSRSRating) -> Double {
        let w = parameters.weights
        let raw = w[4] - exp(w[5] * Double(rating.rawValue - 1)) + 1.0
        return clampDifficulty(raw)
    }

    private func nextDifficulty(current: Double, rating: FSRSRating) -> Double {
        let w = parameters.weights
        let delta = -w[6] * Double(rating.rawValue - 3)
        let updated = current + delta
        let d0 = initDifficulty(for: .good)
        let meanReverted = w[7] * d0 + (1.0 - w[7]) * updated
        return clampDifficulty(meanReverted)
    }

    private func nextRecallStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double,
        rating: FSRSRating
    ) -> Double {
        let w = parameters.weights
        let hardPenalty = (rating == .hard) ? w[15] : 1.0
        let easyBonus = (rating == .easy) ? w[16] : 1.0
        let growth = exp(w[8])
            * (11.0 - difficulty)
            * pow(stability, -w[9])
            * (exp((1.0 - retrievability) * w[10]) - 1.0)
            * hardPenalty
            * easyBonus
        return max(stability * (1.0 + growth), 0.1)
    }

    private func nextForgetStability(
        difficulty: Double,
        stability: Double,
        retrievability: Double
    ) -> Double {
        let w = parameters.weights
        let value = w[11]
            * pow(difficulty, -w[12])
            * (pow(stability + 1.0, w[13]) - 1.0)
            * exp((1.0 - retrievability) * w[14])
        return min(max(value, 0.1), stability)
    }

    private func nextIntervalDays(stability: Double) -> Double {
        let raw = (stability / Self.factor) * (pow(parameters.requestRetention, 1.0 / Self.decay) - 1.0)
        return min(max(round(raw), 1.0), parameters.maximumIntervalDays)
    }

    private func clampDifficulty(_ value: Double) -> Double {
        min(max(value, 1.0), 10.0)
    }

    public static func formatInterval(seconds: TimeInterval) -> String {
        if seconds < 3600 {
            let mins = max(1, Int(round(seconds / 60.0)))
            return "\(mins)m"
        }
        let days = Int(round(seconds / 86_400.0))
        if days < 30 {
            return "\(max(1, days))d"
        }
        if days < 365 {
            let months = Double(days) / 30.0
            return String(format: "%.1fmo", months).replacingOccurrences(of: ".0mo", with: "mo")
        }
        let years = Double(days) / 365.0
        return String(format: "%.1fy", years).replacingOccurrences(of: ".0y", with: "y")
    }
}
