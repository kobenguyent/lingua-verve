import Foundation

// MARK: - Practice Lounge Domain Models (Spec 005 · Issue #8)

public enum PracticeLoungeGameKind: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case crossword
    case audioBingo
    case wordConnections
    case storyLounge

    public var id: String { rawValue }

    public var displayTitle: String {
        switch self {
        case .crossword: return "Mini Crossword"
        case .audioBingo: return "Audio Bingo"
        case .wordConnections: return "Connections"
        case .storyLounge: return "Story Lounge"
        }
    }

    public var eyebrowLabel: String {
        switch self {
        case .crossword: return "SPELLING · RECALL"
        case .audioBingo: return "LISTENING · REFLEX"
        case .wordConnections: return "MEANING · LOGIC"
        case .storyLounge: return "READING · HUMOR"
        }
    }

    public var baseXP: Int {
        switch self {
        case .crossword: return 35
        case .audioBingo: return 30
        case .wordConnections: return 40
        case .storyLounge: return 30
        }
    }

    public var systemImage: String {
        switch self {
        case .crossword: return "square.grid.3x3.topleft.filled"
        case .audioBingo: return "waveform.circle.fill"
        case .wordConnections: return "rectangle.grid.1x2.fill"
        case .storyLounge: return "book.pages.fill"
        }
    }
}

public enum PracticePaceMode: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case cozy        // Untimed, unlimited gentle hints, zero heart loss (default)
    case arcadeRush  // Optional 60s countdown in Audio Bingo + speed bonus XP

    public var id: String { rawValue }

    public var displayLabel: String {
        switch self {
        case .cozy: return "Cozy Pace"
        case .arcadeRush: return "Arcade Rush"
        }
    }
}

public enum PracticeContentSource: String, Codable, Hashable, Sendable {
    case curatedOffline
    case curriculumSynthesized
    case aiGenerated
}

// MARK: - Persisted Profile State

public struct SavedLoungeWord: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let word: String
    public let meaning: String
    public let savedAt: Date

    public init(
        id: String? = nil,
        languageId: String,
        word: String,
        meaning: String,
        savedAt: Date = Date()
    ) {
        let normLang = LearningLanguage.normalize(languageId)
        let trimmed = word.trimmingCharacters(in: .whitespacesAndNewlines)
        self.id = id ?? "\(normLang)::\(trimmed.lowercased())"
        self.languageId = normLang
        self.word = trimmed
        self.meaning = meaning.trimmingCharacters(in: .whitespacesAndNewlines)
        self.savedAt = savedAt
    }
}

public struct PracticeLoungeState: Codable, Equatable, Hashable, Sendable {
    public var dailyStampDateISO: String?
    public var dailyStampedGames: [String]
    public var paceMode: PracticePaceMode
    public var stealthMistakesEnabled: Bool
    public var savedLoungeWords: [SavedLoungeWord]
    public var completedPuzzleIds: [String]
    public var totalGamesPlayed: Int
    public var stealthWordClearCounts: [String: Int]

    public init(
        dailyStampDateISO: String? = nil,
        dailyStampedGames: [String] = [],
        paceMode: PracticePaceMode = .cozy,
        stealthMistakesEnabled: Bool = true,
        savedLoungeWords: [SavedLoungeWord] = [],
        completedPuzzleIds: [String] = [],
        totalGamesPlayed: Int = 0,
        stealthWordClearCounts: [String: Int] = [:]
    ) {
        self.dailyStampDateISO = dailyStampDateISO
        self.dailyStampedGames = dailyStampedGames
        self.paceMode = paceMode
        self.stealthMistakesEnabled = stealthMistakesEnabled
        self.savedLoungeWords = savedLoungeWords
        self.completedPuzzleIds = completedPuzzleIds
        self.totalGamesPlayed = totalGamesPlayed
        self.stealthWordClearCounts = stealthWordClearCounts
    }

