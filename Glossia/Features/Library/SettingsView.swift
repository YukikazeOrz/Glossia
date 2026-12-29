import SwiftData
import SwiftUI

/// App settings for FSRS retention tuning, accent preferences, and open-source project details.
public struct SettingsView: View {
    @Environment(\.dismiss) private var dismiss
    @Environment(\.modelContext) private var modelContext

    @Query private var allCards: [StudyCard]
    @Query private var reviewLogs: [ReviewLog]

    @AppStorage("glossia.fsrsRetention") private var targetRetention: Double = 0.90
    @AppStorage("glossia.defaultAccent") private var defaultAccentRaw: String = PronunciationAccent.us.rawValue
    @AppStorage("glossia.defaultDirection") private var defaultDirectionRaw: String = FlashcardDirection.mixed.rawValue

    @State private var confirmReset = false

    public init() {}

    public var body: some View {
        NavigationStack {
            Form {
                Section {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack {
                            Text("Target Retention")
                            Spacer()
                            Text("\(Int(targetRetention * 100))%")
                                .font(.subheadline.weight(.bold).monospacedDigit())
                                .foregroundStyle(.indigo)
                        }
                        Slider(value: $targetRetention, in: 0.80...0.95, step: 0.01)
                            .tint(.indigo)
                        Text("Higher retention schedules more frequent reviews; 90% is the FSRS sweet spot for long-term vocabulary.")
                            .font(.caption)
                            .foregroundStyle(.secondary)
                    }

                    Picker("Default Flashcard Mode", selection: $defaultDirectionRaw) {
                        ForEach(FlashcardDirection.allCases) { mode in
                            Text(mode.rawValue).tag(mode.rawValue)
                        }
                    }
                } header: {
                    Text("FSRS Spaced Repetition")
                }

                Section("Pronunciation") {
                    Picker("Preferred Accent", selection: $defaultAccentRaw) {
                        ForEach(PronunciationAccent.allCases) { accent in
                            Text(accent.displayName).tag(accent.rawValue)
                        }
                    }
                }

                Section("Data & Progress") {
                    LabeledContent("Tracked Vocabulary", value: "\(allCards.count)")
                    LabeledContent("Total Reviews", value: "\(reviewLogs.count)")

                    Button("Reset Learning Progress", role: .destructive) {
                        confirmReset = true
                    }
                }

                Section("About Glossia") {
                    LabeledContent("Version", value: "1.0.0")
                    LabeledContent("License", value: "MIT Open Source")
                    if let repoURL = URL(string: "https://github.com/YukikazeOrz/Glossia") {
                        Link(destination: repoURL) {
                            Label("GitHub Repository", systemImage: "chevron.left.forwardslash.chevron.right")
                        }
                    }
                }
            }
            .navigationTitle("Settings")
            .navigationBarTitleDisplayMode(.inline)
            .toolbar {
                ToolbarItem(placement: .topBarTrailing) {
                    Button("Done") { dismiss() }
                        .fontWeight(.semibold)
                }
            }
            .confirmationDialog(
                "Reset all FSRS schedules and review logs?",
                isPresented: $confirmReset,
                titleVisibility: .visible
            ) {
                Button("Reset Progress", role: .destructive) {
                    resetProgress()
                }
                Button("Cancel", role: .cancel) {}
            } message: {
                Text("Your curated and cached words remain available, but all review intervals and streaks will be cleared.")
            }
        }
    }

    private func resetProgress() {
        let now = Date()
        for card in allCards {
            card.fsrsSnapshot = FSRSCardSnapshot(dueDate: now)
            card.clozeAttemptCount = 0
            card.clozeCorrectCount = 0
        }
        for log in reviewLogs {
            modelContext.delete(log)
        }
        try? modelContext.save()
    }
}
