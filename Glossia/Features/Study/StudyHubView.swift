import SwiftData
import SwiftUI

/// Central training hub to launch bidirectional FSRS flashcards or Cloze context spelling drills.
public struct StudyHubView: View {
    @Query private var allCards: [StudyCard]

    @AppStorage("glossia.fsrsRetention") private var targetRetention: Double = 0.90
    @AppStorage("glossia.defaultDirection") private var defaultDirectionRaw: String = FlashcardDirection.mixed.rawValue

    @State private var selectedDeck: WordDeck?
    @State private var showingFlashcards = false
    @State private var showingCloze = false

    public init() {}

    private var selectedDirection: FlashcardDirection {
        FlashcardDirection(rawValue: defaultDirectionRaw) ?? .mixed
    }

    private var filteredCards: [StudyCard] {
        guard let selectedDeck else { return allCards }
        return allCards.filter { $0.deck == selectedDeck }
    }

    private var dueCount: Int {
        let now = Date()
        return filteredCards.filter { $0.isDue(at: now) && $0.fsrsState != .new }.count
    }

    private var newCount: Int {
        filteredCards.filter { $0.fsrsState == .new }.count
    }

    private var masteredCount: Int {
        filteredCards.filter(\.isMastered).count
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                deckFilterStrip
                queueSummaryCard
                modeSelectorCard
                actionButtons
            }
            .padding(.horizontal, 18)
            .padding(.top, 10)
            .padding(.bottom, 32)
        }
        .background(GlossiaTheme.ambientBackdrop(accent: .indigo).ignoresSafeArea())
        .navigationTitle("Study")
        .fullScreenCover(isPresented: $showingFlashcards) {
            FlashcardSessionView(
                deckFilter: selectedDeck,
                directionMode: selectedDirection,
                targetRetention: targetRetention
            )
        }
        .fullScreenCover(isPresented: $showingCloze) {
            ClozePracticeView(deckFilter: selectedDeck)
        }
    }

    private var deckFilterStrip: some View {
        ScrollView(.horizontal, showsIndicators: false) {
            GlassEffectContainer(spacing: 8) {
                HStack(spacing: 8) {
                    deckPill(title: "All Decks", deck: nil)
                    ForEach(WordDeck.allCases) { deck in
                        deckPill(title: deck.rawValue, deck: deck)
                    }
                }
                .padding(.vertical, 4)
            }
        }
    }

    private func deckPill(title: String, deck: WordDeck?) -> some View {
        let isSelected = selectedDeck == deck
        return Button {
            withAnimation(.snappy) {
                selectedDeck = deck
            }
        } label: {
            Text(title)
                .font(.subheadline.weight(isSelected ? .bold : .medium))
                .foregroundStyle(isSelected ? .indigo : .primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 8)
                .glassEffect(
                    isSelected
                        ? .regular.tint(.indigo.opacity(0.18)).interactive()
                        : .regular.interactive(),
                    in: .capsule
                )
        }
        .buttonStyle(.plain)
    }

    private var queueSummaryCard: some View {
        EditorialCard(padding: 20, cornerRadius: GlossiaTheme.heroRadius) {
            VStack(alignment: .leading, spacing: 16) {
                HStack {
                    VStack(alignment: .leading, spacing: 4) {
                        Text(selectedDeck?.rawValue ?? "Complete Lexicon")
                            .font(GlossiaTheme.editorialTitleFont(size: 22))
                        Text(selectedDeck?.subtitle ?? "All curated advanced decks and saved live lookups")
                            .font(.footnote)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                }

                HStack(spacing: 12) {
                    metricTile(value: "\(dueCount)", label: "Due Now", tint: .orange)
                    metricTile(value: "\(newCount)", label: "New", tint: .indigo)
                    metricTile(value: "\(masteredCount)", label: "Mastered", tint: .green)
                }
            }
        }
    }

    private func metricTile(value: String, label: String, tint: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(value)
                .font(.title2.weight(.bold).monospacedDigit())
                .foregroundStyle(tint)
            Text(label)
                .font(.caption.weight(.medium))
                .foregroundStyle(.secondary)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(12)
        .background(
            RoundedRectangle(cornerRadius: GlossiaTheme.innerRadius, style: .continuous)
                .fill(tint.opacity(0.08))
        )
    }

    private var modeSelectorCard: some View {
        EditorialCard {
            VStack(alignment: .leading, spacing: 12) {
                Label("Flashcard Direction", systemImage: "arrow.left.arrow.right")
                    .font(.headline)

                Picker("Direction", selection: $defaultDirectionRaw) {
                    ForEach(FlashcardDirection.allCases) { mode in
                        Text(mode.rawValue).tag(mode.rawValue)
                    }
                }
                .pickerStyle(.segmented)

                Text(selectedDirection.shortDescription)
                    .font(.footnote)
                    .foregroundStyle(.secondary)
            }
        }
    }

    private var actionButtons: some View {
        VStack(spacing: 12) {
            Button {
                showingFlashcards = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Start FSRS Flashcards")
                            .font(.headline)
                        Text("Spaced repetition • \(Int(targetRetention * 100))% target retention")
                            .font(.caption)
                            .opacity(0.85)
                    }
                    Spacer()
                    Image(systemName: "play.fill")
                        .font(.title3)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glassProminent)
            .tint(.indigo)
            .disabled(filteredCards.isEmpty)

            Button {
                showingCloze = true
            } label: {
                HStack {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("Cloze Context & Spelling Drill")
                            .font(.headline)
                        Text("Fill in blanks from authentic example sentences")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    Image(systemName: "character.textbox")
                        .font(.title3)
                        .foregroundStyle(.teal)
                }
                .padding(.vertical, 8)
                .padding(.horizontal, 6)
                .frame(maxWidth: .infinity)
            }
            .buttonStyle(.glass)
            .disabled(filteredCards.isEmpty)
        }
    }
}