    enum CodingKeys: String, CodingKey {
        case dailyStampDateISO
        case dailyStampedGames
        case paceMode
        case stealthMistakesEnabled
        case savedLoungeWords
        case completedPuzzleIds
        case totalGamesPlayed
        case stealthWordClearCounts
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.dailyStampDateISO = try c.decodeIfPresent(String.self, forKey: .dailyStampDateISO)
        self.dailyStampedGames = try c.decodeIfPresent([String].self, forKey: .dailyStampedGames) ?? []
        self.paceMode = try c.decodeIfPresent(PracticePaceMode.self, forKey: .paceMode) ?? .cozy
        self.stealthMistakesEnabled = try c.decodeIfPresent(Bool.self, forKey: .stealthMistakesEnabled) ?? true
        self.savedLoungeWords = try c.decodeIfPresent([SavedLoungeWord].self, forKey: .savedLoungeWords) ?? []
        self.completedPuzzleIds = try c.decodeIfPresent([String].self, forKey: .completedPuzzleIds) ?? []
        self.totalGamesPlayed = try c.decodeIfPresent(Int.self, forKey: .totalGamesPlayed) ?? 0
        self.stealthWordClearCounts = try c.decodeIfPresent([String: Int].self, forKey: .stealthWordClearCounts) ?? [:]
    }

    public func isStampedToday(_ kind: PracticeLoungeGameKind, todayISO: String) -> Bool {
        guard dailyStampDateISO == todayISO else { return false }
        return dailyStampedGames.contains(kind.rawValue)
    }

    public func stampedCountToday(todayISO: String) -> Int {
        guard dailyStampDateISO == todayISO else { return 0 }
        return PracticeLoungeGameKind.allCases.filter { dailyStampedGames.contains($0.rawValue) }.count
    }

    public func nextUnstampedGame(todayISO: String) -> PracticeLoungeGameKind {
        for kind in PracticeLoungeGameKind.allCases where !isStampedToday(kind, todayISO: todayISO) {
            return kind
        }
        return .crossword
    }
}

// MARK: - 1. Mini Crossword Models

public enum CrosswordDirection: String, Codable, Hashable, Sendable {
    case across
    case down
}

public struct CrosswordCoord: Codable, Equatable, Hashable, Sendable {
    public let row: Int
    public let col: Int

    public init(row: Int, col: Int) {
        self.row = row
        self.col = col
    }
}

public struct CrosswordClue: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let number: Int
    public let direction: CrosswordDirection
    public let row: Int
    public let col: Int
    public let answer: String
    public let displayWord: String
    public let clue: String
    public let spokenTarget: String
    public let isWeakWord: Bool
    public let mistakeRecordId: String?

    public init(
        id: String? = nil,
        number: Int,
        direction: CrosswordDirection,
        row: Int,
        col: Int,
        answer: String,
        displayWord: String,
        clue: String,
        spokenTarget: String,
        isWeakWord: Bool = false,
        mistakeRecordId: String? = nil
    ) {
        self.id = id ?? "\(number)-\(direction.rawValue)"
        self.number = number
        self.direction = direction
        self.row = row
        self.col = col
        self.answer = answer
        self.displayWord = displayWord
        self.clue = clue
        self.spokenTarget = spokenTarget
        self.isWeakWord = isWeakWord
        self.mistakeRecordId = mistakeRecordId
    }

    public var cells: [CrosswordCoord] {
        let count = answer.count
        return (0..<count).map { idx in
            CrosswordCoord(
                row: direction == .across ? row : row + idx,
                col: direction == .across ? col + idx : col
            )
        }
    }

    enum CodingKeys: String, CodingKey {
        case id, number, direction, row, col, answer, displayWord, clue, spokenTarget, isWeakWord, mistakeRecordId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let number = try c.decode(Int.self, forKey: .number)
        let direction = try c.decode(CrosswordDirection.self, forKey: .direction)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? "\(number)-\(direction.rawValue)"
        self.number = number
        self.direction = direction
        self.row = try c.decode(Int.self, forKey: .row)
        self.col = try c.decode(Int.self, forKey: .col)
        self.answer = try c.decode(String.self, forKey: .answer)
        self.displayWord = try c.decodeIfPresent(String.self, forKey: .displayWord) ?? self.answer
        self.clue = try c.decode(String.self, forKey: .clue)
        self.spokenTarget = try c.decodeIfPresent(String.self, forKey: .spokenTarget) ?? self.displayWord
        self.isWeakWord = try c.decodeIfPresent(Bool.self, forKey: .isWeakWord) ?? false
        self.mistakeRecordId = try c.decodeIfPresent(String.self, forKey: .mistakeRecordId)
    }
}

