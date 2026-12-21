import Foundation

// MARK: - Playful Learning Domain Models (Spec 004: German A1–C2 · 72 Topics / 432 Lessons)

public enum PlayLessonKind: String, Codable, Sendable, CaseIterable, Hashable {
    case audioCloze      // Node 1: Listen & Tap
    case sentenceBuilder // Node 2: 3D Word-Bank Tiles + Scholar Owl Speech Bubble
    case storyEpisode    // Node 3: Branching DACH Dialogue
    case bonusChest      // Node 4: +50 XP Milestone Treasure Chest
    case vocabBlitz      // Node 5: 60s Tap-to-Match Speed Pairs
    case bossQuest       // Node 6: 3-Objective Roleplay Checkpoint

    public var displayLabel: String {
        switch self {
        case .audioCloze: return "Listen & Tap"
        case .sentenceBuilder: return "Sentence Builder"
        case .storyEpisode: return "Story Episode"
        case .bonusChest: return "Bonus Chest"
        case .vocabBlitz: return "60s Vocab Blitz"
        case .bossQuest: return "Boss Quest"
        }
    }
}

public enum PlayAvatarRarity: String, Codable, Sendable, CaseIterable, Hashable {
    case starter
    case rare
    case epic
    case legendary
    case mythic

    public var displayName: String {
        switch self {
        case .starter: return "Starter"
        case .rare: return "Rare"
        case .epic: return "Epic"
        case .legendary: return "Legendary"
        case .mythic: return "Mythic"
        }
    }
}

public enum PlayCompanionPerk: String, Codable, Sendable, CaseIterable, Hashable {
    case streakShield
    case treasureHunter
    case scholarsEye
    case comboGuardian
    case masteryCrown
    case polyglotSpark
    case mistakeSlayer
    case grandmasterAura

    public var title: String {
        switch self {
        case .streakShield: return "Streak Shield"
        case .treasureHunter: return "Treasure Hunter"
        case .scholarsEye: return "Scholar's Eye"
        case .comboGuardian: return "Combo Guardian"
        case .masteryCrown: return "Mastery Crown"
        case .polyglotSpark: return "Polyglot Spark"
        case .mistakeSlayer: return "Mistake Slayer"
        case .grandmasterAura: return "Grandmaster Aura"
        }
    }

    public var shortBadge: String {
        switch self {
        case .streakShield: return "1× Streak Freeze / wk"
        case .treasureHunter: return "+15 XP Chests & Finales"
        case .scholarsEye: return "Free 1st-Word Hint"
        case .comboGuardian: return "1st Slip Keeps Combo"
        case .masteryCrown: return "+15% XP on 3/3 Gold"
        case .polyglotSpark: return "+20 XP 2nd Language/day"
        case .mistakeSlayer: return "+50% XP Mistakes Bank"
        case .grandmasterAura: return "+15% B2–C2 XP + Aurora"
        }
    }

    public var detail: String {
        switch self {
        case .streakShield:
            return "Automatically protects your daily study streak once per week if you miss a day."
        case .treasureHunter:
            return "Grants +15 bonus XP every time you open a Topic Milestone Chest or Level Finale shrine."
        case .scholarsEye:
            return "Auto-reveals the first-word grammar hint in Active Recall & Write cards with zero penalty."
        case .comboGuardian:
            return "Absorbs your first wrong slip in each lesson so your combo streak stays intact."
        case .masteryCrown:
            return "Awards +15% skill XP on 3/3 Gold Master lessons and Boss Quests."
        case .polyglotSpark:
            return "Awards +20 bonus XP on your first completed lesson in a second language each day."
        case .mistakeSlayer:
            return "Boosts XP by +50% when clearing cards in the Practice Hub Mistakes Bank."
        case .grandmasterAura:
            return "Grants +15% XP on B2–C2 advanced lessons plus an exclusive Aurora glow on the Global Leaderboard."
        }
    }
}

public enum PlayAvatarFrameID: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case classic
    case flame
    case gold
    case diamond

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .classic: return "Classic Glass"
        case .flame: return "Solar Flame Ring"
        case .gold: return "Gold Mastery Halo"
        case .diamond: return "Diamond Prism Orbit"
        }
    }

    public var unlockSummary: String {
        switch self {
        case .classic: return "Included from day 1"
        case .flame: return "14-day study streak"
        case .gold: return "Gold League (5,000 XP) + 36 Gold 3/3 lessons"
        case .diamond: return "Diamond League (35,000 XP)"
        }
    }

    public var rarity: PlayAvatarRarity {
        switch self {
        case .classic: return .starter
        case .flame: return .rare
        case .gold: return .epic
        case .diamond: return .mythic
        }
    }
}

public enum PlayAvatarID: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    // 6 Free Starter Crests
    case owl
    case bridge
    case crown
    case fox
    case compass
    case feather

    // 8 Exclusive Studio Collector Medallions
    case flamePhoenix = "flame_phoenix"
    case vaultKeymaster = "vault_keymaster"
    case berlinOwl = "berlin_owl"
    case silverSentinel = "silver_sentinel"
    case goldLaureate = "gold_laureate"
    case kyotoKitsune = "kyoto_kitsune"
    case sapphireDragon = "sapphire_dragon"
    case diamondAstrolabe = "diamond_astrolabe"

    public var id: String { rawValue }

    public static var starterCases: [PlayAvatarID] {
        [.owl, .bridge, .crown, .fox, .compass, .feather]
    }

    public static var exclusiveCases: [PlayAvatarID] {
        [.flamePhoenix, .vaultKeymaster, .berlinOwl, .silverSentinel, .goldLaureate, .kyotoKitsune, .sapphireDragon, .diamondAstrolabe]
    }

    public var isExclusive: Bool {
        rarity != .starter
    }

    public var rarity: PlayAvatarRarity {
        switch self {
        case .owl, .bridge, .crown, .fox, .compass, .feather:
            return .starter
        case .flamePhoenix, .vaultKeymaster:
            return .rare
        case .berlinOwl, .silverSentinel, .goldLaureate, .kyotoKitsune:
            return .epic
        case .sapphireDragon:
            return .legendary
        case .diamondAstrolabe:
            return .mythic
        }
    }

    public var displayName: String {
        switch self {
        case .owl: return "Scholar Owl"
        case .bridge: return "Golden Gate"
        case .crown: return "Kaiser Crown"
        case .fox: return "Alpine Fox"
        case .compass: return "Polyglot Star"
        case .feather: return "Poet Quill"
        case .flamePhoenix: return "Flame Phoenix"
        case .vaultKeymaster: return "Vault Keymaster"
        case .berlinOwl: return "Berlin Owl"
        case .silverSentinel: return "Silver Sentinel"
        case .goldLaureate: return "Gold Laureate"
        case .kyotoKitsune: return "Kyoto Kitsune"
        case .sapphireDragon: return "Sapphire Dragon"
        case .diamondAstrolabe: return "Diamond Astrolabe"
        }
    }

    public var assetResourceName: String? {
        switch self {
        case .owl, .bridge, .crown, .fox, .compass, .feather:
            return nil
        case .flamePhoenix: return "avatar_flame_phoenix"
        case .vaultKeymaster: return "avatar_vault_keymaster"
        case .berlinOwl: return "avatar_berlin_owl"
        case .silverSentinel: return "avatar_silver_sentinel"
        case .goldLaureate: return "avatar_gold_laureate"
        case .kyotoKitsune: return "avatar_kyoto_kitsune"
        case .sapphireDragon: return "avatar_sapphire_dragon"
        case .diamondAstrolabe: return "avatar_diamond_astrolabe"
        }
    }

    public var perk: PlayCompanionPerk? {
        switch self {
        case .owl, .bridge, .crown, .fox, .compass, .feather:
            return nil
        case .flamePhoenix: return .streakShield
        case .vaultKeymaster: return .treasureHunter
        case .berlinOwl: return .scholarsEye
        case .silverSentinel: return .comboGuardian
        case .goldLaureate: return .masteryCrown
        case .kyotoKitsune: return .polyglotSpark
        case .sapphireDragon: return .mistakeSlayer
        case .diamondAstrolabe: return .grandmasterAura
        }
    }

    public var unlockSummary: String {
        switch self {
        case .owl, .bridge, .crown, .fox, .compass, .feather:
            return "Starter crest"
        case .flamePhoenix:
            return "14-day study streak + 2,000 Total XP"
        case .vaultKeymaster:
            return "Open 12 Topic Milestone Chests"
        case .berlinOwl:
            return "Clear A1 Finale + 30 Active Days + 5,000 XP"
        case .silverSentinel:
            return "Gold League (5,000 XP) + 25 Perfect 100% Lessons"
        case .goldLaureate:
            return "36 Gold 3/3 Lessons + Pass 1 Exam Arena Mock (≥70%)"
        case .kyotoKitsune:
            return "Earn 3,000+ XP in 2 different languages"
        case .sapphireDragon:
            return "Sapphire League (15,000 XP) + 60 Mistakes Cleared + 60 Active Days"
        case .diamondAstrolabe:
            return "Diamond League (35,000 XP) + B2+ Finale & Exam Pass + 120 Active Days"
        }
    }
}

public struct CollectorProgressSnapshot: Equatable, Sendable {
    public let isUnlocked: Bool
    public let progressFraction: Double
    public let progressLabel: String
    public let requirementSummary: String

    public init(
        isUnlocked: Bool,
        progressFraction: Double,
        progressLabel: String,
        requirementSummary: String
    ) {
        self.isUnlocked = isUnlocked
        self.progressFraction = max(0, min(1, progressFraction))
        self.progressLabel = progressLabel
        self.requirementSummary = requirementSummary
    }
}

public struct CollectorUnlockEvent: Equatable, Sendable, Identifiable {
    public let id: String
    public let avatarId: PlayAvatarID?
    public let frameId: PlayAvatarFrameID?
    public let title: String
    public let subtitle: String

