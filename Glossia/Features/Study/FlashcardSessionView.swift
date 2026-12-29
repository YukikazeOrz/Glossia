import SwiftData
import SwiftUI

/// Bidirectional English-to-English FSRS flashcard study session featuring an iOS 26
/// Liquid Glass morphing action dock (`Reveal` -> `Again / Hard / Good / Easy`).
public struct FlashcardSessionView: View {
    public let deckFilter: WordDeck?
    public let directionMode: FlashcardDirection
    public let targetRetention: Double

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService
    @Environment(PronunciationService.self) private var pronunciationService

    @Query private var allCards: [StudyCard]

    @State private var queue: [StudyCard] = []
    @State private var currentIndex = 0
    @State private var isRevealed = false
    @State private var completedCount = 0
    @State private var sessionStarted = false
    @State private var lookupWordSheet: FlashcardLookupTarget?

    @Namespace private var glassDockNamespace

    public init(
        deckFilter: WordDeck? = nil,
        directionMode: FlashcardDirection = .mixed,
        targetRetention: Double = 0.90
    ) {
        self.deckFilter = deckFilter
        self.directionMode = directionMode
        self.targetRetention = targetRetention
    }

    private var engine: FSRSEngine {
        FSRSEngine(parameters: FSRSParameters(requestRetention: targetRetention))
    }

    private var currentCard: StudyCard? {
        guard currentIndex < queue.count else { return nil }
        return queue[currentIndex]
    }

    private var currentEntry: WordEntry? {
        guard let card = currentCard else { return nil }
        return dictionaryService.entryIfAvailableLocally(for: card.displayWord, context: modelContext)
    }

