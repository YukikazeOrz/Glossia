import SwiftData
import SwiftUI

/// Dedicated Search tab designed for iOS 26's floating Liquid Glass `Tab(role: .search)`.
/// Combines instant offline search with free live English-to-English API lookup and local caching.
public struct SearchLexiconView: View {
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService

    @Query(sort: \CachedWordRecord.fetchedAt, order: .reverse) private var cachedRecords: [CachedWordRecord]

    @State private var query = ""
    @State private var liveResult: WordEntry?
    @State private var isSearchingLive = false
    @State private var liveError: String?
    @State private var selectedEntry: WordEntry?

    public init() {}

    private var trimmedQuery: String {
        query.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private var localMatches: [WordEntry] {
        dictionaryService.searchLocal(query: trimmedQuery)
    }

    public var body: some View {
        List {
            if !trimmedQuery.isEmpty {
                liveLookupSection
            }

            if trimmedQuery.isEmpty && !dictionaryService.recentLookups.isEmpty {
                Section("Recent Lookups") {
                    ForEach(dictionaryService.recentLookups.prefix(6), id: \.self) { recent in
                        Button {
                            query = recent
                            Task { await performLiveLookup(word: recent) }
                        } label: {
                            Label(recent, systemImage: "clock.arrow.trianglehead.counterclockwise.rotate.90")
                                .foregroundStyle(.primary)
                        }
                    }
                }
            }

            if trimmedQuery.isEmpty && !cachedRecords.isEmpty {
                Section("Cached Web Entries (Offline Ready)") {
                    ForEach(cachedRecords.prefix(8), id: \.wordKey) { record in
                        if let entry = record.decodeEntry() {
                            NavigationLink {
                                WordDetailView(entry: entry)
                            } label: {
                                wordRow(entry)
                            }
                        }
                    }
                }
            }

            Section(trimmedQuery.isEmpty ? "Curated C1–C2 Lexicon" : "Offline Matches (\(localMatches.count))") {
                if localMatches.isEmpty {
                    Text("No offline match for \"\(trimmedQuery)\". Tap Live English Lookup above to fetch from Free Dictionary API.")
                        .font(.footnote)
                        .foregroundStyle(.secondary)
                } else {
                    ForEach(localMatches) { entry in
                        NavigationLink {
                            WordDetailView(entry: entry)
                        } label: {
                            wordRow(entry)
                        }
                    }
                }
            }
        }
        .listStyle(.insetGrouped)
        .navigationTitle("Search")
        .searchable(text: $query, prompt: "Look up any English word…")
        .onSubmit(of: .search) {
            Task { await performLiveLookup(word: trimmedQuery) }
        }
        .onChange(of: query) { _, _ in
            liveResult = nil
            liveError = nil
        }
        .navigationDestination(item: $selectedEntry) { entry in
            WordDetailView(entry: entry)
        }
    }

    private var liveLookupSection: some View {
        Section("Live English Dictionary") {
            if isSearchingLive {
                HStack(spacing: 12) {
                    ProgressView()
                    Text("Searching Free Dictionary API for \"\(trimmedQuery)\"…")
                        .font(.subheadline)
                        .foregroundStyle(.secondary)
                }
            } else if let liveResult {
                NavigationLink {
                    WordDetailView(entry: liveResult)
                } label: {
                    wordRow(liveResult)
                }
            } else {
                Button {
                    Task { await performLiveLookup(word: trimmedQuery) }
                } label: {
                    HStack(spacing: 10) {
                        Image(systemName: "globe")
                            .foregroundStyle(.indigo)
                        VStack(alignment: .leading, spacing: 2) {
                            Text("Look up \"\(trimmedQuery)\" online")
                                .font(.subheadline.weight(.semibold))
                                .foregroundStyle(.primary)
                            Text("Free English-to-English lookup with automatic offline caching")
                                .font(.caption)
                                .foregroundStyle(.secondary)
                        }
                    }
                }

                if let liveError {
                    Text(liveError)
                        .font(.caption)
                        .foregroundStyle(.red)
                }
            }
        }
    }

    private func wordRow(_ entry: WordEntry) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.word)
                    .font(.system(.headline, design: .serif))
                Text(entry.primaryPartOfSpeech)
                    .font(.caption.italic())
                    .foregroundStyle(.secondary)
                Spacer()
                Text(entry.cefr.rawValue)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(GlossiaTheme.cefrColor(for: entry.cefr))
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(GlossiaTheme.cefrColor(for: entry.cefr).opacity(0.12)))
            }
            Text(entry.primaryDefinition)
                .font(.footnote)
                .foregroundStyle(.secondary)
                .lineLimit(2)
        }
        .padding(.vertical, 2)
    }

    private func performLiveLookup(word: String) async {
        let target = word.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !target.isEmpty else { return }

        isSearchingLive = true
        liveError = nil
        defer { isSearchingLive = false }

        do {
            let entry = try await dictionaryService.lookup(word: target, context: modelContext)
            liveResult = entry
            selectedEntry = entry
        } catch {
            liveError = error.localizedDescription
        }
    }
}
