import SwiftData
import SwiftUI

public enum AppTab: Hashable {
    case today
    case study
    case library
    case search
}

/// Root navigation shell adopting native iOS 26 Liquid Glass TabView with `.tabBarMinimizeBehavior(.onScrollDown)`
/// and a dedicated floating `Tab(role: .search)`.
public struct ContentView: View {
    @Binding public var deepLinkedWord: String?

    @Environment(\.modelContext) private var modelContext
    @Environment(DictionaryService.self) private var dictionaryService

    @State private var selectedTab: AppTab = .today
    @State private var deepLinkSheetItem: DeepLinkWordSheet?

    public init(deepLinkedWord: Binding<String?>) {
        self._deepLinkedWord = deepLinkedWord
    }

    public var body: some View {
        TabView(selection: $selectedTab) {
            Tab("Today", systemImage: "sun.max.fill", value: AppTab.today) {
                NavigationStack {
                    TodayView()
                }
            }

            Tab("Study", systemImage: "rectangle.stack.fill", value: AppTab.study) {
                NavigationStack {
                    StudyHubView()
                }
            }

            Tab("Library", systemImage: "books.vertical.fill", value: AppTab.library) {
                NavigationStack {
                    LibraryView()
                }
            }

            Tab(value: AppTab.search, role: .search) {
                NavigationStack {
                    SearchLexiconView()
                }
            }
        }
        .tabBarMinimizeBehavior(.onScrollDown)
        .tint(.indigo)
        .onAppear {
            dictionaryService.ensureSeedCardsExist(in: modelContext)
        }
        .onChange(of: deepLinkedWord) { _, newValue in
            guard let word = newValue, !word.isEmpty else { return }
            deepLinkSheetItem = DeepLinkWordSheet(word: word)
            deepLinkedWord = nil
        }
        .sheet(item: $deepLinkSheetItem) { item in
            LookupChainView(initialWord: item.word)
        }
    }
}

private struct DeepLinkWordSheet: Identifiable {
    let id = UUID()
    let word: String
}
