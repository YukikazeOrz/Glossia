import SwiftData
import SwiftUI

/// Home dashboard highlighting the daily advanced English word, study momentum, and quick training entry points.
public struct TodayView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService
    @Environment(PronunciationService.self) private var pronunciationService

    @Query private var allCards: [StudyCard]
    @Query(sort: \ReviewLog.reviewedAt, order: .reverse) private var reviewLogs: [ReviewLog]

    @State private var showingFlashcards = false
    @State private var showingCloze = false
    @State private var lookupWordTarget: TodayLookupItem?

    public init() {}

    private var wordOfTheDay: WordEntry? {
        dictionaryService.wordOfTheDay()
    }

    private var dueCount: Int {
        let now = Date()
        return allCards.filter { $0.isDue(at: now) }.count
    }

    private var reviewedTodayCount: Int {
        let startOfDay = Calendar.current.startOfDay(for: Date())
        return reviewLogs.filter { $0.reviewedAt >= startOfDay }.count
    }

    private var streakDays: Int {
        Self.computeStreak(from: reviewLogs)
    }

    public var body: some View {
        ScrollView {
            VStack(alignment: .leading, spacing: 20) {
                momentumStrip
                if let daily = wordOfTheDay {
                    wordOfTheDayCard(daily)
                }
                quickActionsSection
                nuanceSpotlightSection
            }
            .padding(.horizontal, 18)
            .padding(.top, 8)
            .padding(.bottom, 36)
        }
        .background(GlossiaTheme.ambientBackdrop(accent: .indigo).ignoresSafeArea())
        .navigationTitle("Glossia")
        .fullScreenCover(isPresented: $showingFlashcards) {
            FlashcardSessionView()
        }
        .fullScreenCover(isPresented: $showingCloze) {
            ClozePracticeView()
        }
        .sheet(item: $lookupWordTarget) { target in
            LookupChainView(initialWord: target.word, trailOrigin: wordOfTheDay?.word)
        }
        .onAppear {
            syncWidget()
        }
        .onChange(of: reviewLogs.count) { _, _ in
            syncWidget()
        }
    }

    // MARK: - Momentum Strip

    private var momentumStrip: some View {
        GlassEffectContainer(spacing: 10) {
            HStack(spacing: 10) {
                GlassPillBadge("\(streakDays)d Streak", systemImage: "flame.fill", tint: .orange)
                GlassPillBadge("\(reviewedTodayCount) Today", systemImage: "checkmark.circle.fill", tint: .green)
                Spacer()
                GlassPillBadge("\(dueCount) Ready", systemImage: "rectangle.stack.fill", tint: .indigo)
            }
        }
    }

    // MARK: - Word of the Day Hero

    private func wordOfTheDayCard(_ entry: WordEntry) -> some View {
        EditorialCard(padding: 22, cornerRadius: GlossiaTheme.heroRadius) {
            VStack(alignment: .leading, spacing: 14) {
                HStack {
                    Text("WORD OF THE DAY")
                        .font(.caption2.weight(.bold))
                        .foregroundStyle(.indigo)
                        .tracking(1.0)
                    Spacer()
                    GlassPillBadge(entry.cefr.label, tint: GlossiaTheme.cefrColor(for: entry.cefr))
                }

                NavigationLink {
                    WordDetailView(entry: entry)
                } label: {
                    VStack(alignment: .leading, spacing: 6) {
                        Text(entry.word)
                            .font(GlossiaTheme.headwordFont(size: 36))
                            .foregroundStyle(.primary)

                        HStack(spacing: 8) {
                            Text(entry.primaryPartOfSpeech)
                                .font(.subheadline.italic())
                                .foregroundStyle(.secondary)
                            Text("•")
                                .foregroundStyle(.tertiary)
                            Text(entry.phoneticUS)
                                .font(GlossiaTheme.phoneticFont)
                                .foregroundStyle(.secondary)
                        }
                    }
                }
                .buttonStyle(.plain)

                TappableEnglishText(
                    entry.primaryDefinition,
                    excludedWord: entry.word,
                    knownVocabulary: dictionaryService.knownCuratedWords,
                    font: .body.weight(.medium)
                ) { tapped in
                    lookupWordTarget = TodayLookupItem(word: tapped)
                }

                if !entry.primaryExample.isEmpty {
                    TappableEnglishText(
                        "“\(entry.primaryExample)”",
                        excludedWord: entry.word,
                        knownVocabulary: dictionaryService.knownCuratedWords,
                        font: .subheadline.italic(),
                        foregroundColor: .secondary
                    ) { tapped in
                        lookupWordTarget = TodayLookupItem(word: tapped)
                    }
                }

                GlassEffectContainer(spacing: 10) {
                    HStack(spacing: 10) {
                        GlassActionPill(
                            "Listen US",
                            systemImage: "speaker.wave.2.fill",
                            tint: .indigo,
                            isActive: pronunciationService.isSpeaking && pronunciationService.activeAccent == .us
                        ) {
                            pronunciationService.speak(text: entry.word, accent: .us, audioURLString: entry.audioURLUS)
                        }

                        Spacer()

                        NavigationLink {
                            WordDetailView(entry: entry)
                        } label: {
                            HStack(spacing: 5) {
                                Text("Deep Dive")
                                    .font(.subheadline.weight(.semibold))
                                Image(systemName: "arrow.right")
                                    .font(.caption.weight(.bold))
                            }
                            .foregroundStyle(.indigo)
                            .padding(.horizontal, 14)
                            .padding(.vertical, 9)
                            .glassEffect(.regular.tint(.indigo.opacity(0.14)).interactive(), in: .capsule)
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 4)
            }
        }
    }

    // MARK: - Quick Actions

    private var quickActionsSection: some View {
        VStack(alignment: .leading, spacing: 12) {
            Text("Daily Practice")
                .font(.headline)

            HStack(spacing: 12) {
                Button {
                    showingFlashcards = true
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "rectangle.stack.badge.play")
                            .font(.title2)
                        Text("FSRS Review")
                            .font(.headline)
                        Text("Bidirectional cards")
                            .font(.caption)
                            .opacity(0.85)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.glassProminent)
                .tint(.indigo)

                Button {
                    showingCloze = true
                } label: {
                    VStack(alignment: .leading, spacing: 8) {
                        Image(systemName: "character.textbox")
                            .font(.title2)
                            .foregroundStyle(.teal)
                        Text("Cloze Drill")
                            .font(.headline)
                            .foregroundStyle(.primary)
                        Text("Recall in context")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }
                    .frame(maxWidth: .infinity, alignment: .leading)
                    .padding(.vertical, 8)
                }
                .buttonStyle(.glass)
            }
        }
    }

    // MARK: - Nuance Spotlight

    private var nuanceSpotlightSection: some View {
        let spotlightWords = dictionaryService.curatedEntries.filter { !$0.nuances.isEmpty }.prefix(4)

        return VStack(alignment: .leading, spacing: 12) {
            Text("Nuance Comparisons")
                .font(.headline)

            ForEach(Array(spotlightWords)) { entry in
                if let nuance = entry.nuances.first {
                    NavigationLink {
                        WordDetailView(entry: entry)
                    } label: {
                        EditorialCard(padding: 16, cornerRadius: 20) {
                            VStack(alignment: .leading, spacing: 6) {
                                HStack {
                                    Text(entry.word)
                                        .font(.system(.headline, design: .serif))
                                        .foregroundStyle(.primary)
                                    Text("vs.")
                                        .font(.caption.weight(.bold))
                                        .foregroundStyle(.tertiary)
                                    Text(nuance.comparedWord)
                                        .font(.system(.headline, design: .serif))
                                        .foregroundStyle(.indigo)
                                    Spacer()
                                    Image(systemName: "chevron.right")
                                        .font(.caption.weight(.semibold))
                                        .foregroundStyle(.tertiary)
                                }
                                Text(nuance.distinction)
                                    .font(.footnote)
                                    .foregroundStyle(.secondary)
                                    .lineLimit(2)
                            }
                        }
                    }
                    .buttonStyle(.plain)
                }
            }
        }
    }

    // MARK: - Helpers

    private func syncWidget() {
        guard let daily = wordOfTheDay else { return }
        WidgetSyncService.syncDailyWord(
            entry: daily,
            dueCount: dueCount,
            streakDays: streakDays
        )
    }

    public static func computeStreak(from logs: [ReviewLog], referenceDate: Date = Date()) -> Int {
        let calendar = Calendar.current
        let uniqueDays = Set(logs.map { calendar.startOfDay(for: $0.reviewedAt) })
        guard !uniqueDays.isEmpty else { return 0 }

        var cursor = calendar.startOfDay(for: referenceDate)
        if !uniqueDays.contains(cursor) {
            guard let yesterday = calendar.date(byAdding: .day, value: -1, to: cursor),
                  uniqueDays.contains(yesterday) else {
                return 0
            }
            cursor = yesterday
        }

        var streak = 0
        while uniqueDays.contains(cursor) {
            streak += 1
            guard let prev = calendar.date(byAdding: .day, value: -1, to: cursor) else { break }
            cursor = prev
        }
        return streak
    }
}

private struct TodayLookupItem: Identifiable {
    let id = UUID()
    let word: String
}
