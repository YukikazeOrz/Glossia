import SwiftData
import SwiftUI

/// Deep monolingual English-to-English lexical entry screen with US/UK audio, tappable definitions,
/// synonym nuances, collocations, etymology, and rabbit-hole lookup support.
public struct WordDetailView: View {
    public let entry: WordEntry
    public var onSelectWord: ((String) -> Void)?

    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService
    @Environment(PronunciationService.self) private var pronunciationService

    @Query private var allCards: [StudyCard]

    @State private var highlightKnownWords = true
    @State private var lookupChainRoot: LookupPresentation?
    @State private var addedToastVisible = false

    public init(entry: WordEntry, onSelectWord: ((String) -> Void)? = nil) {
        self.entry = entry
        self.onSelectWord = onSelectWord
    }

    private var matchingCard: StudyCard? {
        allCards.first { $0.wordKey == entry.id }
    }

    private var isBookmarked: Bool {
        matchingCard?.isBookmarked == true
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 18) {
                heroHeader
                tapHintBanner
                sensesSection
                if !entry.nuances.isEmpty {
                    nuancesSection
                }
                if !entry.collocations.isEmpty {
                    collocationsSection
                }
                if let etymology = entry.etymology {
                    etymologySection(etymology)
                }
                if !entry.wordFamily.isEmpty {
                    wordFamilySection
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 36)
        }
        .background(GlossiaTheme.ambientBackdrop(accent: GlossiaTheme.cefrColor(for: entry.cefr)).ignoresSafeArea())
        .navigationTitle(entry.word)
        .navigationBarTitleDisplayMode(.inline)
        .toolbar {
            ToolbarItemGroup(placement: .topBarTrailing) {
                Button {
                    withAnimation(.snappy) {
                        highlightKnownWords.toggle()
                    }
                } label: {
                    Image(systemName: highlightKnownWords ? "highlighter" : "text.cursor")
                }
                .accessibilityLabel("Toggle curated word highlights")

                Button {
                    toggleBookmark()
                } label: {
                    Image(systemName: isBookmarked ? "bookmark.fill" : "bookmark")
                        .symbolEffect(.bounce, value: isBookmarked)
                }
                .accessibilityLabel(isBookmarked ? "Saved in study deck" : "Save to study deck")
            }
        }
        .sheet(item: $lookupChainRoot) { item in
            LookupChainView(initialWord: item.word, trailOrigin: entry.word)
        }
        .overlay(alignment: .bottom) {
            if addedToastVisible {
                GlassPillBadge("Saved to Study Deck", systemImage: "checkmark.circle.fill", tint: .green)
                    .padding(.bottom, 20)
                    .transition(.move(edge: .bottom).combined(with: .opacity))
            }
        }
    }

    // MARK: - Hero Header

    private var heroHeader: some View {
        VStack(alignment: .leading, spacing: 14) {
            HStack(spacing: 8) {
                GlassPillBadge(entry.cefr.label, tint: GlossiaTheme.cefrColor(for: entry.cefr))
                GlassPillBadge(entry.primaryPartOfSpeech, tint: .secondary)
                if entry.source == .freeDictionaryAPI {
                    GlassPillBadge("Live Web", systemImage: "globe", tint: .blue)
                }
            }

            Text(entry.word)
                .font(GlossiaTheme.headwordFont(size: 38))
                .foregroundStyle(.primary)
                .textSelection(.enabled)

            // Liquid Glass grouped US / UK pronunciation cluster
            GlassEffectContainer(spacing: 10) {
                HStack(spacing: 10) {
                    GlassActionPill(
                        "US \(entry.phoneticUS)",
                        systemImage: "speaker.wave.2.fill",
                        tint: .indigo,
                        isActive: pronunciationService.isSpeaking && pronunciationService.activeAccent == .us
                    ) {
                        pronunciationService.speak(
                            text: entry.word,
                            accent: .us,
                            audioURLString: entry.audioURLUS
                        )
                    }

                    GlassActionPill(
                        "UK",
                        systemImage: "waveform",
                        tint: .teal,
                        isActive: pronunciationService.isSpeaking && pronunciationService.activeAccent == .uk
                    ) {
                        pronunciationService.speak(
                            text: entry.word,
                            accent: .uk,
                            audioURLString: entry.audioURLUK
                        )
                    }
                }
            }

            if let card = matchingCard, card.reps > 0 {
                HStack(spacing: 12) {
                    Label("Reps: \(card.reps)", systemImage: "repeat")
                    Label("Stability: \(String(format: "%.1fd", card.stability))", systemImage: "chart.line.uptrend.xyaxis")
                }
                .font(.caption)
                .foregroundStyle(.secondary)
            }
        }
        .padding(.vertical, 6)
    }

    private var tapHintBanner: some View {
        HStack(spacing: 10) {
            Image(systemName: "hand.tap.fill")
                .foregroundStyle(.indigo)
            Text("Tap any English word in definitions or examples to look it up in-place.")
                .font(.footnote)
                .foregroundStyle(.secondary)
        }
        .padding(.horizontal, 14)
        .padding(.vertical, 10)
        .frame(maxWidth: .infinity, alignment: .leading)
        .glossiaGlassPanel(cornerRadius: 16, tint: .indigo.opacity(0.06))
    }

    // MARK: - Senses & Examples

    private var sensesSection: some View {
        VStack(alignment: .leading, spacing: 14) {
            sectionTitle("English Definitions", systemImage: "book.pages")

            ForEach(Array(entry.senses.enumerated()), id: \.element.id) { index, sense in
                EditorialCard {
                    VStack(alignment: .leading, spacing: 12) {
                        HStack(spacing: 8) {
                            Text("\(index + 1)")
                                .font(.caption.weight(.bold))
                                .foregroundStyle(.white)
                                .frame(width: 22, height: 22)
                                .background(Circle().fill(GlossiaTheme.cefrColor(for: entry.cefr)))

                            Text(sense.partOfSpeech.capitalized)
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.secondary)

                            if let register = sense.register {
                                Text("• \(register)")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.tertiary)
                            }
                        }

                        TappableEnglishText(
                            sense.definition,
                            excludedWord: entry.word,
                            knownVocabulary: dictionaryService.knownCuratedWords,
                            highlightKnownWords: highlightKnownWords,
                            font: .body.weight(.medium),
                            onWordTap: handleWordTap
                        )

                        if let paraphrase = sense.learnerParaphrase {
                            VStack(alignment: .leading, spacing: 4) {
                                Text("IN PLAIN ENGLISH")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.indigo)
                                    .tracking(0.8)
                                TappableEnglishText(
                                    paraphrase,
                                    excludedWord: entry.word,
                                    knownVocabulary: dictionaryService.knownCuratedWords,
                                    highlightKnownWords: highlightKnownWords,
                                    font: .subheadline,
                                    foregroundColor: .secondary,
                                    onWordTap: handleWordTap
                                )
                            }
                            .padding(12)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: GlossiaTheme.innerRadius, style: .continuous)
                                    .fill(Color.indigo.opacity(0.07))
                            )
                        }

                        if !sense.examples.isEmpty {
                            VStack(alignment: .leading, spacing: 8) {
                                ForEach(sense.examples, id: \.self) { example in
                                    HStack(alignment: .top, spacing: 8) {
                                        RoundedRectangle(cornerRadius: 2)
                                            .fill(GlossiaTheme.cefrColor(for: entry.cefr).opacity(0.5))
                                            .frame(width: 3)
                                            .padding(.vertical, 3)

                                        TappableEnglishText(
                                            example,
                                            excludedWord: entry.word,
                                            knownVocabulary: dictionaryService.knownCuratedWords,
                                            highlightKnownWords: highlightKnownWords,
                                            font: .subheadline.italic(),
                                            foregroundColor: .secondary,
                                            onWordTap: handleWordTap
                                        )
                                    }
                                }
                            }
                        }

                        if !sense.synonyms.isEmpty || !sense.antonyms.isEmpty {
                            Divider()
                            VStack(alignment: .leading, spacing: 8) {
                                if !sense.synonyms.isEmpty {
                                    chipRow(title: "Synonyms", words: sense.synonyms, tint: .indigo)
                                }
                                if !sense.antonyms.isEmpty {
                                    chipRow(title: "Antonyms", words: sense.antonyms, tint: .pink)
                                }
                            }
                        }
                    }
                }
            }
        }
    }

    // MARK: - Synonym Nuances

    private var nuancesSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Synonym Nuance", systemImage: "scale.3d")

            EditorialCard {
                VStack(alignment: .leading, spacing: 14) {
                    ForEach(Array(entry.nuances.enumerated()), id: \.element.id) { idx, nuance in
                        VStack(alignment: .leading, spacing: 6) {
                            HStack {
                                Text("vs.")
                                    .font(.caption.weight(.bold))
                                    .foregroundStyle(.secondary)
                                Button {
                                    handleWordTap(nuance.comparedWord)
                                } label: {
                                    HStack(spacing: 4) {
                                        Text(nuance.comparedWord)
                                            .font(.headline)
                                        Image(systemName: "arrow.up.right")
                                            .font(.caption2.weight(.bold))
                                    }
                                }
                                .buttonStyle(.plain)
                                .foregroundStyle(.indigo)
                            }

                            TappableEnglishText(
                                nuance.distinction,
                                excludedWord: entry.word,
                                knownVocabulary: dictionaryService.knownCuratedWords,
                                highlightKnownWords: highlightKnownWords,
                                font: .subheadline,
                                foregroundColor: .secondary,
                                onWordTap: handleWordTap
                            )
                        }

                        if idx < entry.nuances.count - 1 {
                            Divider()
                        }
                    }
                }
            }
        }
    }

    // MARK: - Collocations

    private var collocationsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Common Collocations", systemImage: "link")

            ScrollView(.horizontal, showsIndicators: false) {
                GlassEffectContainer(spacing: 8) {
                    HStack(spacing: 8) {
                        ForEach(entry.collocations, id: \.self) { phrase in
                            Button {
                                pronunciationService.speak(text: phrase, accent: .us)
                            } label: {
                                HStack(spacing: 6) {
                                    Image(systemName: "quote.opening")
                                        .font(.caption2)
                                        .foregroundStyle(.teal)
                                    Text(phrase)
                                        .font(.subheadline.weight(.medium))
                                }
                                .padding(.horizontal, 12)
                                .padding(.vertical, 8)
                                .glassEffect(.regular.interactive(), in: .capsule)
                            }
                            .buttonStyle(.plain)
                        }
                    }
                    .padding(.vertical, 4)
                }
            }
        }
    }

    // MARK: - Etymology

    private func etymologySection(_ etymology: WordEtymology) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            sectionTitle("Etymology & Roots", systemImage: "tree")

            EditorialCard {
                VStack(alignment: .leading, spacing: 10) {
                    HStack {
                        Text(etymology.originLanguage)
                            .font(.caption.weight(.bold))
                            .padding(.horizontal, 9)
                            .padding(.vertical, 4)
                            .background(Capsule().fill(Color.purple.opacity(0.12)))
                            .foregroundStyle(.purple)

                        Text(etymology.rootBreakdown)
                            .font(.subheadline.weight(.semibold))
                            .foregroundStyle(.primary)
                    }

                    TappableEnglishText(
                        etymology.story,
                        excludedWord: entry.word,
                        knownVocabulary: dictionaryService.knownCuratedWords,
                        highlightKnownWords: highlightKnownWords,
                        font: .subheadline,
                        foregroundColor: .secondary,
                        onWordTap: handleWordTap
                    )
                }
            }
        }
    }

    // MARK: - Word Family

    private var wordFamilySection: some View {
        VStack(alignment: .leading, spacing: 10) {
            sectionTitle("Word Family", systemImage: "square.grid.2x2")
            chipRow(title: nil, words: entry.wordFamily, tint: .purple)
        }
    }

    // MARK: - Helpers

    private func sectionTitle(_ title: String, systemImage: String) -> some View {
        Label(title, systemImage: systemImage)
            .font(.headline)
            .foregroundStyle(.primary)
    }

    private func chipRow(title: String?, words: [String], tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            if let title {
                Text(title.uppercased())
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)
                    .tracking(0.6)
            }

            ScrollView(.horizontal, showsIndicators: false) {
                HStack(spacing: 8) {
                    ForEach(words, id: \.self) { word in
                        Button {
                            handleWordTap(word)
                        } label: {
                            Text(word)
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(tint)
                                .padding(.horizontal, 10)
                                .padding(.vertical, 6)
                                .background(Capsule().fill(tint.opacity(0.11)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }

    private func handleWordTap(_ tapped: String) {
        if let onSelectWord {
            onSelectWord(tapped)
        } else {
            lookupChainRoot = LookupPresentation(word: tapped)
        }
    }

    private func toggleBookmark() {
        if let existing = matchingCard {
            existing.isBookmarked.toggle()
            try? modelContext.save()
        } else {
            dictionaryService.addToStudyDeck(entry: entry, in: modelContext)
            withAnimation(.snappy) {
                addedToastVisible = true
            }
            Task {
                try? await Task.sleep(for: .seconds(1.8))
                withAnimation(.snappy) {
                    addedToastVisible = false
                }
            }
        }
    }
}

private struct LookupPresentation: Identifiable {
    let id = UUID()
    let word: String
}
