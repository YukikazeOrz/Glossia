import Foundation
import SwiftUI

/// Tokenizes English definitions and example sentences so any word can be tapped for rabbit-hole lookup.
public enum TextTokenizer {
    public static let lookupScheme = "glossia-lookup"

    /// Extracts a normalized lookup key from a raw word or phrase token.
    public static func normalizeWord(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        let allowed = CharacterSet.letters.union(CharacterSet(charactersIn: "-'"))
        let cleaned = trimmed.unicodeScalars.filter { allowed.contains($0) }
        return String(String.UnicodeScalarView(cleaned))
            .trimmingCharacters(in: CharacterSet(charactersIn: "-'"))
            .lowercased()
    }

    /// Produces candidate dictionary headwords for an inflected English token (e.g., "ameliorated" -> ["ameliorated", "ameliorate", "ameliorat"]).
    public static func lookupCandidates(for raw: String) -> [String] {
        let base = normalizeWord(raw)
        guard !base.isEmpty else { return [] }

        var candidates: [String] = [base]
        func appendUnique(_ value: String) {
            if value.count >= 2 && !candidates.contains(value) {
                candidates.append(value)
            }
        }

        // Possessives
        if base.hasSuffix("'s") || base.hasSuffix("’s") {
            appendUnique(String(base.dropLast(2)))
        }

        // Plurals & 3rd person singular
        if base.hasSuffix("ies") && base.count > 4 {
            appendUnique(String(base.dropLast(3)) + "y")
        }
        if base.hasSuffix("es") && base.count > 3 {
            appendUnique(String(base.dropLast(2)))
            appendUnique(String(base.dropLast(1)))
        }
        if base.hasSuffix("s") && !base.hasSuffix("ss") && base.count > 3 {
            appendUnique(String(base.dropLast(1)))
        }

        // Past tense & participles
        if base.hasSuffix("ied") && base.count > 4 {
            appendUnique(String(base.dropLast(3)) + "y")
        }
        if base.hasSuffix("ed") && base.count > 4 {
            let stem = String(base.dropLast(2))
            appendUnique(stem + "e")
            appendUnique(stem)
            if stem.count >= 2 && stem.last == stem.dropLast().last {
                appendUnique(String(stem.dropLast()))
            }
        }

        // Gerunds / present participles
        if base.hasSuffix("ing") && base.count > 5 {
            let stem = String(base.dropLast(3))
            appendUnique(stem + "e")
            appendUnique(stem)
            if stem.count >= 2 && stem.last == stem.dropLast().last {
                appendUnique(String(stem.dropLast()))
            }
        }

        // Adverbs (-ly)
        if base.hasSuffix("ily") && base.count > 5 {
            appendUnique(String(base.dropLast(3)) + "y")
        }
        if base.hasSuffix("ly") && base.count > 4 {
            appendUnique(String(base.dropLast(2)))
            appendUnique(String(base.dropLast(2)) + "e")
        }

        return candidates
    }

    /// Builds a SwiftUI `AttributedString` where alphabetic English words carry custom lookup links.
    public static func attributedTappableText(
        _ text: String,
        excludedWord: String? = nil,
        knownVocabulary: Set<String> = [],
        highlightKnownWords: Bool = false
    ) -> AttributedString {
        var result = AttributedString()
        let excludedNormalized = excludedWord.map(normalizeWord)

        let pattern = #"[A-Za-z]+(?:[-'][A-Za-z]+)*|[^A-Za-z]+"#
        guard let regex = try? NSRegularExpression(pattern: pattern) else {
            return AttributedString(text)
        }

        let nsText = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: nsText.length))

        for match in matches {
            let token = nsText.substring(with: match.range)
            var piece = AttributedString(token)

            let normalized = normalizeWord(token)
            let isAlphabeticWord = !normalized.isEmpty && token.first?.isLetter == true
            let shouldLink = isAlphabeticWord && normalized.count >= 2 && normalized != excludedNormalized

            if shouldLink,
               let encoded = normalized.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
               let url = URL(string: "\(lookupScheme)://word/\(encoded)") {
                piece.link = url

                if highlightKnownWords && knownVocabulary.contains(normalized) {
                    piece.underlineStyle = Text.LineStyle(pattern: .dot, color: .accentColor.opacity(0.65))
                }
            }

            result.append(piece)
        }

        return result
    }

    /// Parses a custom `glossia-lookup://word/<word>` URL back into its normalized word.
    public static func word(fromLookupURL url: URL) -> String? {
        guard url.scheme == lookupScheme, url.host == "word" else { return nil }
        let raw = url.path.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        guard !raw.isEmpty else { return nil }
        return normalizeWord(raw.removingPercentEncoding ?? raw)
    }
}