    public init(
        id: String = UUID().uuidString,
        avatarId: PlayAvatarID? = nil,
        frameId: PlayAvatarFrameID? = nil,
        title: String,
        subtitle: String
    ) {
        self.id = id
        self.avatarId = avatarId
        self.frameId = frameId
        self.title = title
        self.subtitle = subtitle
    }
}

public enum LeagueTier: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case bronze
    case silver
    case gold
    case sapphire
    case diamond

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .bronze: return "Bronze"
        case .silver: return "Silver"
        case .gold: return "Gold"
        case .sapphire: return "Sapphire"
        case .diamond: return "Diamond"
        }
    }

    public var nextTier: LeagueTier? {
        switch self {
        case .bronze: return .silver
        case .silver: return .gold
        case .gold: return .sapphire
        case .sapphire: return .diamond
        case .diamond: return nil
        }
    }

    /// Minimum cumulative Lifetime XP required to attain this rank (science-backed multi-month CEFR curve).
    public var minTotalXP: Int {
        switch self {
        case .bronze:   return 0
        case .silver:   return 1_500
        case .gold:     return 5_000
        case .sapphire: return 15_000
        case .diamond:  return 35_000
        }
    }

    public var thresholdBadgeLabel: String {
        switch self {
        case .bronze:   return "0+ XP"
        case .silver:   return "1.5k+ XP"
        case .gold:     return "5k+ XP"
        case .sapphire: return "15k+ XP"
        case .diamond:  return "35k+ XP"
        }
    }

    /// Resolves the authoritative rank tier for a cumulative Lifetime XP amount.
    public static func tier(forTotalXP totalXP: Int) -> LeagueTier {
        let xp = max(0, totalXP)
        if xp >= LeagueTier.diamond.minTotalXP { return .diamond }
        if xp >= LeagueTier.sapphire.minTotalXP { return .sapphire }
        if xp >= LeagueTier.gold.minTotalXP { return .gold }
        if xp >= LeagueTier.silver.minTotalXP { return .silver }
        return .bronze
    }

    /// Computes full division (`III -> II -> I`), progress fraction, and XP remaining to next rank.
    public static func rankProgress(forTotalXP rawXP: Int) -> RankProgressSnapshot {
        let xp = max(0, rawXP)
        let current = tier(forTotalXP: xp)
        let floorXP = current.minTotalXP

        guard let next = current.nextTier else {
            let apexStep = 5_000
            let apexLevel = 1 + max(0, xp - floorXP) / apexStep
            let withinApex = (xp - floorXP) % apexStep
            return RankProgressSnapshot(
                tier: .diamond,
                divisionTitle: "Diamond · Apex Lv.\(apexLevel)",
                totalXP: xp,
                tierFloorXP: floorXP,
                nextTier: nil,
                nextTierXP: floorXP + apexLevel * apexStep,
                xpToNextTier: apexStep - withinApex,
                progressFraction: Double(withinApex) / Double(apexStep)
            )
        }

        let span = max(1, next.minTotalXP - floorXP)
        let gainedInTier = max(0, xp - floorXP)
        let fraction = min(1.0, Double(gainedInTier) / Double(span))
        let division: String
        if fraction >= (2.0 / 3.0) {
            division = "I"
        } else if fraction >= (1.0 / 3.0) {
            division = "II"
        } else {
            division = "III"
        }

        return RankProgressSnapshot(
            tier: current,
            divisionTitle: "\(current.displayName) \(division)",
            totalXP: xp,
            tierFloorXP: floorXP,
            nextTier: next,
            nextTierXP: next.minTotalXP,
            xpToNextTier: max(0, next.minTotalXP - xp),
            progressFraction: fraction
        )
    }
}

public struct RankProgressSnapshot: Equatable, Sendable {
    public let tier: LeagueTier
    public let divisionTitle: String
    public let totalXP: Int
    public let tierFloorXP: Int
    public let nextTier: LeagueTier?
    public let nextTierXP: Int
    public let xpToNextTier: Int
    public let progressFraction: Double
}

public enum TopicAccentTone: String, Codable, Sendable, CaseIterable, Hashable {
    case emerald
    case teal
    case sky
    case royal
    case gold
    case rose
}

// MARK: - Guidebook & Exercise Content

public struct GuidebookPhrase: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let german: String
    public let english: String
    public let grammarNote: String

    public init(id: String? = nil, german: String, english: String, grammarNote: String) {
        self.id = id ?? german
        self.german = german
        self.english = english
        self.grammarNote = grammarNote
    }
}

public struct TopicGuidebook: Codable, Equatable, Sendable, Hashable {
    public let conceptHeading: String
    public let plainExplanation: String
    public let highlightedTerms: [String]
    public let patternHeaders: [String]
    public let patternRows: [[String]]
    public let trapWrong: String
    public let trapRight: String
    public let trapReason: String
    public let pronunciationTip: String
    public let phrases: [GuidebookPhrase]
    public let visual: ExplanationVisual?

    public init(
        conceptHeading: String,
        plainExplanation: String,
        highlightedTerms: [String] = [],
        patternHeaders: [String],
        patternRows: [[String]],
        trapWrong: String,
        trapRight: String,
        trapReason: String,
        pronunciationTip: String,
        phrases: [GuidebookPhrase],
        visual: ExplanationVisual? = nil
    ) {
        self.conceptHeading = conceptHeading
        self.plainExplanation = plainExplanation
        self.highlightedTerms = highlightedTerms
        self.patternHeaders = patternHeaders
        self.patternRows = patternRows
        self.trapWrong = trapWrong
        self.trapRight = trapRight
        self.trapReason = trapReason
        self.pronunciationTip = pronunciationTip
        self.phrases = phrases
        self.visual = visual
    }
}

public struct PlayLessonNode: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let code: String
    public let title: String
    public let subtitle: String
    public let kind: PlayLessonKind

    public init(id: String, code: String, title: String, subtitle: String, kind: PlayLessonKind) {
        self.id = id
        self.code = code
        self.title = title
        self.subtitle = subtitle
        self.kind = kind
    }
}

public struct SentenceBuilderExercise: Codable, Equatable, Sendable, Hashable {
    public let promptEnglish: String
    public let grammarTip: String
    public let targetTokens: [String]
    public let distractors: [String]
    public let spokenGerman: String
    public let focusWordIndex: Int
    public let wordGlosses: [String: String]

    public init(
        promptEnglish: String,
        grammarTip: String,
        targetTokens: [String],
        distractors: [String],
        spokenGerman: String,
        focusWordIndex: Int = 1,
        wordGlosses: [String: String] = [:]
    ) {
        self.promptEnglish = promptEnglish
        self.grammarTip = grammarTip
        self.targetTokens = targetTokens
        self.distractors = distractors
        self.spokenGerman = spokenGerman
        self.focusWordIndex = focusWordIndex
        self.wordGlosses = wordGlosses
    }
}

public struct MatchBlitzPair: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let german: String
    public let english: String

    public init(id: String? = nil, german: String, english: String) {
        self.id = id ?? "\(german)|\(english)"
        self.german = german
        self.english = english
    }
}

public struct AudioClozeExercise: Codable, Equatable, Sendable, Hashable {
    public let spokenGerman: String
    public let translation: String
    /// Use `nil` entries to mark blank interactive slots.
    public let tokens: [String?]
    public let answers: [String]
    public let options: [String]

    public init(
        spokenGerman: String,
        translation: String,
        tokens: [String?],
        answers: [String],
        options: [String]
    ) {
        self.spokenGerman = spokenGerman
        self.translation = translation
        self.tokens = tokens
        self.answers = answers
        self.options = options
    }
}

public struct StoryChoiceOption: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let text: String
    public let isCorrect: Bool
    public let feedback: String

    public init(id: String? = nil, text: String, isCorrect: Bool, feedback: String) {
        self.id = id ?? text
        self.text = text
        self.isCorrect = isCorrect
        self.feedback = feedback
    }
}

public struct StoryStep: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let speaker: String?
    public let isLearner: Bool
    public let line: String?
    public let gloss: String?
    public let choicePrompt: String?
    public let options: [StoryChoiceOption]

    public init(
        id: String,
        speaker: String? = nil,
        isLearner: Bool = false,
        line: String? = nil,
        gloss: String? = nil,
        choicePrompt: String? = nil,
        options: [StoryChoiceOption] = []
    ) {
        self.id = id
        self.speaker = speaker
        self.isLearner = isLearner
        self.line = line
        self.gloss = gloss
        self.choicePrompt = choicePrompt
        self.options = options
    }
}

public struct StoryEpisodeExercise: Codable, Equatable, Sendable, Hashable {
    public let title: String
    public let locationTag: String
    public let steps: [StoryStep]

    public init(title: String, locationTag: String, steps: [StoryStep]) {
        self.title = title
        self.locationTag = locationTag
        self.steps = steps
    }
}

public struct BossQuestObjective: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let label: String
    public let keywords: [String]

    public init(id: String, label: String, keywords: [String]) {
        self.id = id
        self.label = label
        self.keywords = keywords
    }

    public func isSatisfied(by response: String) -> Bool {
        let lower = response.lowercased()
        return keywords.contains { kw in
            !kw.isEmpty && lower.contains(kw.lowercased())
        }
    }
}

public struct BossQuestExercise: Codable, Equatable, Sendable, Hashable {
    public let title: String
    public let scenario: String
    public let openingLine: String
    public let objectives: [BossQuestObjective]
    public let tacticChips: [String]
    public let replies: [String]

    public init(
        title: String,
        scenario: String,
        openingLine: String,
        objectives: [BossQuestObjective],
        tacticChips: [String],
        replies: [String]
    ) {
        self.title = title
        self.scenario = scenario
        self.openingLine = openingLine
        self.objectives = objectives
        self.tacticChips = tacticChips
        self.replies = replies
    }
}

