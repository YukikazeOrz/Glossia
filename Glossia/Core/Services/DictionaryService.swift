import Foundation
import Observation
import SwiftData

public enum DictionaryLookupError: LocalizedError, Sendable {
    case emptyQuery
    case notFound(String)
    case networkUnavailable

    public var errorDescription: String? {
        switch self {
        case .emptyQuery:
            return "Enter an English word to look up."
        case .notFound(let word):
            return "No English definition was found for \"\(word)\"."
        case .networkUnavailable:
            return "Unable to reach the online dictionary right now. Offline curated words remain available."
        }
    }
}

/// Manages the bundled offline C1/C2 lexicon, SwiftData cache, and free live English-to-English API lookup.
@MainActor
@Observable
public final class DictionaryService {
    public private(set) var curatedEntries: [WordEntry] = []
    public private(set) var recentLookups: [String] = []

    private var curatedIndex: [String: WordEntry] = [:]
    private var memoryCache: [String: WordEntry] = [:]
    private let session: URLSession

    public var knownCuratedWords: Set<String> {
        Set(curatedIndex.keys)
    }

    public init(bundle: Bundle = .main, session: URLSession = .shared) {
        self.session = session
        loadBundledLexicon(from: bundle)
    }

    public func loadBundledLexicon(from bundle: Bundle = .main) {
        guard let url = bundle.url(forResource: "SeedLexicon", withExtension: "json"),
              let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([WordEntry].self, from: data) else {
            curatedEntries = []
            curatedIndex = [:]
            return
        }

        curatedEntries = decoded
        curatedIndex = Dictionary(uniqueKeysWithValues: decoded.map { ($0.id, $0) })
    }

    /// Deterministic Word of the Day selected from the curated offline lexicon.
    public func wordOfTheDay(for date: Date = Date()) -> WordEntry? {
        guard !curatedEntries.isEmpty else { return nil }
        let dayOfYear = Calendar.current.ordinality(of: .day, in: .year, for: date) ?? 1
        let year = Calendar.current.component(.year, from: date)
        let index = abs(dayOfYear + year * 7) % curatedEntries.count
        return curatedEntries[index]
    }

    /// Fast local search across curated entries and in-memory cached lookups.
    public func searchLocal(query: String, deck: WordDeck? = nil) -> [WordEntry] {
        let trimmed = query.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let pool: [WordEntry]
        if let deck {
            pool = curatedEntries.filter { $0.deck == deck }
        } else {
            pool = curatedEntries
        }

        guard !trimmed.isEmpty else { return pool }

        return pool.filter { entry in
            entry.word.lowercased().contains(trimmed)
                || entry.primaryDefinition.lowercased().contains(trimmed)
                || entry.allSynonyms.contains(where: { $0.lowercased().contains(trimmed) })
                || entry.collocations.contains(where: { $0.lowercased().contains(trimmed) })
        }
        .sorted { lhs, rhs in
            let lPrefix = lhs.word.lowercased().hasPrefix(trimmed)
            let rPrefix = rhs.word.lowercased().hasPrefix(trimmed)
            if lPrefix != rPrefix { return lPrefix }
            return lhs.word.localizedCaseInsensitiveCompare(rhs.word) == .orderedAscending
        }
    }

    public func entryIfAvailableLocally(for word: String, context: ModelContext? = nil) -> WordEntry? {
        for candidate in TextTokenizer.lookupCandidates(for: word) {
            if let curated = curatedIndex[candidate] {
                return curated
            }
            if let cached = memoryCache[candidate] {
                return cached
            }
            if let context, let stored = fetchCachedRecord(wordKey: candidate, context: context)?.decodeEntry() {
                memoryCache[candidate] = stored
                return stored
            }
        }
        return nil
    }

