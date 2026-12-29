# Glossia

[![iOS CI](https://github.com/YukikazeOrz/Glossia/actions/workflows/ios-ci.yml/badge.svg)](https://github.com/YukikazeOrz/Glossia/actions/workflows/ios-ci.yml)
[![Platform](https://img.shields.io/badge/iOS-26%2B%20Liquid%20Glass-indigo)](https://developer.apple.com/design/human-interface-guidelines/)
[![License: MIT](https://img.shields.io/badge/License-MIT-green.svg)](LICENSE)

**Glossia** is a free, open-source iOS 26 application built for advanced English learners who want to think in English — learning English words *through English* rather than native-language translations.

> **Why "Glossia"?** From *gloss* — a concise explanation or annotation of an unfamiliar word. Instead of flattening nuanced English vocabulary into one-word translations, Glossia immerses you in crisp English definitions, synonym nuances, collocations, word roots, and spaced active recall.

---

## Key Features

### 1. Native iOS 26 Liquid Glass Experience
Designed around Apple's iOS 26 Human Interface Guidelines:
- **Content vs. Controls clarity**: Reading cards use crisp semantic surfaces and editorial New York serif typography, while navigation and interactive controls adopt true **Liquid Glass**.
- **Adaptive floating Tab Bar** with `.tabBarMinimizeBehavior(.onScrollDown)` and a dedicated floating **`Tab(role: .search)`** search orb.
- **Morphing Liquid Glass FSRS Dock** (`GlassEffectContainer` + `@Namespace` + `.glassEffectID`): tapping **Reveal Answer** fluidly morphs into the 4 FSRS rating buttons (**Again / Hard / Good / Easy**) with live interval previews.
- Full support for **Light / Dark Mode**, **Dynamic Type**, and **Reduce Transparency** accessibility.

### 2. Tap-Any-Word Rabbit-Hole Lookup (点词跳转查词)
- Every word inside English definitions, plain-English paraphrases, nuance notes, etymologies, and example sentences is **directly tappable**.
- Tapping an unfamiliar word opens a **Chain Lookup** sheet with an interactive **Liquid Glass breadcrumb trail** (`ephemeral › transient › fleeting`) so you can explore as deeply as you like and jump back to any step.
- Built-in English inflection lemmatization (`ameliorated → ameliorate`, `studies → study`, `running → run`).

### 3. Deep Monolingual Word Entries
- **Multi-sense English definitions** + *"In Plain English"* paraphrases
- **Synonym Nuance comparisons** (e.g., *ephemeral vs. transient*, *ameliorate vs. mitigate*, *ambivalent vs. indifferent*)
- **Common Collocations** (tap any collocation pill to hear it spoken aloud)
- **Etymology & Word Roots** (Latin, Greek, French, and Middle English breakdowns)
- **US & UK Pronunciation** via native audio URLs when available and offline `AVSpeechSynthesizer` fallback

### 4. Bidirectional FSRS v4.5 Spaced Repetition
- Pure Swift implementation of **FSRS v4.5** (Stability, Difficulty, Retrievability, configurable target retention 80%–95%).
- Supports **Word → English Definition**, **English Definition → Word**, and **Bidirectional Mix** study modes.
- Zero account required — all study state and review logs are persisted locally with **SwiftData**.

### 5. Context Cloze & Active Spelling Drills
- Automatically generates fill-in-the-blank exercises from authentic example sentences (handling inflected word forms).
- Progressive hints (letter mask, audio clue, English definition) and instant answer verification.

### 6. Offline-First Curated Lexicon + Free Live Lookup
- Ships with a curated **36-word C1/C2, Academic, GRE & Idiomatic** offline starter lexicon (`SeedLexicon.json`).
- Look up **any English word** live via the free, zero-API-key [Free Dictionary API](https://dictionaryapi.dev/), automatically cached offline in SwiftData.

### 7. Home Screen WidgetKit Extension
- **Word of the Day** widget in `systemSmall` and `systemMedium` sizes.
- Tapping the widget deep-links directly into the word's full entry (`glossia://word/<word>`).

---

## Project Architecture

```text
Glossia/
├── Glossia/
│   ├── App/                 # GlossiaApp, SwiftData setup, iOS 26 TabView shell
│   ├── Core/
│   │   ├── FSRS/            # Pure Swift FSRS v4.5 scheduler
│   │   ├── Models/          # WordEntry, StudyCard, ReviewLog, CachedWordRecord
│   │   ├── Services/        # DictionaryService, PronunciationService, ClozeGenerator, WidgetSyncService
│   │   └── Utilities/       # TextTokenizer, DeepLinkRouter
│   ├── DesignSystem/        # GlossiaTheme, LiquidGlassComponents
│   ├── Features/            # Today, Study (Flashcards & Cloze), Dictionary, Search, Library & Settings
│   └── Resources/           # SeedLexicon.json, Assets.xcassets, Info.plist
├── GlossiaShared/           # Shared App Group payload used by both App & WidgetKit
├── GlossiaWidget/           # Word of the Day WidgetKit extension
├── GlossiaTests/            # XCTest suite (FSRS, Tokenizer, Cloze, SeedLexicon)
└── project.yml              # XcodeGen specification (iOS 26.0)
```

---

## Getting Started

### Requirements
- **macOS 26** (or macOS with **Xcode 26+**)
- **iOS 26.0+ Simulator** or device
- [XcodeGen](https://github.com/yonaskolb/XcodeGen): `brew install xcodegen`

### Build & Run
```bash
git clone https://github.com/YukikazeOrz/Glossia.git
cd Glossia
make open
```

Or run unit tests from the command line:
```bash
make test
```

> **Note on Widget App Groups for physical devices:** Simulator builds work out of the box with zero signing configuration (`UserDefaults.standard` fallback). To sync live daily words with the Widget on a physical iPhone, enable the **App Groups** capability (`group.org.glossia.app`) for both the `Glossia` and `GlossiaWidget` targets using your Apple Developer Team in Xcode.

---

## Contributing

Contributions are warmly welcome — especially new C1/C2 curated entries in `Glossia/Resources/SeedLexicon.json`, UI refinements, FSRS enhancements, and tests! See [CONTRIBUTING.md](CONTRIBUTING.md) for guidelines.

## License

Released under the [MIT License](LICENSE).