public struct CrosswordPuzzle: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let title: String
    public let subtitle: String
    public let rows: Int
    public let cols: Int
    public let grid: [[String?]]
    public let clues: [CrosswordClue]
    public let isKanaBoard: Bool
    public let kanaBank: [String]
    public let source: PracticeContentSource

    public init(
        id: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        title: String,
        subtitle: String,
        rows: Int,
        cols: Int,
        grid: [[String?]],
        clues: [CrosswordClue],
        isKanaBoard: Bool = false,
        kanaBank: [String] = [],
        source: PracticeContentSource = .curatedOffline
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.title = title
        self.subtitle = subtitle
        self.rows = rows
        self.cols = cols
        self.grid = grid
        self.clues = clues
        self.isKanaBoard = isKanaBoard
        self.kanaBank = kanaBank
        self.source = source
    }

    enum CodingKeys: String, CodingKey {
        case id, languageId, cefrLevel, title, subtitle, rows, cols, grid, clues, isKanaBoard, kanaBank, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.languageId = LearningLanguage.normalize(try c.decode(String.self, forKey: .languageId))
        self.cefrLevel = try c.decode(CEFRLevel.self, forKey: .cefrLevel)
        self.title = try c.decode(String.self, forKey: .title)
        self.subtitle = try c.decode(String.self, forKey: .subtitle)
        self.rows = try c.decode(Int.self, forKey: .rows)
        self.cols = try c.decode(Int.self, forKey: .cols)
        self.grid = try c.decode([[String?]].self, forKey: .grid)
        self.clues = try c.decode([CrosswordClue].self, forKey: .clues)
        self.isKanaBoard = try c.decodeIfPresent(Bool.self, forKey: .isKanaBoard) ?? (self.languageId == "japanese")
        self.kanaBank = try c.decodeIfPresent([String].self, forKey: .kanaBank) ?? []
        self.source = try c.decodeIfPresent(PracticeContentSource.self, forKey: .source) ?? .curatedOffline
    }
}

// MARK: - 2. Audio Vocab Bingo Models

public struct BingoTile: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let word: String
    public let spokenSentence: String
    public let meaning: String
    public let isWeakWord: Bool
    public let mistakeRecordId: String?

    public init(
        id: String,
        word: String,
        spokenSentence: String,
        meaning: String,
        isWeakWord: Bool = false,
        mistakeRecordId: String? = nil
    ) {
        self.id = id
        self.word = word
        self.spokenSentence = spokenSentence
        self.meaning = meaning
        self.isWeakWord = isWeakWord
        self.mistakeRecordId = mistakeRecordId
    }
}

public struct BingoBoard: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let title: String
    public let subtitle: String
    public let gridSize: Int
    public let tiles: [BingoTile]
    public let callerQueueIds: [String]
    public let source: PracticeContentSource

    public init(
        id: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        title: String,
        subtitle: String,
        gridSize: Int = 3,
        tiles: [BingoTile],
        callerQueueIds: [String],
        source: PracticeContentSource = .curriculumSynthesized
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.title = title
        self.subtitle = subtitle
        self.gridSize = gridSize
        self.tiles = tiles
        self.callerQueueIds = callerQueueIds
        self.source = source
    }

    public var weakWordCount: Int {
        tiles.filter(\.isWeakWord).count
    }
}

// MARK: - 3. Word Connections Models

public struct ConnectionsGroup: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let tier: Int
    public let title: String
    public let explanation: String
    public let words: [String]

    public init(
        id: String? = nil,
        tier: Int,
        title: String,
        explanation: String,
        words: [String]
    ) {
        self.id = id ?? "tier-\(tier)-\(title.lowercased().replacingOccurrences(of: " ", with: "-"))"
        self.tier = tier
        self.title = title
        self.explanation = explanation
        self.words = words
    }

    enum CodingKeys: String, CodingKey {
        case id, tier, title, explanation, words
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let tier = try c.decode(Int.self, forKey: .tier)
        let title = try c.decode(String.self, forKey: .title)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? "tier-\(tier)-\(title.lowercased().replacingOccurrences(of: " ", with: "-"))"
        self.tier = tier
        self.title = title
        self.explanation = try c.decode(String.self, forKey: .explanation)
        self.words = try c.decode([String].self, forKey: .words)
    }
}

