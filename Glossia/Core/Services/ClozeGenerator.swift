import Foundation

/// A contextual fill-in-the-blank active spelling exercise built from an entry's example sentences.
public struct ClozeExercise: Equatable, Sendable, Identifiable {
    public let id: String
    public let targetWord: String
    public let expectedSurfaceForm: String
    public let partOfSpeech: String
    public let promptSentence: String
    public let fullSentence: String
    public let englishDefinition: String
    public let cefr: CEFRLevel

    /// Returns a progressive letter-mask hint (`hintLevel` 1 = first letter, 2 = first 2 letters + last letter).
    public func maskedHint(level: Int) -> String {
        let chars = Array(expectedSurfaceForm)
        guard !chars.isEmpty else { return "" }
        if level <= 0 {
            return String(repeating: "_", count: chars.count)
        }
        return chars.enumerated().map { index, char in
            if !char.isLetter { return String(char) }
            if index == 0 { return String(char) }
            if level >= 2 && (index == 1 || index == chars.count - 1) {
                return String(char)
            }
            return "_"
        }.joined(separator: " ")
    }

    /// Evaluates the learner's typed spelling against both the exact surface form and the lemma headword.
    public func isCorrectAnswer(_ input: String) -> Bool {
        let cleaned = input.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !cleaned.isEmpty else { return false }
        return cleaned == expectedSurfaceForm.lowercased() || cleaned == targetWord.lowercased()
    }
}

public enum ClozeGenerator {
    /// Creates a `ClozeExercise` by blanking out the target word (or an inflected form) in an example sentence.
    public static func generate(for entry: WordEntry) -> ClozeExercise? {
        let candidateSentences: [(sentence: String, sense: WordSense)] = entry.senses.flatMap { sense in
            sense.examples.map { ($0, sense) }
        }

        for (sentence, sense) in candidateSentences {
            if let match = findWordRange(word: entry.word, in: sentence) {
                let surfaceForm = String(sentence[match])
                let blanked = sentence.replacingCharacters(in: match, with: "________")
                return ClozeExercise(
                    id: "\(entry.id)-\(sentence.hashValue)",
                    targetWord: entry.word,
                    expectedSurfaceForm: surfaceForm,
                    partOfSpeech: sense.partOfSpeech,
                    promptSentence: blanked,
                    fullSentence: sentence,
                    englishDefinition: sense.definition,
                    cefr: entry.cefr
                )
            }
        }

        // Fallback if an online API entry lacks a matching example sentence.
        guard let primary = entry.primarySense else { return nil }
        return ClozeExercise(
            id: "\(entry.id)-def",
            targetWord: entry.word,
            expectedSurfaceForm: entry.word,
            partOfSpeech: primary.partOfSpeech,
            promptSentence: "Which \(primary.partOfSpeech) means: \"\(primary.definition)\"?",
            fullSentence: "\(entry.word) — \(primary.definition)",
            englishDefinition: primary.definition,
            cefr: entry.cefr
        )
    }

    /// Finds the exact or inflected occurrence of `word` inside `sentence`.
    public static func findWordRange(word: String, in sentence: String) -> Range<String.Index>? {
        let base = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !base.isEmpty else { return nil }

        // Handle multi-word expressions directly first.
        if base.contains(" ") {
            return sentence.range(of: base, options: [.caseInsensitive, .diacriticInsensitive])
        }

        // Exact word boundary match first.
        let escaped = NSRegularExpression.escapedPattern(for: base)
        if let range = regexMatch(pattern: "\\b\(escaped)\\b", in: sentence) {
            return range
        }

        // Common English stem inflections (e.g., ameliorate -> ameliorated / ameliorating).
        let stem: String
        if base.hasSuffix("e") && base.count > 4 {
            stem = String(base.dropLast())
        } else if base.hasSuffix("y") && base.count > 4 {
            stem = String(base.dropLast())
        } else {
            stem = base
        }

        let escapedStem = NSRegularExpression.escapedPattern(for: stem)
        return regexMatch(pattern: "\\b\(escapedStem)[A-Za-z]{0,5}\\b", in: sentence)
    }

    private static func regexMatch(pattern: String, in text: String) -> Range<String.Index>? {
        guard let regex = try? NSRegularExpression(pattern: pattern, options: [.caseInsensitive]) else {
            return nil
        }
        let nsRange = NSRange(text.startIndex..<text.endIndex, in: text)
        guard let match = regex.firstMatch(in: text, options: [], range: nsRange) else {
            return nil
        }
        return Range(match.range, in: text)
    }
}