    /// Looks up any English word: checks curated lexicon -> memory/SwiftData cache -> Free Dictionary API.
    public func lookup(word rawWord: String, context: ModelContext? = nil) async throws -> WordEntry {
        let candidates = TextTokenizer.lookupCandidates(for: rawWord)
        guard let primaryKey = candidates.first else {
            throw DictionaryLookupError.emptyQuery
        }

        // 1. Offline curated lexicon + local cache first.
        if let local = entryIfAvailableLocally(for: rawWord, context: context) {
            recordRecent(local.word)
            return local
        }

        // 2. Live lookup against Free Dictionary API (no API key required).
        var sawNetworkFailure = false
        for candidate in candidates {
            do {
                if let fetched = try await fetchFromFreeDictionaryAPI(word: candidate) {
                    memoryCache[fetched.id] = fetched
                    memoryCache[primaryKey] = fetched
                    if let context {
                        persistCache(entry: fetched, context: context)
                    }
                    recordRecent(fetched.word)
                    return fetched
                }
            } catch is URLError {
                sawNetworkFailure = true
                break
            } catch {
                continue
            }
        }

        if sawNetworkFailure {
            throw DictionaryLookupError.networkUnavailable
        }
        throw DictionaryLookupError.notFound(rawWord.trimmingCharacters(in: .whitespacesAndNewlines))
    }

    /// Seeds initial `StudyCard` records for the curated lexicon on first launch.
    public func ensureSeedCardsExist(in context: ModelContext) {
        let existingDescriptor = FetchDescriptor<StudyCard>()
        let existingCards = (try? context.fetch(existingDescriptor)) ?? []
        let existingKeys = Set(existingCards.map(\.wordKey))

        var insertedAny = false
        for entry in curatedEntries where !existingKeys.contains(entry.id) {
            let card = StudyCard(word: entry.word, deck: entry.deck, cefr: entry.cefr)
            context.insert(card)
            insertedAny = true
        }

        if insertedAny {
            try? context.save()
        }
    }

    /// Adds or bookmarks an entry (including online-discovered words) into the user's FSRS study deck.
    @discardableResult
    public func addToStudyDeck(entry: WordEntry, in context: ModelContext) -> StudyCard {
        let key = entry.id
        let descriptor = FetchDescriptor<StudyCard>(
            predicate: #Predicate<StudyCard> { $0.wordKey == key }
        )
        if let existing = try? context.fetch(descriptor).first {
            existing.isBookmarked = true
            try? context.save()
            return existing
        }

        let targetDeck: WordDeck = entry.source == .curated ? entry.deck : .onlineSaved
        let newCard = StudyCard(word: entry.word, deck: targetDeck, cefr: entry.cefr, isBookmarked: true)
        context.insert(newCard)
        if entry.source != .curated {
            persistCache(entry: entry, context: context)
        }
        try? context.save()
        return newCard
    }

    private func recordRecent(_ word: String) {
        recentLookups.removeAll { $0.caseInsensitiveCompare(word) == .orderedSame }
        recentLookups.insert(word, at: 0)
        if recentLookups.count > 16 {
            recentLookups.removeLast(recentLookups.count - 16)
        }
    }

    private func fetchCachedRecord(wordKey: String, context: ModelContext) -> CachedWordRecord? {
        let descriptor = FetchDescriptor<CachedWordRecord>(
            predicate: #Predicate<CachedWordRecord> { $0.wordKey == wordKey }
        )
        return try? context.fetch(descriptor).first
    }

    private func persistCache(entry: WordEntry, context: ModelContext) {
        guard let data = try? JSONEncoder().encode(entry) else { return }
        if let existing = fetchCachedRecord(wordKey: entry.id, context: context) {
            existing.payloadJSON = data
            existing.fetchedAt = Date()
            existing.lookupCount += 1
        } else {
            let record = CachedWordRecord(wordKey: entry.id, payloadJSON: data)
            context.insert(record)
        }
        try? context.save()
    }

    // MARK: - Free Dictionary API Integration

