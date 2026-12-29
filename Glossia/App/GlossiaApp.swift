import SwiftData
import SwiftUI

@main
public struct GlossiaApp: App {
    @State private var dictionaryService = DictionaryService()
    @State private var pronunciationService = PronunciationService()
    @State private var deepLinkedWord: String?

    private let modelContainer: ModelContainer

    public init() {
        do {
            let schema = Schema([
                StudyCard.self,
                ReviewLog.self,
                CachedWordRecord.self
            ])
            let configuration = ModelConfiguration(schema: schema, isStoredInMemoryOnly: false)
            self.modelContainer = try ModelContainer(for: schema, configurations: [configuration])
        } catch {
            fatalError("Failed to initialize SwiftData ModelContainer: \(error)")
        }
    }

    public var body: some Scene {
        WindowGroup {
            ContentView(deepLinkedWord: $deepLinkedWord)
                .environment(dictionaryService)
                .environment(pronunciationService)
                .onOpenURL { url in
                    switch DeepLinkRouter.parse(url) {
                    case .word(let word):
                        deepLinkedWord = word
                    case .study, .none:
                        break
                    }
                }
        }
        .modelContainer(modelContainer)
    }
}