public struct PlayTopicUnit: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let languageId: String
    public let level: CEFRLevel
    public let subStage: String
    public let topicNumber: Int
    public let title: String
    public let englishTitle: String
    public let accentTone: TopicAccentTone
    public let guidebook: TopicGuidebook
    public let lessons: [PlayLessonNode]
    public let builder: SentenceBuilderExercise
    public let matchPairs: [MatchBlitzPair]
    public let cloze: AudioClozeExercise
    public let story: StoryEpisodeExercise
    public let bossQuest: BossQuestExercise

    public init(
        id: String,
        languageId: String = "german",
        level: CEFRLevel,
        subStage: String,
        topicNumber: Int,
        title: String,
        englishTitle: String,
        accentTone: TopicAccentTone,
        guidebook: TopicGuidebook,
        lessons: [PlayLessonNode],
        builder: SentenceBuilderExercise,
        matchPairs: [MatchBlitzPair],
        cloze: AudioClozeExercise,
        story: StoryEpisodeExercise,
        bossQuest: BossQuestExercise
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.level = level
        self.subStage = subStage
        self.topicNumber = topicNumber
        self.title = title
        self.englishTitle = englishTitle
        self.accentTone = accentTone
        self.guidebook = guidebook
        self.lessons = lessons
        self.builder = builder
        self.matchPairs = matchPairs
        self.cloze = cloze
        self.story = story
        self.bossQuest = bossQuest
    }

    enum CodingKeys: String, CodingKey {
        case id, languageId, level, subStage, topicNumber, title, englishTitle
        case accentTone, guidebook, lessons, builder, matchPairs, cloze, story, bossQuest
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.languageId = LearningLanguage.normalize(try c.decodeIfPresent(String.self, forKey: .languageId) ?? "german")
        self.level = try c.decode(CEFRLevel.self, forKey: .level)
        self.subStage = try c.decode(String.self, forKey: .subStage)
        self.topicNumber = try c.decode(Int.self, forKey: .topicNumber)
        self.title = try c.decode(String.self, forKey: .title)
        self.englishTitle = try c.decode(String.self, forKey: .englishTitle)
        self.accentTone = try c.decode(TopicAccentTone.self, forKey: .accentTone)
        self.guidebook = try c.decode(TopicGuidebook.self, forKey: .guidebook)
        self.lessons = try c.decode([PlayLessonNode].self, forKey: .lessons)
        self.builder = try c.decode(SentenceBuilderExercise.self, forKey: .builder)
        self.matchPairs = try c.decode([MatchBlitzPair].self, forKey: .matchPairs)
        self.cloze = try c.decode(AudioClozeExercise.self, forKey: .cloze)
        self.story = try c.decode(StoryEpisodeExercise.self, forKey: .story)
        self.bossQuest = try c.decode(BossQuestExercise.self, forKey: .bossQuest)
    }
}

// MARK: - Persistent Play Profile, Daily Quests & Zero-Login Weekly League

public struct DailyQuestProgress: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public var title: String
    public var progress: Int
    public var goal: Int
    public var rewardXP: Int
    public var isCompleted: Bool

    public init(id: String, title: String, progress: Int = 0, goal: Int, rewardXP: Int, isCompleted: Bool = false) {
        self.id = id
        self.title = title
        self.progress = progress
        self.goal = goal
        self.rewardXP = rewardXP
        self.isCompleted = isCompleted
    }

    public static func defaultQuests() -> [DailyQuestProgress] {
        [
            DailyQuestProgress(id: "q_builder", title: "Complete 1 Sentence Builder", goal: 1, rewardXP: 25),
            DailyQuestProgress(id: "q_match", title: "Match 3+ pairs in Vocab Blitz", goal: 3, rewardXP: 30),
            DailyQuestProgress(id: "q_story", title: "Finish a Story Episode or Boss Quest", goal: 1, rewardXP: 40)
        ]
    }
}

public struct LeagueRival: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public var name: String
    public var avatarId: PlayAvatarID
    public var weeklyXP: Int
    public var cityTag: String

    public init(id: String, name: String, avatarId: PlayAvatarID, weeklyXP: Int, cityTag: String) {
        self.id = id
        self.name = name
        self.avatarId = avatarId
        self.weeklyXP = weeklyXP
        self.cityTag = cityTag
    }

    public static func defaultCohort() -> [LeagueRival] {
        [
            LeagueRival(id: "r1", name: "Markus Weber", avatarId: .crown, weeklyXP: 115, cityTag: "Berlin · A2"),
            LeagueRival(id: "r2", name: "Clara Laurent", avatarId: .feather, weeklyXP: 90, cityTag: "Zürich · A1"),
            LeagueRival(id: "r3", name: "Kenji Sato", avatarId: .compass, weeklyXP: 65, cityTag: "Tokyo · A1"),
            LeagueRival(id: "r4", name: "Sofia Rossi", avatarId: .fox, weeklyXP: 45, cityTag: "Milan · A1"),
            LeagueRival(id: "r5", name: "Jonas Lindqvist", avatarId: .bridge, weeklyXP: 30, cityTag: "Stockholm · A1"),
            LeagueRival(id: "r6", name: "Elena Morales", avatarId: .owl, weeklyXP: 15, cityTag: "Madrid · A1")
        ]
    }
}

public struct LeagueStandingRow: Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let rank: Int
    public let name: String
    public let avatarId: PlayAvatarID
    public let avatarFrameId: PlayAvatarFrameID
    public let weeklyXP: Int
    public let tag: String
    public let isCurrentUser: Bool

    public init(
        id: String,
        rank: Int,
        name: String,
        avatarId: PlayAvatarID,
        avatarFrameId: PlayAvatarFrameID = .classic,
        weeklyXP: Int,
        tag: String,
        isCurrentUser: Bool
    ) {
        self.id = id
        self.rank = rank
        self.name = name
        self.avatarId = avatarId
        self.avatarFrameId = avatarFrameId
        self.weeklyXP = weeklyXP
        self.tag = tag
        self.isCurrentUser = isCurrentUser
    }
}

public struct PlayProfileState: Codable, Equatable, Sendable {
    public var avatarId: PlayAvatarID
    public var avatarFrameId: PlayAvatarFrameID
    public var unlockedAvatarIds: [String]
    public var unlockedFrameIds: [String]
    public var dailyXPGoal: Int
    public var dailyXPEarned: Int
    public var lastPlayDateISO: String?
    public var weeklyXP: Int
    public var totalXP: Int
    public var xpByLanguage: [String: Int]
    public var currentStreak: Int
    public var perfectLessonCount: Int
    public var resolvedMistakesCount: Int
    public var lastStreakShieldWeekISO: String?
    public var firstLanguageStudiedToday: String?
    public var lastPolyglotBonusDateISO: String?
    public var hearts: Int
    public var completedLessonIds: [String]
    public var lessonSubStepProgress: [String: Int]
    public var activeSessionCheckpoints: [String: PlaySessionCheckpoint]
    public var activeStoryCheckpoints: [String: PlayStoryCheckpoint]
    public var activeQuestCheckpoints: [String: PlayQuestCheckpoint]
    public var recentPlayPromptKeys: [String]
    public var lessonSessionPlayCounts: [String: Int]
    public var claimedChestTopicIds: [String]
    public var claimedLevelFinaleRawValues: [String]
    public var unlockedLevelRawValues: [String]
    public var unlockedTopicIds: [String]
    public var dailyQuests: [DailyQuestProgress]
    public var leagueTier: LeagueTier
    public var leagueRivals: [LeagueRival]
    public var soundEffectsEnabled: Bool
    public var cloudLearnerId: String
    public var cloudWriteToken: String
    public var cloudRoomCode: String
    public var cloudSyncEnabled: Bool
    public var mistakesBank: [PlayMistakeRecord]
    public var listeningMutedUntil: Date?
    public var practiceLounge: PracticeLoungeState

    public static func generateWriteToken() -> String {
        "\(UUID().uuidString)\(UUID().uuidString)"
            .replacingOccurrences(of: "-", with: "")
            .lowercased()
    }

    public init(
        avatarId: PlayAvatarID = .owl,
        avatarFrameId: PlayAvatarFrameID = .classic,
        unlockedAvatarIds: [String] = [],
        unlockedFrameIds: [String] = [],
        dailyXPGoal: Int = 50,
        dailyXPEarned: Int = 0,
        lastPlayDateISO: String? = nil,
        weeklyXP: Int = 0,
        totalXP: Int = 0,
        xpByLanguage: [String: Int] = [:],
        currentStreak: Int = 0,
        perfectLessonCount: Int = 0,
        resolvedMistakesCount: Int = 0,
        lastStreakShieldWeekISO: String? = nil,
        firstLanguageStudiedToday: String? = nil,
        lastPolyglotBonusDateISO: String? = nil,
        hearts: Int = 5,
        completedLessonIds: [String] = [],
        lessonSubStepProgress: [String: Int] = [:],
        activeSessionCheckpoints: [String: PlaySessionCheckpoint] = [:],
        activeStoryCheckpoints: [String: PlayStoryCheckpoint] = [:],
        activeQuestCheckpoints: [String: PlayQuestCheckpoint] = [:],
        recentPlayPromptKeys: [String] = [],
        lessonSessionPlayCounts: [String: Int] = [:],
        claimedChestTopicIds: [String] = [],
        claimedLevelFinaleRawValues: [String] = [],
        unlockedLevelRawValues: [String] = [CEFRLevel.A1.rawValue],
        unlockedTopicIds: [String] = [],
        dailyQuests: [DailyQuestProgress] = DailyQuestProgress.defaultQuests(),
        leagueTier: LeagueTier = .bronze,
        leagueRivals: [LeagueRival] = LeagueRival.defaultCohort(),
        soundEffectsEnabled: Bool = true,
        cloudLearnerId: String = UUID().uuidString.lowercased(),
        cloudWriteToken: String = PlayProfileState.generateWriteToken(),
        cloudRoomCode: String = "global",
        cloudSyncEnabled: Bool = true,
        mistakesBank: [PlayMistakeRecord] = [],
        listeningMutedUntil: Date? = nil,
        practiceLounge: PracticeLoungeState = PracticeLoungeState()
    ) {
        self.avatarId = avatarId
        self.avatarFrameId = avatarFrameId
        self.unlockedAvatarIds = unlockedAvatarIds
        self.unlockedFrameIds = unlockedFrameIds
        self.dailyXPGoal = dailyXPGoal
        self.dailyXPEarned = dailyXPEarned
        self.lastPlayDateISO = lastPlayDateISO
        self.weeklyXP = weeklyXP
        self.totalXP = totalXP
        self.xpByLanguage = xpByLanguage
        self.currentStreak = currentStreak
        self.perfectLessonCount = perfectLessonCount
        self.resolvedMistakesCount = resolvedMistakesCount
        self.lastStreakShieldWeekISO = lastStreakShieldWeekISO
        self.firstLanguageStudiedToday = firstLanguageStudiedToday
        self.lastPolyglotBonusDateISO = lastPolyglotBonusDateISO
        self.hearts = hearts
        self.completedLessonIds = completedLessonIds
        self.lessonSubStepProgress = lessonSubStepProgress
        self.activeSessionCheckpoints = activeSessionCheckpoints
        self.activeStoryCheckpoints = activeStoryCheckpoints
        self.activeQuestCheckpoints = activeQuestCheckpoints
        self.recentPlayPromptKeys = recentPlayPromptKeys
        self.lessonSessionPlayCounts = lessonSessionPlayCounts
        self.claimedChestTopicIds = claimedChestTopicIds
        self.claimedLevelFinaleRawValues = claimedLevelFinaleRawValues
        self.unlockedLevelRawValues = unlockedLevelRawValues
        self.unlockedTopicIds = unlockedTopicIds
        self.dailyQuests = dailyQuests
        self.leagueTier = leagueTier
        self.leagueRivals = leagueRivals
        self.soundEffectsEnabled = soundEffectsEnabled
        self.cloudLearnerId = cloudLearnerId
        self.cloudWriteToken = cloudWriteToken
        self.cloudRoomCode = cloudRoomCode
        self.cloudSyncEnabled = cloudSyncEnabled
        self.mistakesBank = mistakesBank
        self.listeningMutedUntil = listeningMutedUntil
        self.practiceLounge = practiceLounge
    }

