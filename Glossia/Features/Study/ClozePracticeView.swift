import SwiftData
import SwiftUI
import UIKit

/// Active context fill-in-the-blank & spelling recall session generated from real English example sentences.
public struct ClozePracticeView: View {
    public let deckFilter: WordDeck?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService
    @Environment(PronunciationService.self) private var pronunciationService

    @Query private var allCards: [StudyCard]

    @State private var exercises: [(card: StudyCard, entry: WordEntry, exercise: ClozeExercise)] = []
    @State private var currentIndex = 0
    @State private var userAnswer = ""
    @State private var hintLevel = 0
    @State private var submissionState: SubmissionState = .answering
    @State private var correctCount = 0
    @State private var inspectEntry: WordEntry?

    @FocusState private var inputFocused: Bool

    private enum SubmissionState: Equatable {
        case answering
        case correct
        case revealed
    }

    public init(deckFilter: WordDeck? = nil) {
        self.deckFilter = deckFilter
    }

    private var currentItem: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)? {
        guard currentIndex < exercises.count else { return nil }
        return exercises[currentIndex]
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                if let item = currentItem {
                    VStack(spacing: 8) {
                        HStack {
                            Text("Exercise \(currentIndex + 1) of \(exercises.count)")
                                .font(.caption.weight(.semibold))
                                .foregroundStyle(.secondary)
                            Spacer()
                            GlassPillBadge("Score \(correctCount)/\(exercises.count)", systemImage: "checkmark.circle", tint: .teal)
                        }
                        ProgressView(value: Double(currentIndex), total: Double(max(exercises.count, 1)))
                            .tint(.teal)
                    }
                    .padding(.horizontal, 18)
                    .padding(.top, 8)

                    ScrollView {
                        VStack(spacing: 16) {
                            exerciseCard(item: item)
                            inputSection(item: item)
                        }
                        .padding(18)
                    }

                    bottomControlBar(item: item)
                } else {
                    completionView
                }
            }
            .background(GlossiaTheme.ambientBackdrop(accent: .teal).ignoresSafeArea())
            .navigationTitle("Cloze Context Drill")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    Button("Close") { dismiss() }
                }
            }
        }
        .sheet(item: $inspectEntry) { entry in
            NavigationStack {
                WordDetailView(entry: entry)
                    .toolbar {
                        ToolbarItem(placement: .topBarTrailing) {
                            Button("Done") { inspectEntry = nil }
                        }
                    }
            }
        }
        .onAppear {
            if exercises.isEmpty {
                buildExercises()
            }
            inputFocused = true
        }
    }

    private func exerciseCard(item: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)) -> some View {
        EditorialCard(padding: 20, cornerRadius: GlossiaTheme.heroRadius) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    GlassPillBadge(item.exercise.cefr.label, tint: GlossiaTheme.cefrColor(for: item.exercise.cefr))
                    Text(item.exercise.partOfSpeech)
                        .font(.subheadline.weight(.medium))
                        .foregroundStyle(.secondary)
                    Spacer()
                }

                Text(submissionState == .answering ? item.exercise.promptSentence : item.exercise.fullSentence)
                    .font(GlossiaTheme.editorialTitleFont(size: 21))
                    .lineSpacing(5)

                Divider()

                VStack(alignment: .leading, spacing: 4) {
                    Text("ENGLISH CLUE")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.teal)
                        .tracking(0.8)
                    Text(item.exercise.englishDefinition)
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }

                if hintLevel > 0 && submissionState == .answering {
                    HStack(spacing: 8) {
                        Image(systemName: "lightbulb.fill")
                            .foregroundStyle(.orange)
                        Text(item.exercise.maskedHint(level: hintLevel))
                            .font(GlossiaTheme.phoneticFont)
                            .foregroundStyle(.primary)
                    }
                    .padding(.horizontal, 12)
                    .padding(.vertical, 8)
                    .background(
                        RoundedRectangle(cornerRadius: 12, style: .continuous)
                            .fill(Color.orange.opacity(0.10))
                    )
                }
            }
        }
    }

    private func inputSection(item: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)) -> some View {
        VStack(alignment: .leading, spacing: 12) {
            TextField("Type the missing English word…", text: $userAnswer)
                .textInputAutocapitalization(.never)
                .autocorrectionDisabled()
                .submitLabel(.done)
                .focused($inputFocused)
                .disabled(submissionState != .answering)
                .font(.title3.weight(.semibold))
                .padding(.horizontal, 16)
                .padding(.vertical, 14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color(.secondarySystemGroupedBackground))
                )
                .overlay(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .strokeBorder(borderColor, lineWidth: 1.5)
                )
                .onSubmit {
                    if submissionState == .answering {
                        checkAnswer(for: item)
                    }
                }

            if submissionState == .correct {
                HStack(spacing: 10) {
                    Image(systemName: "checkmark.circle.fill")
                        .foregroundStyle(.green)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Spot on — \"\(item.exercise.expectedSurfaceForm)\"")
                            .font(.subheadline.weight(.bold))
                        Text(item.entry.phoneticUS)
                            .font(GlossiaTheme.phoneticFont)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Inspect") {
                        inspectEntry = item.entry
                    }
                    .buttonStyle(.glass)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.green.opacity(0.11))
                )
            } else if submissionState == .revealed {
                HStack(spacing: 10) {
                    Image(systemName: "sparkles")
                        .foregroundStyle(.orange)
                    VStack(alignment: .leading, spacing: 2) {
                        Text("Answer: \(item.exercise.expectedSurfaceForm)")
                            .font(.subheadline.weight(.bold))
                        Text("Headword: \(item.entry.word)  \(item.entry.phoneticUS)")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Button("Inspect") {
                        inspectEntry = item.entry
                    }
                    .buttonStyle(.glass)
                }
                .padding(14)
                .background(
                    RoundedRectangle(cornerRadius: 18, style: .continuous)
                        .fill(Color.orange.opacity(0.11))
                )
            }
        }
    }

    private var borderColor: Color {
        switch submissionState {
        case .answering: return Color.primary.opacity(0.12)
        case .correct: return .green
        case .revealed: return .orange
        }
    }

    private func bottomControlBar(item: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)) -> some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                if submissionState == .answering {
                    Button {
                        withAnimation(.snappy) {
                            hintLevel = min(hintLevel + 1, 2)
                        }
                    } label: {
                        Label("Hint", systemImage: "lightbulb")
                    }
                    .buttonStyle(.glass)

                    Button {
                        pronunciationService.speak(
                            text: item.exercise.expectedSurfaceForm,
                            accent: .us,
                            audioURLString: item.entry.audioURLUS
                        )
                    } label: {
                        Image(systemName: "speaker.wave.2.fill")
                    }
                    .buttonStyle(.glass)
                    .accessibilityLabel("Hear word pronunciation hint")

                    Spacer()

                    Button("Show") {
                        revealAnswer(for: item)
                    }
                    .buttonStyle(.glass)

                    Button("Check") {
                        checkAnswer(for: item)
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                    .disabled(userAnswer.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty)
                } else {
                    Button {
                        pronunciationService.speak(text: item.exercise.fullSentence, accent: .us)
                    } label: {
                        Label("Listen", systemImage: "waveform")
                    }
                    .buttonStyle(.glass)

                    Spacer()

                    Button {
                        advance()
                    } label: {
                        Label(
                            currentIndex + 1 < exercises.count ? "Next Exercise" : "Finish",
                            systemImage: "arrow.right"
                        )
                    }
                    .buttonStyle(.glassProminent)
                    .tint(.teal)
                }
            }
        }
        .padding(.horizontal, 18)
        .padding(.vertical, 14)
    }

    private var completionView: some View {
        VStack(spacing: 18) {
            Spacer()
            Image(systemName: "text.badge.checkmark")
                .font(.system(size: 58))
                .foregroundStyle(.teal)

            Text("Cloze Drill Complete")
                .font(GlossiaTheme.editorialTitleFont(size: 28))

            Text("You recalled \(correctCount) of \(exercises.count) words accurately in context.")
                .font(.subheadline)
                .foregroundStyle(.secondary)

            Button("Done") { dismiss() }
                .buttonStyle(.glassProminent)
                .tint(.teal)
            Spacer()
        }
    }

    // MARK: - Actions

    private func buildExercises() {
        let candidates = allCards.filter { card in
            if let deckFilter, card.deck != deckFilter { return false }
            return true
        }
        .shuffled()

        var built: [(StudyCard, WordEntry, ClozeExercise)] = []
        for card in candidates {
            guard let entry = dictionaryService.entryIfAvailableLocally(for: card.displayWord, context: modelContext),
                  let exercise = ClozeGenerator.generate(for: entry) else {
                continue
            }
            built.append((card, entry, exercise))
            if built.count >= 10 { break }
        }
        exercises = built
    }

    private func checkAnswer(for item: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)) {
        item.card.clozeAttemptCount += 1
        if item.exercise.isCorrectAnswer(userAnswer) {
            item.card.clozeCorrectCount += 1
            correctCount += 1
            withAnimation(.snappy) {
                submissionState = .correct
            }
            let log = ReviewLog(wordKey: item.card.wordKey, rating: .good, mode: "Cloze", scheduledDays: item.card.scheduledDays)
            modelContext.insert(log)
            try? modelContext.save()
        } else {
            withAnimation(.snappy) {
                hintLevel = min(hintLevel + 1, 2)
            }
        }
    }

    private func revealAnswer(for item: (card: StudyCard, entry: WordEntry, exercise: ClozeExercise)) {
        item.card.clozeAttemptCount += 1
        withAnimation(.snappy) {
            submissionState = .revealed
            userAnswer = item.exercise.expectedSurfaceForm
        }
        let log = ReviewLog(wordKey: item.card.wordKey, rating: .again, mode: "Cloze", scheduledDays: item.card.scheduledDays)
        modelContext.insert(log)
        try? modelContext.save()
    }

    private func advance() {
        withAnimation(.snappy) {
            currentIndex += 1
            userAnswer = ""
            hintLevel = 0
            submissionState = .answering
        }
        inputFocused = true
    }
}
