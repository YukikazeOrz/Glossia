import Foundation

/// Shared constants and lightweight payload passed between the Glossia app and WidgetKit extension.
public enum GlossiaSharedConstants {
    public static let appGroupID = "group.org.glossia.app"
    public static let dailyWordKey = "glossia.widget.dailyWordSnapshot"
    public static let deepLinkScheme = "glossia"

    public static func wordDeepLink(for word: String) -> URL? {
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let encoded = trimmed.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed) else {
            return nil
        }
        return URL(string: "\(deepLinkScheme)://word/\(encoded)")
    }
}

public struct DailyWordSnapshot: Codable, Sendable, Equatable {
    public let word: String
    public let phonetic: String
    public let partOfSpeech: String
    public let cefrLevel: String
    public let shortDefinition: String
    public let exampleSentence: String
    public let dueCount: Int
    public let streakDays: Int
    public let updatedAt: Date

    public init(
        word: String,
        phonetic: String,
        partOfSpeech: String,
        cefrLevel: String,
        shortDefinition: String,
        exampleSentence: String,
        dueCount: Int,
        streakDays: Int,
        updatedAt: Date = Date()
    ) {
        self.word = word
        self.phonetic = phonetic
        self.partOfSpeech = partOfSpeech
        self.cefrLevel = cefrLevel
        self.shortDefinition = shortDefinition
        self.exampleSentence = exampleSentence
        self.dueCount = dueCount
        self.streakDays = streakDays
        self.updatedAt = updatedAt
    }
}

public enum WidgetSnapshotStore {
    private static var defaults: UserDefaults {
        UserDefaults(suiteName: GlossiaSharedConstants.appGroupID) ?? .standard
    }

    public static func save(_ snapshot: DailyWordSnapshot) {
        guard let data = try? JSONEncoder().encode(snapshot) else { return }
        defaults.set(data, forKey: GlossiaSharedConstants.dailyWordKey)
    }

    public static func load() -> DailyWordSnapshot? {
        guard let data = defaults.data(forKey: GlossiaSharedConstants.dailyWordKey) else { return nil }
        return try? JSONDecoder().decode(DailyWordSnapshot.self, from: data)
    }

    /// Deterministic fallback list used by WidgetKit before the app has written a snapshot.
    public static let fallbackWords: [DailyWordSnapshot] = [
        DailyWordSnapshot(
            word: "perspicacious",
            phonetic: "/ˌpɜː.spɪˈkeɪ.ʃəs/",
            partOfSpeech: "adjective",
            cefrLevel: "C2",
            shortDefinition: "Having a ready insight into and keen understanding of subtle or complex matters.",
            exampleSentence: "Her perspicacious remarks cut straight through months of bureaucratic ambiguity.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "ephemeral",
            phonetic: "/ɪˈfem.ər.əl/",
            partOfSpeech: "adjective",
            cefrLevel: "C1",
            shortDefinition: "Lasting for a very short time; transitory and soon fading from view.",
            exampleSentence: "Social media outrage is intense yet notoriously ephemeral.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "ubiquitous",
            phonetic: "/juːˈbɪk.wɪ.təs/",
            partOfSpeech: "adjective",
            cefrLevel: "C1",
            shortDefinition: "Present, appearing, or found everywhere at the same time.",
            exampleSentence: "Contactless payments have become ubiquitous across urban transit systems.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "equivocal",
            phonetic: "/ɪˈkwɪv.ə.kəl/",
            partOfSpeech: "adjective",
            cefrLevel: "C2",
            shortDefinition: "Open to more than one interpretation; deliberately ambiguous or uncertain.",
            exampleSentence: "The committee offered an equivocal response that pleased neither side.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "magnanimous",
            phonetic: "/mæɡˈnæn.ɪ.məs/",
            partOfSpeech: "adjective",
            cefrLevel: "C2",
            shortDefinition: "Generous or forgiving, especially toward a rival or someone less powerful.",
            exampleSentence: "In a magnanimous gesture after the match, she praised her opponent's composure.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "cogent",
            phonetic: "/ˈkoʊ.dʒənt/",
            partOfSpeech: "adjective",
            cefrLevel: "C2",
            shortDefinition: "Clear, logical, and compelling enough to persuade a skeptical listener.",
            exampleSentence: "He presented a cogent case for revising the curriculum around primary sources.",
            dueCount: 0,
            streakDays: 0
        ),
        DailyWordSnapshot(
            word: "ameliorate",
            phonetic: "/əˈmiː.li.ə.reɪt/",
            partOfSpeech: "verb",
            cefrLevel: "C2",
            shortDefinition: "To make an unsatisfactory or painful situation noticeably better.",
            exampleSentence: "Targeted urban tree planting can ameliorate extreme summer heat.",
            dueCount: 0,
            streakDays: 0
        )
    ]

    public static func fallbackForDate(_ date: Date = Date()) -> DailyWordSnapshot {
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let index = abs(dayOfYear) % fallbackWords.count
        return fallbackWords[index]
    }
}