    private var activeDirection: FlashcardDirection {
        guard let card = currentCard else { return .wordToDefinition }
        return card.nextDirection(for: directionMode)
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let card = currentCard, let entry = currentEntry {
                    progressHeader
                    ScrollView {
                        flashcardBody(card: card, entry: entry)
                            .padding(.horizontal, 18)
                            .padding(.top, 12)
                            .padding(.bottom, 24)
                    }
                    bottomMorphingGlassDock(for: card)
                } else if sessionStarted {
                    sessionCompleteView
                } else {
                    ProgressView("Preparing FSRS Queue…")
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                }
            }
            .background(GlossiaTheme.ambientBackdrop(accent: .indigo).ignoresSafeArea())
            .navigationTitle(deckFilter?.rawValue ?? "FSRS Review")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") {
                        dismiss()
                    }
                }
                if let entry = currentEntry {
                    ToolbarItem(placement: .topBarTrailing) {
                        Button {
                            lookupWordSheet = FlashcardLookupTarget(word: entry.word)
                        } label: {
                            Image(systemName: "book.pages")
                        }
                        .accessibilityLabel("Open full dictionary entry")
                    }
                }
            }
        }
        .sheet(item: $lookupWordSheet) { target in
            LookupChainView(initialWord: target.word, trailOrigin: currentEntry?.word)
        }
        .onAppear {
            guard !sessionStarted else { return }
            buildQueue()
            sessionStarted = true
        }
    }

    // MARK: - Progress Bar

    private var progressHeader: some View {
        VStack(spacing: 8) {
            HStack {
                Text("Card \(min(currentIndex + 1, queue.count)) of \(queue.count)")
                    .font(.caption.weight(.semibold))
                    .foregroundStyle(.secondary)

                Spacer()

                GlassPillBadge(
                    activeDirection == .wordToDefinition ? "Word → English" : "English → Word",
                    systemImage: "arrow.left.arrow.right",
                    tint: .indigo
                )
            }

            ProgressView(value: Double(completedCount), total: Double(max(queue.count, 1)))
                .tint(.indigo)
        }
        .padding(.horizontal, 18)
        .padding(.top, 8)
    }

    // MARK: - Flashcard Content

    private func flashcardBody(card: StudyCard, entry: WordEntry) -> some View {
        VStack(spacing: 16) {
            EditorialCard(padding: 22, cornerRadius: GlossiaTheme.heroRadius) {
                VStack(alignment: .leading, spacing: 16) {
                    HStack {
                        GlassPillBadge(entry.cefr.label, tint: GlossiaTheme.cefrColor(for: entry.cefr))
                        Text(entry.primaryPartOfSpeech)
                            .font(.subheadline.weight(.medium))
                            .foregroundStyle(.secondary)
                        Spacer()
                        Text(card.fsrsState.rawValue.capitalized)
                            .font(.caption.weight(.semibold))
                            .foregroundStyle(.tertiary)
                    }

                    if activeDirection == .wordToDefinition {
                        // Prompt: Word -> Think of English definition
                        VStack(alignment: .leading, spacing: 10) {
                            Text(entry.word)
                                .font(GlossiaTheme.headwordFont(size: 36))

                            GlassEffectContainer(spacing: 8) {
                                HStack(spacing: 8) {
                                    GlassActionPill(
                                        entry.phoneticUS,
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

                                    GlassActionPill("UK", systemImage: "waveform", tint: .teal) {
                                        pronunciationService.speak(
                                            text: entry.word,
                                            accent: .uk,
                                            audioURLString: entry.audioURLUK
                                        )
                                    }
                                }
                            }

                            if !isRevealed {
                                Text("Explain this word in your own English words, including tone or a near-synonym.")
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                                    .padding(.top, 6)
                            }
                        }
                    } else {
                        // Prompt: English definition -> Recall the exact target word
                        VStack(alignment: .leading, spacing: 12) {
                            Text("RECALL THE WORD")
                                .font(.caption2.weight(.bold))
                                .foregroundStyle(.indigo)
                                .tracking(0.8)

                            TappableEnglishText(
                                entry.primaryDefinition,
                                excludedWord: entry.word,
                                knownVocabulary: dictionaryService.knownCuratedWords,
                                font: .title3.weight(.semibold)
                            ) { tapped in
                                lookupWordSheet = FlashcardLookupTarget(word: tapped)
                            }

                            if let paraphrase = entry.primarySense?.learnerParaphrase {
                                Text(paraphrase)
                                    .font(.subheadline)
                                    .foregroundStyle(.secondary)
                            }

                            if !isRevealed {
                                Text("Hint: starts with \"\(entry.word.prefix(1).uppercased())\" • \(entry.word.count) letters")
                                    .font(.caption.weight(.medium))
                                    .foregroundStyle(.tertiary)
                                    .padding(.top, 4)
                            }
                        }
                    }

                    if isRevealed {
                        Divider()
                            .padding(.vertical, 4)

                        revealedAnswerSection(entry: entry)
                            .transition(.opacity.combined(with: .move(edge: .bottom)))
                    }
                }
            }
        }
    }

    private func revealedAnswerSection(entry: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 14) {
            if activeDirection == .definitionToWord {
                HStack(alignment: .firstTextBaseline, spacing: 10) {
                    Text(entry.word)
                        .font(GlossiaTheme.headwordFont(size: 32))
                        .foregroundStyle(.indigo)

                    Button {
                        pronunciationService.speak(text: entry.word, accent: .us, audioURLString: entry.audioURLUS)
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                            .font(.subheadline)
                    }
                    .buttonStyle(.glass)
                }
                Text(entry.phoneticUS)
                    .font(GlossiaTheme.phoneticFont)
                    .foregroundStyle(.secondary)
            } else {
                VStack(alignment: .leading, spacing: 6) {
                    Text("ENGLISH DEFINITION")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.indigo)
                        .tracking(0.8)

                    TappableEnglishText(
                        entry.primaryDefinition,
                        excludedWord: entry.word,
                        knownVocabulary: dictionaryService.knownCuratedWords,
                        font: .body.weight(.medium)
                    ) { tapped in
                        lookupWordSheet = FlashcardLookupTarget(word: tapped)
                    }

                    if let paraphrase = entry.primarySense?.learnerParaphrase {
                        Text(paraphrase)
                            .font(.subheadline)
                            .foregroundStyle(.secondary)
                    }
                }
            }

            if !entry.primaryExample.isEmpty {
                VStack(alignment: .leading, spacing: 4) {
                    Text("CONTEXT")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.secondary)
                        .tracking(0.8)

                    TappableEnglishText(
                        entry.primaryExample,
                        excludedWord: entry.word,
                        knownVocabulary: dictionaryService.knownCuratedWords,
                        font: .subheadline.italic(),
                        foregroundColor: .secondary
                    ) { tapped in
                        lookupWordSheet = FlashcardLookupTarget(word: tapped)
                    }
                }
            }

            if let nuance = entry.nuances.first {
                VStack(alignment: .leading, spacing: 4) {
                    Text("NUANCE VS. \(nuance.comparedWord.uppercased())")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.purple)
                        .tracking(0.8)

                    TappableEnglishText(
                        nuance.distinction,
                        excludedWord: entry.word,
                        knownVocabulary: dictionaryService.knownCuratedWords,
                        font: .footnote,
                        foregroundColor: .secondary
                    ) { tapped in
                        lookupWordSheet = FlashcardLookupTarget(word: tapped)
                    }
                }
                .padding(12)
                .frame(maxWidth: .infinity, alignment: .leading)
                .background(
                    RoundedRectangle(cornerRadius: GlossiaTheme.innerRadius, style: .continuous)
                        .fill(Color.purple.opacity(0.08))
                )
            }
        }
    }

    // MARK: - iOS 26 Morphing Liquid Glass Bottom Dock

    private func bottomMorphingGlassDock(for card: StudyCard) -> some View {
        let previews = engine.previewAll(card: card.fsrsSnapshot)

        return GlassEffectContainer(spacing: 10) {
            if !isRevealed {
                Button {
                    withAnimation(.spring(response: 0.38, dampingFraction: 0.82)) {
                        isRevealed = true
                    }
                } label: {
                    HStack(spacing: 8) {
                        Image(systemName: "eye.fill")
                        Text("Reveal Answer")
                            .font(.headline)
                    }
                    .frame(maxWidth: .infinity)
                    .padding(.vertical, 16)
                    .foregroundStyle(.white)
                    .glassEffect(.regular.tint(.indigo).interactive(), in: .capsule)
                    .glassEffectID("fsrsDock", in: glassDockNamespace)
                }
                .buttonStyle(.plain)
            } else {
                HStack(spacing: 8) {
                    ForEach(FSRSRating.allCases) { rating in
                        let interval = previews[rating]?.intervalDescription ?? "—"
                        let tint = GlossiaTheme.ratingColor(for: rating)

                        Button {
                            rateCard(card, rating: rating)
                        } label: {
                            VStack(spacing: 3) {
                                Text(rating.title)
                                    .font(.subheadline.weight(.bold))
                                    .foregroundStyle(tint)
                                Text(interval)
                                    .font(GlossiaTheme.intervalFont)
                                    .foregroundStyle(.secondary)
                            }
                            .frame(maxWidth: .infinity)
                            .padding(.vertical, 12)
                            .glassEffect(.regular.tint(tint.opacity(0.14)).interactive(), in: .rect(cornerRadius: 18))
                            .glassEffectID("rating-\(rating.rawValue)", in: glassDockNamespace)
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.top, 10)
        .padding(.bottom, 16)
    }

    // MARK: - Session Complete

    private var sessionCompleteView: some View {
        VStack(spacing: 20) {
            Spacer()
            Image(systemName: "checkmark.seal.fill")
                .font(.system(size: 62))
                .foregroundStyle(.indigo)
                .symbolEffect(.bounce, value: completedCount)

            Text("Session Complete")
                .font(GlossiaTheme.editorialTitleFont(size: 28))

            Text("You reviewed \(completedCount) advanced English card\(completedCount == 1 ? "" : "s") using FSRS scheduling.")
                .font(.subheadline)
                .foregroundStyle(.secondary)
                .multilineTextAlignment(.center)
                .padding(.horizontal, 32)

            Button("Return to Glossia") {
                dismiss()
            }
            .buttonStyle(.glassProminent)
            .tint(.indigo)
            .padding(.top, 8)
            Spacer()
        }
    }

    // MARK: - Queue & Rating Logic

    private func buildQueue() {
        let now = Date()
        let filtered = allCards.filter { card in
            if let deckFilter, card.deck != deckFilter {
                return false
            }
            return dictionaryService.entryIfAvailableLocally(for: card.displayWord, context: modelContext) != nil
        }

        let due = filtered
            .filter { $0.isDue(at: now) }
            .sorted { lhs, rhs in
                if (lhs.fsrsState == .new) != (rhs.fsrsState == .new) {
                    return lhs.fsrsState != .new // Review due cards before new ones
                }
                return lhs.dueDate < rhs.dueDate
            }

        if !due.isEmpty {
            queue = Array(due.prefix(20))
        } else {
            queue = Array(filtered.sorted { $0.dueDate < $1.dueDate }.prefix(10))
        }
        currentIndex = 0
        completedCount = 0
        isRevealed = false
    }

    private func rateCard(_ card: StudyCard, rating: FSRSRating) {
        let now = Date()
        let result = engine.schedule(card: card.fsrsSnapshot, rating: rating, now: now)
        let usedDirection = activeDirection

        card.fsrsSnapshot = result.updatedCard
        card.lastDirectionRawValue = usedDirection.rawValue

        let log = ReviewLog(
            wordKey: card.wordKey,
            rating: rating,
            mode: usedDirection.rawValue,
            scheduledDays: result.updatedCard.scheduledDays,
            reviewedAt: now
        )
        modelContext.insert(log)
        try? modelContext.save()

        withAnimation(.spring(response: 0.35, dampingFraction: 0.85)) {
            isRevealed = false
            completedCount += 1

            // Re-queue lapsed/forgotten cards within the same session for immediate reinforcement.
            if rating == .again && queue.count < 30 {
                queue.append(card)
            }
            currentIndex += 1
        }
    }
}

private struct FlashcardLookupTarget: Identifiable {
    let id = UUID()
    let word: String
}