public struct ConnectionsPuzzle: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let title: String
    public let subtitle: String
    public let groups: [ConnectionsGroup]
    public let source: PracticeContentSource

    public init(
        id: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        title: String,
        subtitle: String,
        groups: [ConnectionsGroup],
        source: PracticeContentSource = .curatedOffline
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.title = title
        self.subtitle = subtitle
        self.groups = groups
        self.source = source
    }

    enum CodingKeys: String, CodingKey {
        case id, languageId, cefrLevel, title, subtitle, groups, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.languageId = LearningLanguage.normalize(try c.decode(String.self, forKey: .languageId))
        self.cefrLevel = try c.decode(CEFRLevel.self, forKey: .cefrLevel)
        self.title = try c.decode(String.self, forKey: .title)
        self.subtitle = try c.decode(String.self, forKey: .subtitle)
        self.groups = try c.decode([ConnectionsGroup].self, forKey: .groups)
        self.source = try c.decodeIfPresent(PracticeContentSource.self, forKey: .source) ?? .curatedOffline
    }
}

public enum ConnectionsEvalResult: Equatable, Sendable {
    case matched(ConnectionsGroup)
    case oneAway
    case miss
}

// MARK: - 4. Story Lounge Models (Funny Graded Readings + Mad Libs)

public struct StoryGlossToken: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let text: String
    public let gloss: String
    public let baseWord: String
    public let isWeakWord: Bool

    public init(
        id: String? = nil,
        text: String,
        gloss: String,
        baseWord: String? = nil,
        isWeakWord: Bool = false
    ) {
        let cleaned = baseWord ?? text.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(CharacterSet(charactersIn: "„“«»「」。、！？")))
        self.id = id ?? UUID().uuidString
        self.text = text
        self.gloss = gloss
        self.baseWord = cleaned.isEmpty ? text : cleaned
        self.isWeakWord = isWeakWord
    }

    enum CodingKeys: String, CodingKey {
        case id, text, gloss, baseWord, isWeakWord
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let text = try c.decode(String.self, forKey: .text)
        let gloss = try c.decode(String.self, forKey: .gloss)
        let defaultBase = text.trimmingCharacters(in: CharacterSet.punctuationCharacters.union(CharacterSet(charactersIn: "„“«»「」。、！？")))
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        self.text = text
        self.gloss = gloss
        self.baseWord = try c.decodeIfPresent(String.self, forKey: .baseWord) ?? (defaultBase.isEmpty ? text : defaultBase)
        self.isWeakWord = try c.decodeIfPresent(Bool.self, forKey: .isWeakWord) ?? false
    }
}

public struct StoryCheckQuestion: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let question: String
    public let options: [String]
    public let correctIndex: Int
    public let culturalNote: String

    public init(
        id: String? = nil,
        question: String,
        options: [String],
        correctIndex: Int,
        culturalNote: String
    ) {
        self.id = id ?? UUID().uuidString
        self.question = question
        self.options = options
        self.correctIndex = correctIndex
        self.culturalNote = culturalNote
    }

    enum CodingKeys: String, CodingKey {
        case id, question, options, correctIndex, culturalNote
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? UUID().uuidString
        self.question = try c.decode(String.self, forKey: .question)
        self.options = try c.decode([String].self, forKey: .options)
        self.correctIndex = try c.decode(Int.self, forKey: .correctIndex)
        self.culturalNote = try c.decode(String.self, forKey: .culturalNote)
    }
}

public struct FunnyReadingEpisode: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let title: String
    public let englishTitle: String
    public let badge: String
    public let summary: String
    public let paragraphs: [[StoryGlossToken]]
    public let questions: [StoryCheckQuestion]
    public let source: PracticeContentSource

    public init(
        id: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        title: String,
        englishTitle: String,
        badge: String,
        summary: String,
        paragraphs: [[StoryGlossToken]],
        questions: [StoryCheckQuestion],
        source: PracticeContentSource = .curatedOffline
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.title = title
        self.englishTitle = englishTitle
        self.badge = badge
        self.summary = summary
        self.paragraphs = paragraphs
        self.questions = questions
        self.source = source
    }

    public var spokenFullText: String {
        let separator = languageId == "japanese" ? "" : " "
        return paragraphs
            .map { $0.map(\.text).joined(separator: separator) }
            .joined(separator: " ")
    }

    enum CodingKeys: String, CodingKey {
        case id, languageId, cefrLevel, title, englishTitle, badge, summary, paragraphs, questions, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.languageId = LearningLanguage.normalize(try c.decode(String.self, forKey: .languageId))
        self.cefrLevel = try c.decode(CEFRLevel.self, forKey: .cefrLevel)
        self.title = try c.decode(String.self, forKey: .title)
        self.englishTitle = try c.decode(String.self, forKey: .englishTitle)
        self.badge = try c.decode(String.self, forKey: .badge)
        self.summary = try c.decode(String.self, forKey: .summary)
        self.paragraphs = try c.decode([[StoryGlossToken]].self, forKey: .paragraphs)
        self.questions = try c.decode([StoryCheckQuestion].self, forKey: .questions)
        self.source = try c.decodeIfPresent(PracticeContentSource.self, forKey: .source) ?? .curatedOffline
    }
}

