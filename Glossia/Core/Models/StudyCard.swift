import Foundation
import SwiftData

/// Study direction for bidirectional English-to-English flashcards.
public enum FlashcardDirection: String, Codable, CaseIterable, Sendable, Identifiable {
    case wordToDefinition = "Word → Definition"
    case definitionToWord = "Definition → Word"
    case mixed = "Bidirectional Mix"

    public var id: String { rawValue }

    public var shortDescription: String {
        switch self {
        case .wordToDefinition:
            return "See the word and articulate its English meaning and nuance"
        case .definitionToWord:
            return "Read the English definition and recall the exact target word"
        case .mixed:
            return "Alternates recognition and active recall for deeper mastery"
        }
    }
}

/// Persisted FSRS spaced-repetition learning state for a vocabulary word.
@Model
public final class StudyCard {
    @Attribute(.unique) public var wordKey: String
    public var displayWord: String
    public var deckRawValue: String
    public var cefrRawValue: String

    // FSRS memory state fields
    public var stateRawValue: String
    public var stability: Double
    public var difficulty: Double
    public var elapsedDays: Double
    public var scheduledDays: Double
    public var reps: Int
    public var lapses: Int
    public var dueDate: Date
    public var lastReviewDate: Date?

    // User flags & bidirectional tracking
    public var isBookmarked: Bool
    public var lastDirectionRawValue: String
    public var clozeCorrectCount: Int
    public var clozeAttemptCount: Int
    public var createdAt: Date

    public init(
        word: String,
        deck: WordDeck,
        cefr: CEFRLevel,
        isBookmarked: Bool = false,
        now: Date = Date()
    ) {
        self.wordKey = word.lowercased()
        self.displayWord = word
        self.deckRawValue = deck.rawValue
        self.cefrRawValue = cefr.rawValue
        self.stateRawValue = FSRSState.new.rawValue
        self.stability = 0
        self.difficulty = 0
        self.elapsedDays = 0
        self.scheduledDays = 0
        self.reps = 0
        self.lapses = 0
        self.dueDate = now
        self.lastReviewDate = nil
        self.isBookmarked = isBookmarked
        self.lastDirectionRawValue = FlashcardDirection.wordToDefinition.rawValue
        self.clozeCorrectCount = 0
        self.clozeAttemptCount = 0
        self.createdAt = now
    }

    public var deck: WordDeck {
        get { WordDeck(rawValue: deckRawValue) ?? .c1c2Core }
        set { deckRawValue = newValue.rawValue }
    }

    public var cefr: CEFRLevel {
        get { CEFRLevel(rawValue: cefrRawValue) ?? .c1 }
        set { cefrRawValue = newValue.rawValue }
    }

    public var fsrsState: FSRSState {
        get { FSRSState(rawValue: stateRawValue) ?? .new }
        set { stateRawValue = newValue.rawValue }
    }

    public var fsrsSnapshot: FSRSCardSnapshot {
        get {
            FSRSCardSnapshot(
                state: fsrsState,
                stability: stability,
                difficulty: difficulty,
                elapsedDays: elapsedDays,
                scheduledDays: scheduledDays,
                reps: reps,
                lapses: lapses,
                dueDate: dueDate,
                lastReviewDate: lastReviewDate
            )
        }
        set {
            stateRawValue = newValue.state.rawValue
            stability = newValue.stability
            difficulty = newValue.difficulty
            elapsedDays = newValue.elapsedDays
            scheduledDays = newValue.scheduledDays
            reps = newValue.reps
            lapses = newValue.lapses
            dueDate = newValue.dueDate
            lastReviewDate = newValue.lastReviewDate
        }
    }

    public func isDue(at date: Date = Date()) -> Bool {
        fsrsState == .new || dueDate <= date
    }

    public var isMastered: Bool {
        fsrsState == .review && stability >= 21.0
    }

    /// Alternates direction when studying in mixed bidirectional mode.
    public func nextDirection(for mode: FlashcardDirection) -> FlashcardDirection {
        switch mode {
        case .wordToDefinition:
            return .wordToDefinition
        case .definitionToWord:
            return .definitionToWord
        case .mixed:
            if lastDirectionRawValue == FlashcardDirection.wordToDefinition.rawValue && reps > 0 {
                return .definitionToWord
            }
            return .wordToDefinition
        }
    }
}