    enum CodingKeys: String, CodingKey {
        case avatarId, avatarFrameId, unlockedAvatarIds, unlockedFrameIds
        case dailyXPGoal, dailyXPEarned, lastPlayDateISO
        case weeklyXP, totalXP, xpByLanguage, currentStreak
        case perfectLessonCount, resolvedMistakesCount
        case lastStreakShieldWeekISO, firstLanguageStudiedToday, lastPolyglotBonusDateISO
        case hearts
        case completedLessonIds, lessonSubStepProgress, claimedChestTopicIds, claimedLevelFinaleRawValues
        case activeSessionCheckpoints, activeStoryCheckpoints, activeQuestCheckpoints
        case recentPlayPromptKeys, lessonSessionPlayCounts
        case unlockedLevelRawValues, unlockedTopicIds
        case dailyQuests, leagueTier, leagueRivals, soundEffectsEnabled
        case cloudLearnerId, cloudWriteToken, cloudRoomCode, cloudSyncEnabled
        case mistakesBank, listeningMutedUntil, practiceLounge
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.avatarId = try c.decodeIfPresent(PlayAvatarID.self, forKey: .avatarId) ?? .owl
        self.avatarFrameId = try c.decodeIfPresent(PlayAvatarFrameID.self, forKey: .avatarFrameId) ?? .classic
        self.unlockedAvatarIds = try c.decodeIfPresent([String].self, forKey: .unlockedAvatarIds) ?? []
        self.unlockedFrameIds = try c.decodeIfPresent([String].self, forKey: .unlockedFrameIds) ?? []
        self.dailyXPGoal = try c.decodeIfPresent(Int.self, forKey: .dailyXPGoal) ?? 50
        self.dailyXPEarned = try c.decodeIfPresent(Int.self, forKey: .dailyXPEarned) ?? 0
        self.lastPlayDateISO = try c.decodeIfPresent(String.self, forKey: .lastPlayDateISO)
        self.weeklyXP = try c.decodeIfPresent(Int.self, forKey: .weeklyXP) ?? 0
        self.totalXP = try c.decodeIfPresent(Int.self, forKey: .totalXP) ?? 0
        self.xpByLanguage = try c.decodeIfPresent([String: Int].self, forKey: .xpByLanguage) ?? [:]
        self.currentStreak = try c.decodeIfPresent(Int.self, forKey: .currentStreak) ?? 0
        self.perfectLessonCount = try c.decodeIfPresent(Int.self, forKey: .perfectLessonCount) ?? 0
        self.resolvedMistakesCount = try c.decodeIfPresent(Int.self, forKey: .resolvedMistakesCount) ?? 0
        self.lastStreakShieldWeekISO = try c.decodeIfPresent(String.self, forKey: .lastStreakShieldWeekISO)
        self.firstLanguageStudiedToday = try c.decodeIfPresent(String.self, forKey: .firstLanguageStudiedToday)
        self.lastPolyglotBonusDateISO = try c.decodeIfPresent(String.self, forKey: .lastPolyglotBonusDateISO)
        self.hearts = try c.decodeIfPresent(Int.self, forKey: .hearts) ?? 5
        self.completedLessonIds = try c.decodeIfPresent([String].self, forKey: .completedLessonIds) ?? []
        self.lessonSubStepProgress = try c.decodeIfPresent([String: Int].self, forKey: .lessonSubStepProgress) ?? [:]
        self.activeSessionCheckpoints = try c.decodeIfPresent([String: PlaySessionCheckpoint].self, forKey: .activeSessionCheckpoints) ?? [:]
        self.activeStoryCheckpoints = try c.decodeIfPresent([String: PlayStoryCheckpoint].self, forKey: .activeStoryCheckpoints) ?? [:]
        self.activeQuestCheckpoints = try c.decodeIfPresent([String: PlayQuestCheckpoint].self, forKey: .activeQuestCheckpoints) ?? [:]
        self.recentPlayPromptKeys = try c.decodeIfPresent([String].self, forKey: .recentPlayPromptKeys) ?? []
        self.lessonSessionPlayCounts = try c.decodeIfPresent([String: Int].self, forKey: .lessonSessionPlayCounts) ?? [:]
        self.claimedChestTopicIds = try c.decodeIfPresent([String].self, forKey: .claimedChestTopicIds) ?? []
        self.claimedLevelFinaleRawValues = try c.decodeIfPresent([String].self, forKey: .claimedLevelFinaleRawValues) ?? []
        self.unlockedLevelRawValues = try c.decodeIfPresent([String].self, forKey: .unlockedLevelRawValues) ?? [CEFRLevel.A1.rawValue]
        self.unlockedTopicIds = try c.decodeIfPresent([String].self, forKey: .unlockedTopicIds) ?? []
        self.dailyQuests = try c.decodeIfPresent([DailyQuestProgress].self, forKey: .dailyQuests) ?? DailyQuestProgress.defaultQuests()
        self.leagueTier = try c.decodeIfPresent(LeagueTier.self, forKey: .leagueTier) ?? .bronze
        self.leagueRivals = try c.decodeIfPresent([LeagueRival].self, forKey: .leagueRivals) ?? LeagueRival.defaultCohort()
        self.soundEffectsEnabled = try c.decodeIfPresent(Bool.self, forKey: .soundEffectsEnabled) ?? true
        self.cloudLearnerId = try c.decodeIfPresent(String.self, forKey: .cloudLearnerId) ?? UUID().uuidString.lowercased()
        self.cloudWriteToken = try c.decodeIfPresent(String.self, forKey: .cloudWriteToken) ?? PlayProfileState.generateWriteToken()
        self.cloudRoomCode = try c.decodeIfPresent(String.self, forKey: .cloudRoomCode) ?? "global"
        self.cloudSyncEnabled = try c.decodeIfPresent(Bool.self, forKey: .cloudSyncEnabled) ?? true
        self.mistakesBank = try c.decodeIfPresent([PlayMistakeRecord].self, forKey: .mistakesBank) ?? []
        self.listeningMutedUntil = try c.decodeIfPresent(Date.self, forKey: .listeningMutedUntil)
        self.practiceLounge = try c.decodeIfPresent(PracticeLoungeState.self, forKey: .practiceLounge) ?? PracticeLoungeState()
    }
}

// MARK: - Placement & Jump-Ahead Checkpoint Test Models

public enum PlayJumpTestTarget: Identifiable, Hashable, Sendable {
    case level(CEFRLevel)
    case topic(PlayTopicUnit)

    public var id: String {
        switch self {
        case .level(let level): return "jump-level-\(level.rawValue)"
        case .topic(let topic): return "jump-topic-\(topic.id)"
        }
    }

    public var title: String {
        switch self {
        case .level(let level): return "Jump to CEFR \(level.rawValue)"
        case .topic(let topic): return "Jump to Topic \(topic.topicNumber): \(topic.title)"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .level: return "CEFR PLACEMENT TEST"
        case .topic: return "TOPIC CHECKPOINT TEST"
        }
    }

    public var subtitle: String {
        switch self {
        case .level(let level):
            return "Pass this standardized placement check to unlock \(level.rawValue) directly."
        case .topic(let topic):
            return "Prove mastery of prior \(topic.level.rawValue) concepts to unlock \(topic.subStage) Topic \(topic.topicNumber)."
        }
    }

    public var passingScoreRatio: Double { 0.8 }
    public var maxMistakesAllowed: Int { 2 }
    public var rewardXP: Int {
        switch self {
        case .level: return 80
        case .topic: return 40
        }
    }
}

public enum PlayJumpQuestionKind: String, Codable, Sendable, Hashable {
    case vocabChoice
    case listeningChoice
    case dialogueContext
    case wordOrder
}

public struct PlayJumpTestQuestion: Identifiable, Equatable, Sendable, Hashable {
    public let id: String
    public let kind: PlayJumpQuestionKind
    public let sourceTopicLabel: String
    public let prompt: String
    public let spokenGerman: String?
    public let options: [String]
    public let correctOption: String
    public let targetTokens: [String]
    public let explanation: String