    private func fetchFromFreeDictionaryAPI(word: String) async throws -> WordEntry? {
        guard let encoded = word.addingPercentEncoding(withAllowedCharacters: .urlPathAllowed),
              let url = URL(string: "https://api.dictionaryapi.dev/api/v2/entries/en/\(encoded)") else {
            return nil
        }

        var request = URLRequest(url: url)
        request.timeoutInterval = 10
        request.setValue("Glossia-iOS/1.0 (Open Source)", forHTTPHeaderField: "User-Agent")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse else { return nil }
        if http.statusCode == 404 {
            return nil
        }
        guard (200..<300).contains(http.statusCode) else {
            return nil
        }

        let payloads = try JSONDecoder().decode([FreeDictionaryPayload].self, from: data)
        guard let first = payloads.first else { return nil }
        return Self.mapAPIPayload(first)
    }

    internal static func mapAPIPayload(_ payload: FreeDictionaryPayload) -> WordEntry {
        var phoneticUS = payload.phonetic ?? ""
        var phoneticUK = ""
        var audioUS: String?
        var audioUK: String?

        for item in payload.phonetics ?? [] {
            let audio = item.audio ?? ""
            let text = item.text ?? ""
            if audio.contains("-us") || audio.contains("_us") {
                audioUS = audio.isEmpty ? nil : audio
                if !text.isEmpty { phoneticUS = text }
            } else if audio.contains("-uk") || audio.contains("_uk") {
                audioUK = audio.isEmpty ? nil : audio
                if !text.isEmpty { phoneticUK = text }
            } else {
                if phoneticUS.isEmpty && !text.isEmpty { phoneticUS = text }
                if audioUS == nil && !audio.isEmpty { audioUS = audio }
            }
        }

        if phoneticUK.isEmpty {
            phoneticUK = phoneticUS
        }

        var senses: [WordSense] = []
        for meaning in payload.meanings {
            let groupSynonyms = meaning.synonyms ?? []
            let groupAntonyms = meaning.antonyms ?? []

            for (idx, def) in meaning.definitions.prefix(4).enumerated() {
                let mergedSynonyms = Array(Set((def.synonyms ?? []) + (idx == 0 ? groupSynonyms : []))).sorted()
                let mergedAntonyms = Array(Set((def.antonyms ?? []) + (idx == 0 ? groupAntonyms : []))).sorted()
                let examples = def.example.map { [$0] } ?? []

                senses.append(
                    WordSense(
                        id: "\(payload.word)-\(meaning.partOfSpeech)-\(idx)",
                        partOfSpeech: meaning.partOfSpeech,
                        register: nil,
                        definition: def.definition,
                        learnerParaphrase: nil,
                        examples: examples,
                        synonyms: Array(mergedSynonyms.prefix(8)),
                        antonyms: Array(mergedAntonyms.prefix(6))
                    )
                )
            }
        }

        let etymology: WordEtymology? = payload.origin.flatMap { originText in
            let cleaned = originText.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleaned.isEmpty else { return nil }
            return WordEtymology(originLanguage: "Historical Origin", rootBreakdown: payload.word, story: cleaned)
        }

        return WordEntry(
            word: payload.word,
            phoneticUS: phoneticUS.isEmpty ? "/\(payload.word)/" : phoneticUS,
            phoneticUK: phoneticUK.isEmpty ? "/\(payload.word)/" : phoneticUK,
            audioURLUS: audioUS,
            audioURLUK: audioUK,
            cefr: .general,
            deck: .onlineSaved,
            senses: senses.isEmpty
                ? [WordSense(partOfSpeech: "word", definition: "No English definition available.")]
                : senses,
            nuances: [],
            collocations: [],
            etymology: etymology,
            wordFamily: [],
            source: .freeDictionaryAPI
        )
    }
}

// MARK: - Free Dictionary API DTOs

struct FreeDictionaryPayload: Decodable {
    let word: String
    let phonetic: String?
    let phonetics: [PhoneticDTO]?
    let origin: String?
    let meanings: [MeaningDTO]

    struct PhoneticDTO: Decodable {
        let text: String?
        let audio: String?
    }

    struct MeaningDTO: Decodable {
        let partOfSpeech: String
        let definitions: [DefinitionDTO]
        let synonyms: [String]?
        let antonyms: [String]?
    }

    struct DefinitionDTO: Decodable {
        let definition: String
        let example: String?
        let synonyms: [String]?
        let antonyms: [String]?
    }
}
