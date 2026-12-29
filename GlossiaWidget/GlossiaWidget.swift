import SwiftUI
import UIKit
import WidgetKit

struct GlossiaTimelineEntry: TimelineEntry {
    let date: Date
    let snapshot: DailyWordSnapshot
}

struct GlossiaTimelineProvider: TimelineProvider {
    func placeholder(in context: Context) -> GlossiaTimelineEntry {
        GlossiaTimelineEntry(date: Date(), snapshot: WidgetSnapshotStore.fallbackWords[0])
    }

    func getSnapshot(in context: Context, completion: @escaping (GlossiaTimelineEntry) -> Void) {
        let snapshot = WidgetSnapshotStore.load() ?? WidgetSnapshotStore.fallbackForDate()
        completion(GlossiaTimelineEntry(date: Date(), snapshot: snapshot))
    }

    func getTimeline(in context: Context, completion: @escaping (Timeline<GlossiaTimelineEntry>) -> Void) {
        let now = Date()
        let snapshot = WidgetSnapshotStore.load() ?? WidgetSnapshotStore.fallbackForDate(now)
        let entry = GlossiaTimelineEntry(date: now, snapshot: snapshot)
        let nextRefresh = Calendar.current.date(byAdding: .hour, value: 4, to: now) ?? now.addingTimeInterval(14_400)
        completion(Timeline(entries: [entry], policy: .after(nextRefresh)))
    }
}

struct GlossiaWidgetEntryView: View {
    @Environment(\.widgetFamily) private var family
    let entry: GlossiaTimelineEntry

    var body: some View {
        Group {
            switch family {
            case .systemSmall:
                smallLayout
            default:
                mediumLayout
            }
        }
        .widgetURL(GlossiaSharedConstants.wordDeepLink(for: entry.snapshot.word))
        .containerBackground(for: .widget) {
            LinearGradient(
                colors: [
                    Color.indigo.opacity(0.16),
                    Color(.systemBackground)
                ],
                startPoint: .topLeading,
                endPoint: .bottomTrailing
            )
        }
    }

    private var smallLayout: some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(entry.snapshot.cefrLevel)
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.indigo)
                    .padding(.horizontal, 7)
                    .padding(.vertical, 2)
                    .background(Capsule().fill(Color.indigo.opacity(0.14)))

                Spacer()

                Image(systemName: "book.pages.fill")
                    .font(.caption)
                    .foregroundStyle(.indigo.opacity(0.8))
            }

            Spacer(minLength: 2)

            Text(entry.snapshot.word)
                .font(.system(.title3, design: .serif).weight(.bold))
                .lineLimit(1)
                .minimumScaleFactor(0.75)

            Text(entry.snapshot.partOfSpeech)
                .font(.caption2.italic())
                .foregroundStyle(.secondary)

            Text(entry.snapshot.shortDefinition)
                .font(.caption2)
                .foregroundStyle(.secondary)
                .lineLimit(3)
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }

    private var mediumLayout: some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack(spacing: 6) {
                Text("WORD OF THE DAY")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.indigo)
                    .tracking(0.8)

                Text("• \(entry.snapshot.cefrLevel)")
                    .font(.caption2.weight(.bold))
                    .foregroundStyle(.secondary)

                Spacer()

                if entry.snapshot.dueCount > 0 {
                    Label("\(entry.snapshot.dueCount) due", systemImage: "rectangle.stack.fill")
                        .font(.caption2.weight(.semibold))
                        .foregroundStyle(.indigo)
                }
            }

            HStack(alignment: .firstTextBaseline, spacing: 8) {
                Text(entry.snapshot.word)
                    .font(.system(.title2, design: .serif).weight(.bold))
                    .lineLimit(1)
                    .minimumScaleFactor(0.8)

                Text(entry.snapshot.phonetic)
                    .font(.system(.caption, design: .monospaced))
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }

            Text(entry.snapshot.shortDefinition)
                .font(.footnote)
                .foregroundStyle(.primary)
                .lineLimit(2)

            if !entry.snapshot.exampleSentence.isEmpty {
                Text("“\(entry.snapshot.exampleSentence)”")
                    .font(.caption2.italic())
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
            }
        }
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .leading)
    }
}

struct GlossiaDailyWordWidget: Widget {
    let kind: String = "GlossiaDailyWordWidget"

    var body: some WidgetConfiguration {
        StaticConfiguration(kind: kind, provider: GlossiaTimelineProvider()) { entry in
            GlossiaWidgetEntryView(entry: entry)
        }
        .configurationDisplayName("Word of the Day")
        .description("Learn an advanced English word in English right from your Home Screen.")
        .supportedFamilies([.systemSmall, .systemMedium])
    }
}