    public init(
        id: String,
        kind: PlayJumpQuestionKind,
        sourceTopicLabel: String,
        prompt: String,
        spokenGerman: String? = nil,
        options: [String] = [],
        correctOption: String = "",
        targetTokens: [String] = [],
        explanation: String
    ) {
        self.id = id
        self.kind = kind
        self.sourceTopicLabel = sourceTopicLabel
        self.prompt = prompt
        self.spokenGerman = spokenGerman
        self.options = options
        self.correctOption = correctOption
        self.targetTokens = targetTokens
        self.explanation = explanation
    }
}

public enum PlayJumpTestGenerator {
    /// Synthesizes a standardized 5-question (topic) or 6-question (level) placement test
    /// directly from the active language's PlayCatalogService prerequisite topics.
    public static func questions(
        for target: PlayJumpTestTarget,
        languageId: String = "german",
        courses: [IntensiveCourse] = []
    ) -> [PlayJumpTestQuestion] {
        let resolvedLanguageId: String
        switch target {
        case .level:
            resolvedLanguageId = LearningLanguage.normalize(languageId)
        case .topic(let topic):
            resolvedLanguageId = topic.languageId
        }

        let sourceTopics: [PlayTopicUnit]
        let desiredCount: Int

        switch target {
        case .level(let level):
            let levels = CEFRLevel.allCases
            let idx = levels.firstIndex(of: level) ?? 1
            let prereqLevel = levels[max(0, idx - 1)]
            let prereqTopics = PlayCatalogService.topics(for: resolvedLanguageId, level: prereqLevel, courses: courses)
            // Sample evenly across the prerequisite level (early, mid, late topics)
            let sampleIndices = [1, 3, 5, 7, 9, 11].filter { $0 < prereqTopics.count }
            sourceTopics = sampleIndices.isEmpty ? Array(prereqTopics.prefix(6)) : sampleIndices.map { prereqTopics[$0] }
            desiredCount = 6

        case .topic(let topic):
            let sameLevel = PlayCatalogService.topics(for: resolvedLanguageId, level: topic.level, courses: courses)
            let priorTopics = sameLevel.filter { $0.topicNumber < topic.topicNumber }
            if priorTopics.isEmpty {
                sourceTopics = [topic]
            } else {
                // Pick up to 5 evenly spaced prior topics + immediate predecessor
                let strideStep = max(1, priorTopics.count / 5)
                var picked: [PlayTopicUnit] = []
                for i in stride(from: 0, to: priorTopics.count, by: strideStep) {
                    picked.append(priorTopics[i])
                }
                if let last = priorTopics.last, picked.last?.id != last.id {
                    picked.append(last)
                }
                sourceTopics = Array(picked.suffix(5))
            }
            desiredCount = 5
        }

        guard !sourceTopics.isEmpty else { return [] }
        let kindCycle: [PlayJumpQuestionKind] = [
            .vocabChoice,
            .listeningChoice,
            .dialogueContext,
            .wordOrder,
            .vocabChoice,
            .listeningChoice
        ]

        var generated: [PlayJumpTestQuestion] = []
        for i in 0..<desiredCount {
            let topic = sourceTopics[i % sourceTopics.count]
            let kind = kindCycle[i % kindCycle.count]
            generated.append(makeQuestion(kind: kind, topic: topic, index: i))
        }
        return generated
    }

    private static func makeQuestion(
        kind: PlayJumpQuestionKind,
        topic: PlayTopicUnit,
        index: Int
    ) -> PlayJumpTestQuestion {
        let label = "\(topic.subStage) · Topic \(topic.topicNumber)"
        let langName = LearningLanguage.from(topic.languageId).name
        switch kind {
        case .vocabChoice:
            let pairs = topic.matchPairs
            let targetPair = pairs[index % max(1, pairs.count)]
            var choices = [targetPair.english]
            for pair in pairs where pair.english != targetPair.english && choices.count < 4 {
                choices.append(pair.english)
            }
            choices = deterministicOrder(choices, seed: index + topic.topicNumber)
            return PlayJumpTestQuestion(
                id: "q-\(index)-\(topic.id)-vocab",
                kind: .vocabChoice,
                sourceTopicLabel: label,
                prompt: "What does \"\(targetPair.german)\" mean?",
                spokenGerman: targetPair.german,
                options: choices,
                correctOption: targetPair.english,
                explanation: "\(targetPair.german) = \(targetPair.english). \(topic.guidebook.conceptHeading)"
            )

        case .listeningChoice:
            let answer = topic.cloze.answers.first ?? topic.cloze.options.first ?? ""
            var choices = [answer]
            for opt in topic.cloze.options where opt != answer && choices.count < 4 {
                choices.append(opt)
            }
            choices = deterministicOrder(choices, seed: index * 3 + topic.topicNumber)
            let masked = topic.cloze.spokenGerman.replacingOccurrences(of: answer, with: "_____")
            return PlayJumpTestQuestion(
                id: "q-\(index)-\(topic.id)-listen",
                kind: .listeningChoice,
                sourceTopicLabel: label,
                prompt: "Listen and pick the missing \(langName) word:\n\"\(masked)\"",
                spokenGerman: topic.cloze.spokenGerman,
                options: choices,
                correctOption: answer,
                explanation: "\"\(topic.cloze.spokenGerman)\" (\(topic.cloze.translation))"
            )

        case .dialogueContext:
            if let choiceStep = topic.story.steps.first(where: { !$0.options.isEmpty }),
               let correct = choiceStep.options.first(where: \.isCorrect) {
                let choices = deterministicOrder(choiceStep.options.map(\.text), seed: index * 5 + topic.topicNumber)
                return PlayJumpTestQuestion(
                    id: "q-\(index)-\(topic.id)-dialogue",
                    kind: .dialogueContext,
                    sourceTopicLabel: label,
                    prompt: choiceStep.choicePrompt ?? "Choose the most natural \(langName) response:",
                    spokenGerman: correct.text,
                    options: choices,
                    correctOption: correct.text,
                    explanation: correct.feedback
                )
            }
            // Fallback to trap check if no story step exists
            let choices = deterministicOrder([topic.guidebook.trapRight, topic.guidebook.trapWrong], seed: index)
            return PlayJumpTestQuestion(
                id: "q-\(index)-\(topic.id)-trap",
                kind: .dialogueContext,
                sourceTopicLabel: label,
                prompt: "Which \(langName) sentence is grammatically accurate?",
                spokenGerman: topic.guidebook.trapRight,
                options: choices,
                correctOption: topic.guidebook.trapRight,
                explanation: topic.guidebook.trapReason
            )

        case .wordOrder:
            let pool = deterministicOrder(
                topic.builder.targetTokens + Array(topic.builder.distractors.prefix(1)),
                seed: index * 7 + topic.topicNumber
            )
            return PlayJumpTestQuestion(
                id: "q-\(index)-\(topic.id)-order",
                kind: .wordOrder,
                sourceTopicLabel: label,
                prompt: "Assemble in \(langName): \"\(topic.builder.promptEnglish)\"",
                spokenGerman: topic.builder.spokenGerman,
                options: pool,
                correctOption: topic.builder.targetTokens.joined(separator: topic.languageId == "japanese" ? "" : " "),
                targetTokens: topic.builder.targetTokens,
                explanation: topic.builder.grammarTip
            )
        }
    }

    private static func deterministicOrder(_ items: [String], seed: Int) -> [String] {
        guard items.count > 1 else { return items }
        var result = items
        for i in stride(from: result.count - 1, through: 1, by: -1) {
            let j = abs(seed * 31 + i * 17) % (i + 1)
            result.swapAt(i, j)
        }
        return result
    }
}

// MARK: - AI Play Path Remix, Live Boss Quest & Cache Models (Issue #3)

public enum PlayRemixVibe: String, Codable, Sendable, CaseIterable, Identifiable, Hashable {
    case surprise
    case everyday
    case work
    case travel
    case witty
    case academic

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .surprise: return "Surprise Me"
        case .everyday: return "Daily Life"
        case .work: return "Work & Career"
        case .travel: return "Travel & City"
        case .witty: return "Witty & Idiomatic"
        case .academic: return "Exam Precision"
        }
    }

    public var iconName: String {
        switch self {
        case .surprise: return "sparkles"
        case .everyday: return "cup.and.saucer.fill"
        case .work: return "briefcase.fill"
        case .travel: return "tram.fill"
        case .witty: return "theatermasks.fill"
        case .academic: return "graduationcap.fill"
        }
    }

    public var promptDirective: String {
        switch self {
        case .surprise:
            return "Choose a fresh, clear, realistic everyday situation."
        case .everyday:
            return "Set the scene in warm everyday life (cafés, friends, neighborhood, hobbies, errands)."
        case .work:
            return "Set the scene in modern work, meetings, collaboration, interviews, or university study."
        case .travel:
            return "Set the scene in transit, train stations, hotels, restaurants, or exploring a city."
        case .witty:
            return "Use lively, idiomatic phrasing with subtle wit while staying strictly CEFR-appropriate."
        case .academic:
            return "Use crisp, certification-exam-style precision aligned with official CEFR rubrics."
        }
    }

    /// Returns only vibes appropriate for the learner's CEFR level (e.g., never injecting B2+ idioms/academic jargon into A1).
    public static func allowedVibes(for level: CEFRLevel) -> [PlayRemixVibe] {
        switch level {
        case .A1:
            return [.everyday, .travel]
        case .A2:
            return [.everyday, .travel, .work]
        case .B1:
            return [.everyday, .work, .travel, .academic]
        case .B2, .C1, .C2:
            return [.everyday, .work, .travel, .witty, .academic]
        }
    }

    /// Picks a level-safe default vibe for a given CEFR level and sub-lesson step.
    public static func defaultVibe(for level: CEFRLevel, subStep: Int) -> PlayRemixVibe {
        switch level {
        case .A1:
            return subStep >= 3 ? .travel : .everyday
        case .A2:
            return subStep >= 3 ? .work : .everyday
        case .B1:
            return subStep >= 3 ? .work : .everyday
        case .B2, .C1, .C2:
            return subStep >= 3 ? .academic : .work
        }
    }
}

