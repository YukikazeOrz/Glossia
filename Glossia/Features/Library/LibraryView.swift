import SwiftData
import SwiftUI

/// Browse vocabulary decks, saved bookmarks, mastery progress, and 7-day activity overview.
public struct LibraryView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService

    @Query private var allCards: [StudyCard]
    @Query(sort: \ReviewLog.reviewedAt, order: .reverse) private var reviewLogs: [ReviewLog]

    @State private var showingSettings = false

    public init() {}

    private var bookmarkedCards: [StudyCard] {
        allCards.filter(\.isBookmarked).sorted { $0.displayWord < $1.displayWord }
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                weeklyActivityCard
                decksSection
                if !bookmarkedCards.isEmpty {
                    bookmarksSection
                }
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 36)
        }
        .background(GlossiaTheme.ambientBackdrop(accent: .purple).ignoresSafeArea())
        .navigationTitle("Library")
        .toolbar {
            ToolbarItem(placement: .topBarTrailing) {
                Button {
                    showingSettings = true
                } label: {
                    Image(systemName: "gearshape")
                }
                .accessibilityLabel("Settings")
            }
        }
        .sheet(isPresented: $showingSettings) {
            SettingsView()
        }
    }

    // MARK: - 7-Day Activity

    private var weeklyActivityCard: some View {
        let dailyCounts = lastSevenDayCounts()
        let maxCount = max(dailyCounts.map(\.count).max() ?? 1, 1)
        let masteredTotal = allCards.filter(\.isMastered).count

        return EditorialCard(padding: 20, cornerRadius: GlossiaTheme.heroRadius) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    VStack(alignment: .leading, spacing: 2) {
                        Text("7-Day Retention Rhythm")
                            .font(.headline)
                        Text("\(masteredTotal) mastered • \(allCards.count) tracked words")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    Spacer()
                    GlassPillBadge("\(reviewLogs.count) Reviews", tint: .purple)
                }

                HStack(alignment: .bottom, spacing: 10) {
                    ForEach(dailyCounts, id: \.label) { day in
                        VStack(spacing: 6) {
                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                .fill(day.count > 0 ? Color.indigo : Color.primary.opacity(0.08))
                                .frame(height: max(10, CGFloat(day.count) / CGFloat(maxCount) * 64))
                            Text(day.label)
                                .font(.caption2.weight(.medium))
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity)
                    }
                }
                .frame(height: 86, alignment: .bottom)
            }
        }
    }

    // MARK: - Decks

    private var decksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Curated & Saved Decks")
                .font(.headline)

            ForEach(WordDeck.allCases) { deck in
                let cards = allCards.filter { $0.deck == deck }
                let mastered = cards.filter(\.isMastered).count
                let tint = GlossiaTheme.deckColor(for: deck)

                NavigationLink {
                    DeckWordListView(deck: deck)
                } label: {
                    EditorialCard(padding: 16, cornerRadius: 20) {
                        HStack(spacing: 14) {
                            Image(systemName: deck.systemImage)
                                .font(.title3.weight(.semibold))
                                .foregroundStyle(tint)
                                .frame(width: 42, height: 42)
                                .background(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .fill(tint.opacity(0.12))
                                )

                            VStack(alignment: .leading, spacing: 4) {
                                Text(deck.rawValue)
                                    .font(.headline)
                                    .foregroundStyle(.primary)
                                Text(deck.subtitle)
                                    .font(.caption)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }

                            Spacer()

                            VStack(alignment: .trailing, spacing: 2) {
                                Text("\(cards.count)")
                                    .font(.headline.monospacedDigit())
                                    .foregroundStyle(.primary)
                                Text("\(mastered) done")
                                    .font(.caption2)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
                .buttonStyle(.plain)
            }
        }
    }

    // MARK: - Bookmarks

    private var bookmarksSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Bookmarked Words (\(bookmarkedCards.count))")
                .font(.headline)

            ForEach(bookmarkedCards, id: \.wordKey) { card in
                if let entry = dictionaryService.entryIfAvailableLocally(for: card.displayWord, context: modelContext) {
                    NavigationLink {
                        WordDetailView(entry: entry)
                    } label: {
                        EditorialCard(padding: 14, cornerRadius: 18) {
                            HStack {
                                VStack(alignment: .leading, spacing: 3) {
                                    Text(entry.word)
                                        .font(.system(.headline, design: .serif))
                                        .foregroundStyle(.primary)
                                    Text(entry.primaryDefinition)
                                        .font(.caption)
                                        .foregroundStyle(.secondary)
                                        .lineLimit(1)
                                }
                                Spacer()
                                Image(systemName: "bookmark.fill")
                                    .font(.caption)
                                    .foregroundStyle(.indigo)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    private func lastSevenDayCounts() -> [(label: String, count: Int)] {
        let calendar = Calendar.current
        let today = calendar.startOfDay(for: Date())
        let formatter = DateFormatter()
        formatter.dateFormat = "E"

        return (0..<7).reversed().map { offset in
            guard let day = calendar.date(byAdding: .day, value: -offset, to: today),
                  let nextDay = calendar.date(byAdding: .day, value: 1, to: day) else {
                return ("", 0)
            }
            let count = reviewLogs.filter { $0.reviewedAt >= day && $0.reviewedAt < nextDay }.count
            return (String(formatter.string(from: day).prefix(2)), count)
        }
    }
}

/// Lists all entries within a chosen deck with direct jump into `WordDetailView` or deck study.
private struct DeckWordListView: View {
    let deck: WordDeck

    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService
    @Query private var allCards: [StudyCard]

    @State private var showingDeckStudy = false

    private var deckCards: [StudyCard] {
        allCards
            .filter { $0.deck == deck }
            .sorted { $0.displayWord.localizedCaseInsensitiveCompare($1.displayWord) == .orderedAscending }
    }

    var body: some View {
        List {
            if deckCards.isEmpty {
                ContentUnavailableView(
                    "No Words Yet",
                    systemImage: deck.systemImage,
                    description: Text("Words you look up online and bookmark will appear here.")
                )
            } else {
                ForEach(deckCards, id: \.wordKey) { card in
                    if let entry = dictionaryService.entryIfAvailableLocally(for: card.displayWord, context: modelContext) {
                        NavigationLink {
                            WordDetailView(entry: entry)
                        } label: {
                            VStack(alignment: .leading, spacing: 4) {
                                HStack {
                                    Text(entry.word)
                                        .font(.system(.headline, design: .serif))
                                    Text(entry.primaryPartOfSpeech)
                                        .font(.caption.italic())
                                        .foregroundStyle(.secondary)
                                    Spacer()
                                    if card.reps > 0 {
                                        Text("\(card.reps)x")
                                            .font(.caption2.monospacedDigit())
                                            .foregroundStyle(.tertiary)
                                    }
                                }
                                Text(entry.primaryDefinition)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                            .padding(.vertical, 2)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle(deck.rawValue)
        .toolbar {
            if !deckCards.isEmpty {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Study Deck") {
                        showingDeckStudy = true
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .fullScreenCover(isPresented: $showingDeckStudy) {
            FlashcardSessionView(deckFilter: deck)
        }
    }
}
