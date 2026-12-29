import Foundation

/// CEFR proficiency level for advanced English learners.
public enum CEFRLevel: String, Codable, CaseIterable, Sendable, Identifiable {
    case b2 = "B2"
    case c1 = "C1"
    case c2 = "C2"
    case general = "General"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .b2: return "B2 Upper-Int"
        case .c1: return "C1 Advanced"
        case .c2: return "C2 Mastery"
        case .general: return "Open Lexicon"
        }
    }
}

/// Curated deck categories bundled with Glossia plus user-saved online lookups.
public enum WordDeck: String, Codable, CaseIterable, Sendable, Identifiable {
    case c1c2Core = "C1–C2 Core"
    case academic = "Academic & Rhetoric"
    case grePrecision = "GRE & Nuance"
    case idiomatic = "Idiomatic & Register"
    case onlineSaved = "Saved Lookups"

    public var id: String { rawValue }

    public var subtitle: String {
        switch self {
        case .c1c2Core:
            return "High-leverage precision vocabulary for fluent reading & writing"
        case .academic:
            return "Analytical verbs, discourse markers, and scholarly prose"
        case .grePrecision:
            return "Subtle distinctions, formal register, and literary nuance"
        case .idiomatic:
            return "Natural phrasal usage, tone shifts, and figurative expressions"
        case .onlineSaved:
            return "Words discovered and saved via live English dictionary lookup"
        }
    }

    public var systemImage: String {
        switch self {
        case .c1c2Core: return "sparkles"
        case .academic: return "graduationcap"
        case .grePrecision: return "scope"
        case .idiomatic: return "quote.bubble"
        case .onlineSaved: return "globe"
        }
    }
}

public enum LexiconSource: String, Codable, Sendable {
    case curated = "Curated"
    case freeDictionaryAPI = "Free Dictionary API"
}

public struct WordSense: Codable, Hashable, Sendable, Identifiable {
    public let id: String
    public let partOfSpeech: String
    public let register: String?
    public let definition: String
    public let learnerParaphrase: String?
    public let examples: [String]
    public let synonyms: [String]
    public let antonyms: [String]

    public init(
        id: String = UUID().uuidString,
        partOfSpeech: String,
        register: String? = nil,
        definition: String,
        learnerParaphrase: String? = nil,
        examples: [String] = [],
        synonyms: [String] = [],
        antonyms: [String] = []
    ) {
        self.id = id
        self.partOfSpeech = partOfSpeech
        self.register = register
        self.definition = definition
        self.learnerParaphrase = learnerParaphrase
        self.examples = examples
        self.synonyms = synonyms
        self.antonyms = antonyms
    }
}

/// Explains subtle differences between the headword and near-synonyms in plain English.
public struct NuanceNote: Codable, Hashable, Sendable, Identifiable {
    public var id: String { comparedWord }
    public let comparedWord: String
    public let distinction: String

    public init(comparedWord: String, distinction: String) {
        self.comparedWord = comparedWord
        self.distinction = distinction
    }
}

/// Breaks down roots, prefixes, and historical development to build deep retention.
public struct WordEtymology: Codable, Hashable, Sendable {
    public let originLanguage: String
    public let rootBreakdown: String
    public let story: String

    public init(originLanguage: String, rootBreakdown: String, story: String) {
        self.originLanguage = originLanguage
        self.rootBreakdown = rootBreakdown
        self.story = story
    }
}

/// Complete monolingual English-to-English lexical entry.
public struct WordEntry: Codable, Hashable, Sendable, Identifiable {
    public var id: String { word.lowercased() }
    public let word: String
    public let phoneticUS: String
    public let phoneticUK: String
    public let audioURLUS: String?
    public let audioURLUK: String?
    public let cefr: CEFRLevel
    public let deck: WordDeck
    public let senses: [WordSense]
    public let nuances: [NuanceNote]
    public let collocations: [String]
    public let etymology: WordEtymology?
    public let wordFamily: [String]
    public let source: LexiconSource

    public init(
        word: String,
        phoneticUS: String,
        phoneticUK: String = "",
        audioURLUS: String? = nil,
        audioURLUK: String? = nil,
        cefr: CEFRLevel = .c1,
        deck: WordDeck = .c1c2Core,
        senses: [WordSense],
        nuances: [NuanceNote] = [],
        collocations: [String] = [],
        etymology: WordEtymology? = nil,
        wordFamily: [String] = [],
        source: LexiconSource = .curated
    ) {
        self.word = word
        self.phoneticUS = phoneticUS
        self.phoneticUK = phoneticUK.isEmpty ? phoneticUS : phoneticUK
        self.audioURLUS = audioURLUS
        self.audioURLUK = audioURLUK
        self.cefr = cefr
        self.deck = deck
        self.senses = senses
        self.nuances = nuances
        self.collocations = collocations
        self.etymology = etymology
        self.wordFamily = wordFamily
        self.source = source
    }

    public var primarySense: WordSense? { senses.first }

    public var primaryPartOfSpeech: String {
        primarySense?.partOfSpeech ?? "word"
    }

    public var primaryDefinition: String {
        primarySense?.definition ?? "No definition available."
    }

    public var primaryExample: String {
        senses.flatMap(\.examples).first ?? ""
    }

    public var allSynonyms: [String] {
        var seen = Set<String>()
        var result: [String] = []
        for syn in senses.flatMap(\.synonyms) {
            let key = syn.lowercased()
            if seen.insert(key).inserted {
                result.append(syn)
            }
        }
        return result
    }
}