public enum PlaySubLessonTier: Int, Codable, Sendable, CaseIterable, Hashable {
    case core = 1
    case guidedPractice = 2
    case masteryChallenge = 3

    public var shortLabel: String {
        switch self {
        case .core: return "1/3 Learn"
        case .guidedPractice: return "2/3 Practice"
        case .masteryChallenge: return "3/3 Master"
        }
    }

    public var badgeTitle: String {
        switch self {
        case .core: return "Learn"
        case .guidedPractice: return "Practice"
        case .masteryChallenge: return "Master"
        }
    }

    public var promptInstruction: String {
        switch self {
        case .core:
            return "Reinforce the core grammar pattern directly."
        case .guidedPractice:
            return "TIER 2 — GUIDED PRACTICE: Keep the exact same simple grammar pattern and CEFR ceiling as the Core example. Only swap in a fresh everyday subject/object using the topic's anchor vocabulary. Prioritize clarity and confidence-building."
        case .masteryChallenge:
            return "TIER 3 — MASTERY CHALLENGE: Apply the topic's grammar rule with a realistic structural twist STILL STRICTLY WITHIN THIS CEFR LEVEL (e.g., polite question form, negation, or time-first word order) and use closely related grammatical distractors (e.g., wrong verb ending/case/particle)."
        }
    }
}

public struct SpotTheTrapExercise: Codable, Equatable, Sendable, Hashable {
    public let prompt: String
    public let naturalSentence: String
    public let trapSentence: String
    public let explanation: String

    public init(
        prompt: String,
        naturalSentence: String,
        trapSentence: String,
        explanation: String
    ) {
        self.prompt = prompt
        self.naturalSentence = naturalSentence
        self.trapSentence = trapSentence
        self.explanation = explanation
    }
}

public struct PlayAIMixWorkoutPack: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let topicId: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let modelLabel: String
    public let isAIGenerated: Bool
    public let cloze: AudioClozeExercise
    public let trap: SpotTheTrapExercise
    public let quickPairs: [MatchBlitzPair]

    public init(
        id: String = UUID().uuidString,
        topicId: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        modelLabel: String,
        isAIGenerated: Bool,
        cloze: AudioClozeExercise,
        trap: SpotTheTrapExercise,
        quickPairs: [MatchBlitzPair]
    ) {
        self.id = id
        self.topicId = topicId
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.modelLabel = modelLabel
        self.isAIGenerated = isAIGenerated
        self.cloze = cloze
        self.trap = trap
        self.quickPairs = quickPairs
    }
}

public struct PlayAIRemixRound: Codable, Equatable, Sendable, Identifiable, Hashable {
    public let id: String
    public let topicId: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let subStep: Int
    public let kind: PlayLessonKind
    public let vibe: String
    public let modelLabel: String
    public let createdAtISO: String
    public let cloze: AudioClozeExercise?
    public let builder: SentenceBuilderExercise?
    public let matchPairs: [MatchBlitzPair]?
    public let story: StoryEpisodeExercise?
    public let bossQuest: BossQuestExercise?
    public let mixPack: PlayAIMixWorkoutPack?

    public init(
        id: String = UUID().uuidString,
        topicId: String,
        languageId: String,
        cefrLevel: CEFRLevel = .A1,
        subStep: Int = 2,
        kind: PlayLessonKind,
        vibe: String = PlayRemixVibe.everyday.label,
        modelLabel: String,
        createdAtISO: String = ISO8601DateFormatter().string(from: Date()),
        cloze: AudioClozeExercise? = nil,
        builder: SentenceBuilderExercise? = nil,
        matchPairs: [MatchBlitzPair]? = nil,
        story: StoryEpisodeExercise? = nil,
        bossQuest: BossQuestExercise? = nil,
        mixPack: PlayAIMixWorkoutPack? = nil
    ) {
        self.id = id
        self.topicId = topicId
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.subStep = min(3, max(2, subStep))
        self.kind = kind
        self.vibe = vibe
        self.modelLabel = modelLabel
        self.createdAtISO = createdAtISO
        self.cloze = cloze
        self.builder = builder
        self.matchPairs = matchPairs
        self.story = story
        self.bossQuest = bossQuest
        self.mixPack = mixPack
    }

    enum CodingKeys: String, CodingKey {
        case id, topicId, languageId, cefrLevel, subStep, kind, vibe, modelLabel, createdAtISO
        case cloze, builder, matchPairs, story, bossQuest, mixPack
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.id = try c.decode(String.self, forKey: .id)
        self.topicId = try c.decode(String.self, forKey: .topicId)
        self.languageId = LearningLanguage.normalize(try c.decode(String.self, forKey: .languageId))
        self.cefrLevel = try c.decodeIfPresent(CEFRLevel.self, forKey: .cefrLevel) ?? .A1
        self.subStep = min(3, max(2, try c.decodeIfPresent(Int.self, forKey: .subStep) ?? 2))
        self.kind = try c.decode(PlayLessonKind.self, forKey: .kind)
        self.vibe = try c.decodeIfPresent(String.self, forKey: .vibe) ?? PlayRemixVibe.everyday.label
        self.modelLabel = try c.decodeIfPresent(String.self, forKey: .modelLabel) ?? ""
        self.createdAtISO = try c.decodeIfPresent(String.self, forKey: .createdAtISO) ?? ""
        self.cloze = try c.decodeIfPresent(AudioClozeExercise.self, forKey: .cloze)
        self.builder = try c.decodeIfPresent(SentenceBuilderExercise.self, forKey: .builder)
        self.matchPairs = try c.decodeIfPresent([MatchBlitzPair].self, forKey: .matchPairs)
        self.story = try c.decodeIfPresent(StoryEpisodeExercise.self, forKey: .story)
        self.bossQuest = try c.decodeIfPresent(BossQuestExercise.self, forKey: .bossQuest)
        self.mixPack = try c.decodeIfPresent(PlayAIMixWorkoutPack.self, forKey: .mixPack)
    }
}

public struct BossQuestAITurnEvaluation: Codable, Equatable, Sendable, Hashable {
    public let npcReply: String
    public let npcReplyGloss: String?
    public let satisfiedObjectiveIds: [String]
    public let microFeedback: String?
    public let correctedLearnerInput: String?
    public let usedFallback: Bool

    public init(
        npcReply: String,
        npcReplyGloss: String? = nil,
        satisfiedObjectiveIds: [String] = [],
        microFeedback: String? = nil,
        correctedLearnerInput: String? = nil,
        usedFallback: Bool = false
    ) {
        self.npcReply = npcReply
        self.npcReplyGloss = npcReplyGloss
        self.satisfiedObjectiveIds = satisfiedObjectiveIds
        self.microFeedback = microFeedback
        self.correctedLearnerInput = correctedLearnerInput
        self.usedFallback = usedFallback
    }
}

public struct PlayAITopicCacheEntry: Codable, Equatable, Sendable {
    public let topicId: String
    public let languageId: String
    public var roundsByKind: [String: [PlayAIRemixRound]]
    public var guidebookPhrases: [GuidebookPhrase]
    public var updatedAtISO: String

    public init(
        topicId: String,
        languageId: String,
        roundsByKind: [String: [PlayAIRemixRound]] = [:],
        guidebookPhrases: [GuidebookPhrase] = [],
        updatedAtISO: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.topicId = topicId
        self.languageId = LearningLanguage.normalize(languageId)
        self.roundsByKind = roundsByKind
        self.guidebookPhrases = guidebookPhrases
        self.updatedAtISO = updatedAtISO
    }
}

// MARK: - 5-Card Multi-Activity Lesson Session Engine

public struct ListenPickMeaningExercise: Codable, Equatable, Sendable, Hashable {
    public let spokenTarget: String
    public let correctMeaning: String
    public let options: [String]
    public let grammarNote: String

    public init(
        spokenTarget: String,
        correctMeaning: String,
        options: [String],
        grammarNote: String = ""
    ) {
        self.spokenTarget = spokenTarget
        self.correctMeaning = correctMeaning
        self.options = options
        self.grammarNote = grammarNote
    }
}

public struct ActiveTypeItExercise: Codable, Equatable, Sendable, Hashable {
    public let promptEnglish: String
    public let expectedTarget: String
    public let hintPrefix: String?
    public let grammarTip: String

    public init(
        promptEnglish: String,
        expectedTarget: String,
        hintPrefix: String? = nil,
        grammarTip: String = ""
    ) {
        self.promptEnglish = promptEnglish
        self.expectedTarget = expectedTarget
        self.hintPrefix = hintPrefix
        self.grammarTip = grammarTip
    }

    /// Lenient comparison supporting case, punctuation, extra whitespace, and German ß/ss or accent folding
    /// so learners aren't punished for minor keyboard punctuation differences.
    public func matches(userInput: String, languageId: String) -> Bool {
        let a = Self.normalize(userInput, languageId: languageId)
        let b = Self.normalize(expectedTarget, languageId: languageId)
        guard !a.isEmpty, !b.isEmpty else { return false }
        return a == b
    }

    public static func normalize(_ text: String, languageId: String) -> String {
        var s = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .lowercased()
            .replacingOccurrences(of: "ß", with: "ss")
        if LearningLanguage.normalize(languageId) != "japanese" {
            s = s.folding(options: [.diacriticInsensitive, .widthInsensitive], locale: Locale(identifier: "en_US_POSIX"))
        } else {
            s = s.replacingOccurrences(of: " ", with: "")
                .replacingOccurrences(of: "　", with: "")
        }
        let stripped = s.unicodeScalars.filter { scalar in
            !CharacterSet.punctuationCharacters.contains(scalar)
        }
        let cleaned = String(String.UnicodeScalarView(stripped))
        return cleaned
            .split(whereSeparator: { $0.isWhitespace })
            .joined(separator: " ")
    }
}

