import SwiftData
import SwiftUI

/// Interactive "rabbit-hole" lookup sheet allowing learners to tap words inside definitions
/// and step forward/backward along a Liquid Glass breadcrumb trail.
public struct LookupChainView: View {
    public let initialWord: String
    public let trailOrigin: String?

    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService

    @State private var trail: [String] = []
    @State private var resolvedEntries: [String: WordEntry] = [:]
    @State private var isLoading = false
    @State private var errorMessage: String?

    public init(initialWord: String, trailOrigin: String? = nil) {
        self.initialWord = initialWord
        self.trailOrigin = trailOrigin
    }

    private var currentWord: String {
        trail.last ?? initialWord
    }

    public var body: some View {
        NavigationStack {
            VStack(spacing: 0) {
                breadcrumbBar

                Group {
                    if isLoading {
                        VStack(spacing: 14) {
                            ProgressView()
                                .controlSize(.large)
                            Text("Looking up \"\(currentWord)\" in English…")
                                .font(.subheadline)
                                .foregroundStyle(.secondary)
                        }
                        .frame(maxWidth: .infinity, maxHeight: .infinity)
                    } else if let entry = resolvedEntries[currentWord.lowercased()] {
                        WordDetailView(entry: entry) { nextWord in
                            pushWord(nextWord)
                        }
                    } else if let errorMessage {
                        ContentUnavailableView {
                            Label("Word Not Found", systemImage: "text.magnifyingglass")
                        } description: {
                            Text(errorMessage)
                        } actions: {
                            if trail.count > 1 {
                                Button("Back to \"\(trail[trail.count - 2])\"") {
                                    jumpToIndex(trail.count - 2)
                                }
                                .buttonStyle(.glass)
                            }
                            Button("Retry") {
                                Task { await loadCurrentWord() }
                            }
                            .buttonStyle(.glassProminent)
                        }
                    } else {
                        Color.clear
                    }
                }
            }
            .navigationTitle("Chain Lookup")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarLeading) {
                    if trail.count > 1 {
                        Button {
                            jumpToIndex(trail.count - 2)
                        } label: {
                            Label("Step Back", systemImage: "chevron.backward")
                        }
                    }
                }

                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") {
                        dismiss()
                    }
                    .fontWeight(.semibold)
                }
            }
        }
        .task {
            if trail.isEmpty {
                if let origin = trailOrigin,
                   origin.caseInsensitiveCompare(initialWord) != .orderedSame {
                    trail = [origin, initialWord]
                    if let cachedOrigin = dictionaryService.entryIfAvailableLocally(for: origin, context: modelContext) {
                        resolvedEntries[origin.lowercased()] = cachedOrigin
                    }
                } else {
                    trail = [initialWord]
                }
            }
            await loadCurrentWord()
        }
    }

    private var breadcrumbBar: some View {
        ScrollViewReader { proxy in
            ScrollView(.horizontal, showsIndicators: false) {
                GlassEffectContainer(spacing: 6) {
                    HStack(spacing: 6) {
                        ForEach(Array(trail.enumerated()), id: \.offset) { index, item in
                            if index > 0 {
                                Image(systemName: "chevron.right")
                                    .font(.caption2.weight(.bold))
                                    .foregroundStyle(.tertiary)
                            }

                            let isCurrent = index == trail.count - 1
                            Button {
                                jumpToIndex(index)
                            } label: {
                                Text(item)
                                    .font(.caption.weight(isCurrent ? .bold : .medium))
                                    .foregroundStyle(isCurrent ? .indigo : .secondary)
                                    .padding(.horizontal, 12)
                                    .padding(.vertical, 7)
                                    .glassEffect(
                                        isCurrent
                                            ? .regular.tint(.indigo.opacity(0.16)).interactive()
                                            : .regular.interactive(),
                                        in: .capsule
                                    )
                            }
                            .buttonStyle(.plain)
                            .id(index)
                        }
                    }
                    .padding(.horizontal, 16)
                    .padding(.vertical, 10)
                }
            }
            .onChange(of: trail.count) { _, newCount in
                withAnimation(.snappy) {
                    proxy.scrollTo(newCount - 1, anchor: .trailing)
                }
            }
        }
    }

    private func pushWord(_ word: String) {
        let normalized = TextTokenizer.normalizeWord(word)
        guard !normalized.isEmpty else { return }
        if let existingIndex = trail.lastIndex(where: { $0.caseInsensitiveCompare(normalized) == .orderedSame }) {
            jumpToIndex(existingIndex)
            return
        }
        withAnimation(.snappy) {
            trail.append(normalized)
        }
        Task { await loadCurrentWord() }
    }

    private func jumpToIndex(_ index: Int) {
        guard index >= 0 && index < trail.count else { return }
        withAnimation(.snappy) {
            trail = Array(trail.prefix(index + 1))
        }
        Task { await loadCurrentWord() }
    }

    private func loadCurrentWord() async {
        let target = currentWord
        let key = target.lowercased()
        errorMessage = nil

        if resolvedEntries[key] != nil {
            return
        }

        isLoading = true
        defer { isLoading = false }

        do {
            let entry = try await dictionaryService.lookup(word: target, context: modelContext)
            resolvedEntries[key] = entry
            resolvedEntries[entry.id] = entry
        } catch {
            errorMessage = error.localizedDescription
        }
    }
}
