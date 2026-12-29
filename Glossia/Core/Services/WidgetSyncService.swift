import Foundation
import WidgetKit

/// Bridges the Glossia app state to the WidgetKit extension via the shared App Group container.
public enum WidgetSyncService {
    public static func syncDailyWord(
        entry: WordEntry,
        dueCount: Int,
        streakDays: Int
    ) {
        let snapshot = DailyWordSnapshot(
            word: entry.word,
            phonetic: entry.phoneticUS,
            partOfSpeech: entry.primaryPartOfSpeech,
            cefrLevel: entry.cefr.rawValue,
            shortDefinition: entry.primaryDefinition,
            exampleSentence: entry.primaryExample,
            dueCount: dueCount,
            streakDays: streakDays,
            updatedAt: Date()
        )
        WidgetSnapshotStore.save(snapshot)
        WidgetCenter.shared.reloadAllTimelines()
    }
}