// MARK: - 9-Template Engine & Practice Hub Models (PR #11)

public enum CourseWorkspaceMode: String, Codable, CaseIterable, Identifiable, Hashable, Sendable {
    case playPath
    case practice
    case classic

    public var id: String { rawValue }
}

public struct NewWordToken: Codable, Equatable, Sendable, Hashable, Identifiable {
    public let id: String
    public let text: String
    public let gloss: String?
    public let attachesToPrevious: Bool

    public init(id: String = UUID().uuidString, text: String, gloss: String? = nil, attachesToPrevious: Bool = false) {
        self.id = id
        self.text = text
        self.gloss = gloss
        self.attachesToPrevious = attachesToPrevious
    }
}

public struct NewWordIntroExercise: Codable, Equatable, Sendable, Hashable {
    public let tokens: [NewWordToken]
    public let spokenTarget: String
    public let expectedEnglishTokens: [String]
    public let wordBank: [String]
    public let meaning: String
    public let grammarTip: String

    public init(
        tokens: [NewWordToken],
        spokenTarget: String,
        expectedEnglishTokens: [String],
        wordBank: [String],
        meaning: String,
        grammarTip: String = ""
    ) {
        self.tokens = tokens
        self.spokenTarget = spokenTarget
        self.expectedEnglishTokens = expectedEnglishTokens
        self.wordBank = wordBank
        self.meaning = meaning
        self.grammarTip = grammarTip
    }
}

public struct CompleteChatExercise: Codable, Equatable, Sendable, Hashable {
    public let speakerName: String
    public let incomingLine: String
    public let choices: [String]
    public let correctIndex: Int
    public let meaning: String
    public let grammarTip: String

    public init(
        speakerName: String,
        incomingLine: String,
        choices: [String],
        correctIndex: Int,
        meaning: String,
        grammarTip: String = ""
    ) {
        self.speakerName = speakerName
        self.incomingLine = incomingLine
        self.choices = choices
        self.correctIndex = correctIndex
        self.meaning = meaning
        self.grammarTip = grammarTip
    }
}

public struct TapWhatYouHearExercise: Codable, Equatable, Sendable, Hashable {
    public let spokenTarget: String
    public let expectedTargetTokens: [String]
    public let wordBank: [String]
    public let meaning: String
    public let grammarTip: String

    public init(
        spokenTarget: String,
        expectedTargetTokens: [String],
        wordBank: [String],
        meaning: String,
        grammarTip: String = ""
    ) {
        self.spokenTarget = spokenTarget
        self.expectedTargetTokens = expectedTargetTokens
        self.wordBank = wordBank
        self.meaning = meaning
        self.grammarTip = grammarTip
    }
}

public struct FillInTheBlankExercise: Codable, Equatable, Sendable, Hashable {
    public let beforeBlank: String
    public let afterBlank: String
    public let choices: [String]
    public let correctIndex: Int
    public let meaning: String
    public let grammarTip: String

    public init(
        beforeBlank: String,
        afterBlank: String,
        choices: [String],
        correctIndex: Int,
        meaning: String,
        grammarTip: String = ""
    ) {
        self.beforeBlank = beforeBlank
        self.afterBlank = afterBlank
        self.choices = choices
        self.correctIndex = correctIndex
        self.meaning = meaning
        self.grammarTip = grammarTip
    }
}

public struct TranslateToTargetExercise: Codable, Equatable, Sendable, Hashable {
    public let promptEnglish: String
    public let expectedTarget: String
    public let expectedTargetTokens: [String]
    public let wordBank: [String]
    public let grammarTip: String

    public init(
        promptEnglish: String,
        expectedTarget: String,
        expectedTargetTokens: [String],
        wordBank: [String],
        grammarTip: String = ""
    ) {
        self.promptEnglish = promptEnglish
        self.expectedTarget = expectedTarget
        self.expectedTargetTokens = expectedTargetTokens
        self.wordBank = wordBank
        self.grammarTip = grammarTip
    }

    public func matchesKeyboardInput(_ input: String, languageId: String) -> Bool {
        ActiveTypeItExercise(promptEnglish: promptEnglish, expectedTarget: expectedTarget)
            .matches(userInput: input, languageId: languageId)
    }
}

public struct StoryDialogueLine: Codable, Equatable, Sendable, Hashable, Identifiable {
    public let id: String
    public let speaker: String
    public let isRightSide: Bool
    public let targetText: String
    public let englishGloss: String

    public init(
        id: String = UUID().uuidString,
        speaker: String,
        isRightSide: Bool = false,
        targetText: String,
        englishGloss: String
    ) {
        self.id = id
        self.speaker = speaker
        self.isRightSide = isRightSide
        self.targetText = targetText
        self.englishGloss = englishGloss
    }
}

public struct StoryContinuationExercise: Codable, Equatable, Sendable, Hashable {
    public let episodeTitle: String
    public let cityLabel: String
    public let openingTurns: [StoryDialogueLine]
    public let question: String
    public let choices: [String]
    public let correctIndex: Int
    public let closingTurn: StoryDialogueLine?
    public let meaning: String
    public let grammarTip: String

    public init(
        episodeTitle: String,
        cityLabel: String,
        openingTurns: [StoryDialogueLine],
        question: String,
        choices: [String],
        correctIndex: Int,
        closingTurn: StoryDialogueLine? = nil,
        meaning: String,
        grammarTip: String = ""
    ) {
        self.episodeTitle = episodeTitle
        self.cityLabel = cityLabel
        self.openingTurns = openingTurns
        self.question = question
        self.choices = choices
        self.correctIndex = correctIndex
        self.closingTurn = closingTurn
        self.meaning = meaning
        self.grammarTip = grammarTip
    }
}

public struct PlayScorecardEntry: Codable, Equatable, Sendable, Hashable, Identifiable {
    public let id: String
    public let templateTitle: String
    public let promptSummary: String
    public let solution: String
    public let meaning: String
    public let grammarTip: String
    public let wasFirstTryCorrect: Bool

    public init(
        id: String = UUID().uuidString,
        templateTitle: String,
        promptSummary: String,
        solution: String,
        meaning: String,
        grammarTip: String = "",
        wasFirstTryCorrect: Bool
    ) {
        self.id = id
        self.templateTitle = templateTitle
        self.promptSummary = promptSummary
        self.solution = solution
        self.meaning = meaning
        self.grammarTip = grammarTip
        self.wasFirstTryCorrect = wasFirstTryCorrect
    }
}

public struct PlayMistakeRecord: Codable, Equatable, Sendable, Hashable, Identifiable {
    public let id: String
    public let languageId: String
    public let topicId: String
    public let cefrLevel: CEFRLevel
    public let templateKind: String
    public let prompt: String
    public let solution: String
    public let meaning: String
    public let grammarTip: String
    public let recordedAt: Date

    public init(
        id: String? = nil,
        languageId: String,
        topicId: String,
        cefrLevel: CEFRLevel,
        templateKind: String,
        prompt: String,
        solution: String,
        meaning: String,
        grammarTip: String = "",
        recordedAt: Date = Date()
    ) {
        let normLang = LearningLanguage.normalize(languageId)
        self.id = id ?? "\(normLang)::\(topicId)::\(templateKind)::\(solution.lowercased())"
        self.languageId = normLang
        self.topicId = topicId
        self.cefrLevel = cefrLevel
        self.templateKind = templateKind
        self.prompt = prompt
        self.solution = solution
        self.meaning = meaning
        self.grammarTip = grammarTip
        self.recordedAt = recordedAt
    }
}

public enum PlayActivityCard: Codable, Equatable, Sendable, Identifiable, Hashable {
    case newWordIntro(id: String, exercise: NewWordIntroExercise)
    case completeChat(id: String, exercise: CompleteChatExercise)
    case tapWhatYouHear(id: String, exercise: TapWhatYouHearExercise)
    case fillInTheBlank(id: String, exercise: FillInTheBlankExercise)
    case spotTheTrap(id: String, exercise: SpotTheTrapExercise)
    case vocabMatch(id: String, pairs: [MatchBlitzPair], audioOnlyLeft: Bool)
    case translateToTarget(id: String, exercise: TranslateToTargetExercise, preferKeyboard: Bool)
    case activeTypeIt(id: String, exercise: ActiveTypeItExercise)
    case storyContinuation(id: String, exercise: StoryContinuationExercise)
    // Legacy compatibility cases
    case listenPickMeaning(id: String, exercise: ListenPickMeaningExercise)
    case audioCloze(id: String, exercise: AudioClozeExercise)
    case sentenceBuilder(id: String, exercise: SentenceBuilderExercise, showGlosses: Bool)

    public var id: String {
        switch self {
        case .newWordIntro(let id, _): return id
        case .completeChat(let id, _): return id
        case .tapWhatYouHear(let id, _): return id
        case .fillInTheBlank(let id, _): return id
        case .spotTheTrap(let id, _): return id
        case .vocabMatch(let id, _, _): return id
        case .translateToTarget(let id, _, _): return id
        case .activeTypeIt(let id, _): return id
        case .storyContinuation(let id, _): return id
        case .listenPickMeaning(let id, _): return id
        case .audioCloze(let id, _): return id
        case .sentenceBuilder(let id, _, _): return id
        }
    }

    public var badgeLabel: String {
        switch self {
        case .newWordIntro: return "New Word"
        case .completeChat: return "Complete Chat"
        case .tapWhatYouHear: return "Tap What You Hear"
        case .fillInTheBlank: return "Fill Blank"
        case .spotTheTrap: return "Spot the Trap"
        case .vocabMatch(_, _, let audioOnly): return audioOnly ? "Audio Match" : "Match Pairs"
        case .translateToTarget: return "Write in Target"
        case .activeTypeIt: return "Active Recall"
        case .storyContinuation: return "Story Episode"
        case .listenPickMeaning: return "Listen & Pick"
        case .audioCloze: return "Listen & Catch"
        case .sentenceBuilder: return "Build Sentence"
        }
    }

