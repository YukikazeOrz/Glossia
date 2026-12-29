# Contributing to Glossia

Thank you for helping make **Glossia** a better free, open-source English-to-English learning app!

## Ways to Contribute

1. **Expand the Curated Lexicon (`Glossia/Resources/SeedLexicon.json`)**
   - Add high-value C1/C2, Academic, GRE, or Idiomatic English words.
   - Include authentic US/UK IPA phonetics, clear English definitions, a *"In Plain English"* paraphrase, 2 natural example sentences, at least 1 synonym nuance comparison, common collocations, and etymology.
   - Avoid translations in other languages — Glossia is strictly monolingual English-to-English!
2. **Improve UI & iOS 26 Liquid Glass Craft**
   - Follow Apple's iOS 26 Human Interface Guidelines: keep Liquid Glass on floating navigation/control layers and keep reading surfaces high-contrast and legible.
   - Always test both Light/Dark modes and **Reduce Transparency**.
3. **Core Engine & Tests**
   - Add or improve tests in `GlossiaTests/` for FSRS scheduling, lemmatization, cloze generation, or dictionary parsing.

## Development Workflow

```bash
brew install xcodegen
xcodegen generate
open Glossia.xcodeproj
```

Before opening a pull request:
- Validate `SeedLexicon.json` with `jq empty Glossia/Resources/SeedLexicon.json`.
- Run `xcodebuild test` (or `make test`) to confirm all unit tests pass on iOS 26 Simulator.
- Keep pull requests focused and include a clear summary (plus simulator screenshots for UI changes).