public struct MadLibChoice: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let word: String
    public let meaning: String

    public init(id: String? = nil, word: String, meaning: String) {
        self.id = id ?? word.lowercased()
        self.word = word
        self.meaning = meaning
    }

    enum CodingKeys: String, CodingKey {
        case id, word, meaning
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let word = try c.decode(String.self, forKey: .word)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? word.lowercased()
        self.word = word
        self.meaning = try c.decode(String.self, forKey: .meaning)
    }
}

public struct MadLibSlot: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let slotKey: String
    public let grammarRole: String
    public let choices: [MadLibChoice]

    public init(
        id: String? = nil,
        slotKey: String,
        grammarRole: String,
        choices: [MadLibChoice]
    ) {
        self.id = id ?? slotKey
        self.slotKey = slotKey
        self.grammarRole = grammarRole
        self.choices = choices
    }

    enum CodingKeys: String, CodingKey {
        case id, slotKey, grammarRole, choices
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        let slotKey = try c.decode(String.self, forKey: .slotKey)
        self.id = try c.decodeIfPresent(String.self, forKey: .id) ?? slotKey
        self.slotKey = slotKey
        self.grammarRole = try c.decode(String.self, forKey: .grammarRole)
        self.choices = try c.decode([MadLibChoice].self, forKey: .choices)
    }
}

public struct MadLibTemplate: Codable, Equatable, Hashable, Identifiable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let title: String
    public let subtitle: String
    public let slots: [MadLibSlot]
    public let targetTemplate: String
    public let englishTemplate: String
    public let source: PracticeContentSource

    public init(
        id: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        title: String,
        subtitle: String,
        slots: [MadLibSlot],
        targetTemplate: String,
        englishTemplate: String,
        source: PracticeContentSource = .curatedOffline
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.title = title
        self.subtitle = subtitle
        self.slots = slots
        self.targetTemplate = targetTemplate
        self.englishTemplate = englishTemplate
        self.source = source
    }

    enum CodingKeys: String, CodingKey {
        case id, languageId, cefrLevel, title, subtitle, slots, targetTemplate, englishTemplate, source
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.languageId = LearningLanguage.normalize(try c.decode(String.self, forKey: .languageId))
        self.cefrLevel = try c.decode(CEFRLevel.self, forKey: .cefrLevel)
        self.title = try c.decode(String.self, forKey: .title)
        self.subtitle = try c.decode(String.self, forKey: .subtitle)
        self.slots = try c.decode([MadLibSlot].self, forKey: .slots)
        self.targetTemplate = try c.decode(String.self, forKey: .targetTemplate)
        self.englishTemplate = try c.decode(String.self, forKey: .englishTemplate)
        self.source = try c.decodeIfPresent(PracticeContentSource.self, forKey: .source) ?? .curatedOffline
    }
}

public struct RenderedMadLibStory: Equatable, Sendable {
    public let targetText: String
    public let englishText: String

    public init(targetText: String, englishText: String) {
        self.targetText = targetText
        self.englishText = englishText
    }
}

// MARK: - Bundled Offline Catalog Container

public struct PracticeLoungeCatalog: Codable, Sendable {
    public let schemaVersion: Int
    public let crosswords: [CrosswordPuzzle]
    public let connections: [ConnectionsPuzzle]
    public let funnyReadings: [FunnyReadingEpisode]
    public let madLibs: [MadLibTemplate]

    public init(
        schemaVersion: Int = 1,
        crosswords: [CrosswordPuzzle] = [],
        connections: [ConnectionsPuzzle] = [],
        funnyReadings: [FunnyReadingEpisode] = [],
        madLibs: [MadLibTemplate] = []
    ) {
        self.schemaVersion = schemaVersion
        self.crosswords = crosswords
        self.connections = connections
        self.funnyReadings = funnyReadings
        self.madLibs = madLibs
    }
}