    public var iconName: String {
        switch self {
        case .newWordIntro: return "sparkle"
        case .completeChat: return "bubble.left.and.bubble.right.fill"
        case .tapWhatYouHear: return "headphones"
        case .fillInTheBlank: return "pencil.line"
        case .spotTheTrap: return "exclamationmark.circle.fill"
        case .vocabMatch(_, _, let audioOnly): return audioOnly ? "speaker.wave.2.fill" : "square.grid.2x2.fill"
        case .translateToTarget: return "character.book.closed.fill"
        case .activeTypeIt: return "crown.fill"
        case .storyContinuation: return "book.pages.fill"
        case .listenPickMeaning: return "ear.and.waveform"
        case .audioCloze: return "waveform"
        case .sentenceBuilder: return "square.grid.2x2.fill"
        }
    }

    public var requiresListeningAudio: Bool {
        switch self {
        case .tapWhatYouHear, .listenPickMeaning, .audioCloze:
            return true
        case .vocabMatch(_, _, let audioOnly):
            return audioOnly
        default:
            return false
        }
    }

    /// Stable normalized content key used to avoid repeating the same exercise across sessions.
    public var promptSignature: String {
        func norm(_ raw: String) -> String {
            raw.lowercased()
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        }
        switch self {
        case .newWordIntro(_, let ex):
            return "newword::\(norm(ex.spokenTarget))"
        case .completeChat(_, let ex):
            let reply = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ex.incomingLine
            return "chat::\(norm(ex.incomingLine))|\(norm(reply))"
        case .tapWhatYouHear(_, let ex):
            return "hear::\(norm(ex.spokenTarget))"
        case .fillInTheBlank(_, let ex):
            let answer = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ""
            let full = [ex.beforeBlank, answer, ex.afterBlank].filter { !$0.isEmpty }.joined(separator: " ")
            return "blank::\(norm(full))"
        case .spotTheTrap(_, let ex):
            return "trap::\(norm(ex.naturalSentence))"
        case .vocabMatch(_, let pairs, _):
            let joined = pairs.map { norm($0.german) }.sorted().joined(separator: "|")
            return "vocab::\(joined)"
        case .translateToTarget(_, let ex, _):
            return "translate::\(norm(ex.expectedTarget))"
        case .activeTypeIt(_, let ex):
            return "type::\(norm(ex.expectedTarget))"
        case .storyContinuation(_, let ex):
            let reply = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ex.episodeTitle
            return "story::\(norm(ex.episodeTitle))|\(norm(reply))"
        case .listenPickMeaning(_, let ex):
            return "listen::\(norm(ex.spokenTarget))"
        case .audioCloze(_, let ex):
            return "cloze::\(norm(ex.spokenGerman))"
        case .sentenceBuilder(_, let ex, _):
            return "builder::\(norm(ex.spokenGerman))"
        }
    }

    /// Underlying target-language sentence normalized for within-deck deduplication.
    public var normalizedSentenceSignature: String? {
        func norm(_ raw: String) -> String {
            raw.lowercased()
                .trimmingCharacters(in: .whitespacesAndNewlines)
                .trimmingCharacters(in: .punctuationCharacters)
                .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
        }
        switch self {
        case .newWordIntro(_, let ex): return norm(ex.spokenTarget)
        case .completeChat(_, let ex):
            let reply = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ex.incomingLine
            return norm(reply)
        case .tapWhatYouHear(_, let ex): return norm(ex.spokenTarget)
        case .fillInTheBlank(_, let ex):
            let answer = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ""
            let full = [ex.beforeBlank, answer, ex.afterBlank].filter { !$0.isEmpty }.joined(separator: " ")
            return norm(full)
        case .spotTheTrap(_, let ex): return norm(ex.naturalSentence)
        case .vocabMatch: return nil
        case .translateToTarget(_, let ex, _): return norm(ex.expectedTarget)
        case .activeTypeIt(_, let ex): return norm(ex.expectedTarget)
        case .storyContinuation(_, let ex):
            let reply = ex.choices.indices.contains(ex.correctIndex) ? ex.choices[ex.correctIndex] : ex.episodeTitle
            return norm(reply)
        case .listenPickMeaning(_, let ex): return norm(ex.spokenTarget)
        case .audioCloze(_, let ex): return norm(ex.spokenGerman)
        case .sentenceBuilder(_, let ex, _): return norm(ex.spokenGerman)
        }
    }
}

public struct PlayLessonSessionDeck: Codable, Equatable, Sendable, Identifiable {
    public let id: String
    public let topicId: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let lessonKind: PlayLessonKind
    public let subStep: Int
    public let sourceLabel: String
    public let cards: [PlayActivityCard]

    public init(
        id: String = UUID().uuidString,
        topicId: String,
        languageId: String,
        cefrLevel: CEFRLevel,
        lessonKind: PlayLessonKind,
        subStep: Int,
        sourceLabel: String,
        cards: [PlayActivityCard]
    ) {
        self.id = id
        self.topicId = topicId
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.lessonKind = lessonKind
        self.subStep = min(3, max(1, subStep))
        self.sourceLabel = sourceLabel
        self.cards = cards
    }
}

// MARK: - Persistent Mid-Session PlayPath Checkpoints

public struct PlaySessionCheckpoint: Codable, Equatable, Sendable {
    public let lessonId: String
    public let subStep: Int
    public let deck: PlayLessonSessionDeck
    public let activeQueue: [PlayActivityCard]
    public let currentIndex: Int
    public let mistakeQueue: [PlayActivityCard]
    public let isReviewingMistakes: Bool
    public let firstTryCorrectCount: Int
    public let firstTryAttemptedIds: [String]
    public let currentCombo: Int
    public let bestCombo: Int
    public let savedAt: Date

    public static func storageKey(lessonId: String, subStep: Int) -> String {
        "\(lessonId)::s\(min(3, max(1, subStep)))"
    }

    public var hasMeaningfulProgress: Bool {
        currentIndex > 0 || isReviewingMistakes || !firstTryAttemptedIds.isEmpty || !mistakeQueue.isEmpty
    }

    public init(
        lessonId: String,
        subStep: Int,
        deck: PlayLessonSessionDeck,
        activeQueue: [PlayActivityCard],
        currentIndex: Int,
        mistakeQueue: [PlayActivityCard],
        isReviewingMistakes: Bool,
        firstTryCorrectCount: Int,
        firstTryAttemptedIds: [String],
        currentCombo: Int,
        bestCombo: Int,
        savedAt: Date = Date()
    ) {
        self.lessonId = lessonId
        self.subStep = min(3, max(1, subStep))
        self.deck = deck
        self.activeQueue = activeQueue
        self.currentIndex = max(0, currentIndex)
        self.mistakeQueue = mistakeQueue
        self.isReviewingMistakes = isReviewingMistakes
        self.firstTryCorrectCount = max(0, firstTryCorrectCount)
        self.firstTryAttemptedIds = firstTryAttemptedIds
        self.currentCombo = max(0, currentCombo)
        self.bestCombo = max(0, bestCombo)
        self.savedAt = savedAt
    }
}

public struct PlayStoryBubbleSnapshot: Codable, Equatable, Sendable {
    public let speaker: String
    public let isLearner: Bool
    public let line: String
    public let gloss: String

    public init(speaker: String, isLearner: Bool, line: String, gloss: String) {
        self.speaker = speaker
        self.isLearner = isLearner
        self.line = line
        self.gloss = gloss
    }
}

public struct PlayStoryCheckpoint: Codable, Equatable, Sendable {
    public let lessonId: String
    public let subStep: Int
    public let storyTitle: String
    public let storyCursor: Int
    public let bubbles: [PlayStoryBubbleSnapshot]
    public let savedAt: Date

    public var hasMeaningfulProgress: Bool {
        storyCursor > 1 || bubbles.count > 1
    }

    public init(
        lessonId: String,
        subStep: Int,
        storyTitle: String,
        storyCursor: Int,
        bubbles: [PlayStoryBubbleSnapshot],
        savedAt: Date = Date()
    ) {
        self.lessonId = lessonId
        self.subStep = min(3, max(1, subStep))
        self.storyTitle = storyTitle
        self.storyCursor = max(0, storyCursor)
        self.bubbles = bubbles
        self.savedAt = savedAt
    }
}

public struct PlayQuestMessageSnapshot: Codable, Equatable, Sendable {
    public let isUser: Bool
    public let text: String
    public let gloss: String?
    public let microFeedback: String?
    public let correctedInput: String?

    public init(
        isUser: Bool,
        text: String,
        gloss: String? = nil,
        microFeedback: String? = nil,
        correctedInput: String? = nil
    ) {
        self.isUser = isUser
        self.text = text
        self.gloss = gloss
        self.microFeedback = microFeedback
        self.correctedInput = correctedInput
    }
}

public struct PlayQuestCheckpoint: Codable, Equatable, Sendable {
    public let lessonId: String
    public let subStep: Int
    public let questTitle: String
    public let messages: [PlayQuestMessageSnapshot]
    public let questTurn: Int
    public let metObjectiveIds: [String]
    public let usedTacticChips: [String]
    public let savedAt: Date

    public var hasMeaningfulProgress: Bool {
        questTurn > 0 || !metObjectiveIds.isEmpty || messages.count > 1
    }

    public init(
        lessonId: String,
        subStep: Int,
        questTitle: String,
        messages: [PlayQuestMessageSnapshot],
        questTurn: Int,
        metObjectiveIds: [String],
        usedTacticChips: [String],
        savedAt: Date = Date()
    ) {
        self.lessonId = lessonId
        self.subStep = min(3, max(1, subStep))
        self.questTitle = questTitle
        self.messages = messages
        self.questTurn = max(0, questTurn)
        self.metObjectiveIds = metObjectiveIds
        self.usedTacticChips = usedTacticChips
        self.savedAt = savedAt
    }
}
