import SwiftUI

/// Renders English prose (definitions, examples, nuances) where tapping ANY word triggers rabbit-hole lookup.
public struct TappableEnglishText: View {
    public let text: String
    public var excludedWord: String?
    public var knownVocabulary: Set<String>
    public var highlightKnownWords: Bool
    public var font: Font
    public var foregroundColor: Color
    public let onWordTap: (String) -> Void

    public init(
        _ text: String,
        excludedWord: String? = nil,
        knownVocabulary: Set<String> = [],
        highlightKnownWords: Bool = true,
        font: Font = .body,
        foregroundColor: Color = .primary,
        onWordTap: @escaping (String) -> Void
    ) {
        self.text = text
        self.excludedWord = excludedWord
        self.knownVocabulary = knownVocabulary
        self.highlightKnownWords = highlightKnownWords
        self.font = font
        self.foregroundColor = foregroundColor
        self.onWordTap = onWordTap
    }

    public var body: some View {
        Text(
            TextTokenizer.attributedTappableText(
                text,
                excludedWord: excludedWord,
                knownVocabulary: knownVocabulary,
                highlightKnownWords: highlightKnownWords
            )
        )
        .font(font)
        .foregroundStyle(foregroundColor)
        .tint(foregroundColor)
        .lineSpacing(4)
        .environment(\.openURL, OpenURLAction { url in
            if let word = TextTokenizer.word(fromLookupURL: url) {
                onWordTap(word)
                return .handled
            }
            return .systemAction
        })
    }
}
