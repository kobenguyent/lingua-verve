import Foundation

/// Category for unified progress milestones across Play Path, League, Streaks, Collector Unlocks, and Exams.
public enum MilestoneCategory: String, Equatable, Sendable {
    case cefrGate
    case topicChest
    case goldMastery
    case streak
    case league
    case collectorAvatar
    case collectorFrame
    case examReadiness
    case dailyHabit

    public var displayTag: String {
        switch self {
        case .cefrGate: return "CEFR Gate"
        case .topicChest: return "Topic Chest"
        case .goldMastery: return "Gold Mastery"
        case .streak: return "Streak Milestone"
        case .league: return "League Promotion"
        case .collectorAvatar: return "Collector Medallion"
        case .collectorFrame: return "Prestige Frame"
        case .examReadiness: return "Exam Benchmark"
        case .dailyHabit: return "Daily Habit"
        }
    }
}

/// Accent palette semantic token for milestone visuals.
public enum MilestoneAccent: String, Equatable, Sendable {
    case sky
    case emerald
    case gold
    case lilac
    case rose
}

/// A single quantified milestone with progress fraction, remaining delta, and deep-link target.
public struct MilestoneItem: Identifiable, Equatable, Sendable {
    public let id: String
    public let category: MilestoneCategory
    public let title: String
    public let subtitle: String
    public let currentValue: Int
    public let targetValue: Int
    public let progressFraction: Double
    public let progressLabel: String
    public let remainingLabel: String
    public let accent: MilestoneAccent
    public let actionTarget: SuggestionActionTarget
    public let ctaLabel: String
    public let targetLanguageId: String
    public let targetLevel: CEFRLevel

    public var percentComplete: Int {
        min(100, max(0, Int((progressFraction * 100.0).rounded())))
    }

    /// Countable step segments for discrete goals (e.g., 6 lessons in a topic, 4 exam skills).
    /// Returns `nil` for large XP/percentage targets so UI renders a smooth continuous bar instead.
    public var discreteStepCount: Int? {
        (2...12).contains(targetValue) ? targetValue : nil
    }

    public init(
        id: String,
        category: MilestoneCategory,
        title: String,
        subtitle: String,
        currentValue: Int,
        targetValue: Int,
        progressFraction: Double,
        progressLabel: String,
        remainingLabel: String,
        accent: MilestoneAccent,
        actionTarget: SuggestionActionTarget,
        ctaLabel: String,
        targetLanguageId: String,
        targetLevel: CEFRLevel
    ) {
        self.id = id
        self.category = category
        self.title = title
        self.subtitle = subtitle
        self.currentValue = max(0, currentValue)
        self.targetValue = max(1, targetValue)
        self.progressFraction = min(1.0, max(0.0, progressFraction))
        self.progressLabel = progressLabel
        self.remainingLabel = remainingLabel
        self.accent = accent
        self.actionTarget = actionTarget
        self.ctaLabel = ctaLabel
        self.targetLanguageId = LearningLanguage.normalize(targetLanguageId)
        self.targetLevel = targetLevel
    }
}

/// Direction of recent session accuracy over the last recorded sessions.
public enum AccuracyTrend: String, Equatable, Sendable {
    case rising
    case steady
    case dipping
    case insufficientData

    public var badgeSuffix: String {
        switch self {
        case .rising: return "Rising"
        case .steady: return "Steady"
        case .dipping: return "Needs Review"
        case .insufficientData: return "New"
        }
    }
}

/// Summary of Play Path mastery (kept separate from official 4-skill Exam benchmarks per Decision 3A).
public struct PlayPathMasterySummary: Equatable, Sendable {
    public let completedLessons: Int
    public let totalLessons: Int
    public let goldMasteredLessons: Int
    public let readyForGoldLessons: Int
    public let bossQuestsCleared: Int
    public let totalBossQuests: Int
    public let unresolvedMistakesCount: Int
    public let recentAccuracyPercent: Int?
    public let accuracyTrend: AccuracyTrend

    public init(
        completedLessons: Int,
        totalLessons: Int,
        goldMasteredLessons: Int,
        readyForGoldLessons: Int,
        bossQuestsCleared: Int,
        totalBossQuests: Int,
        unresolvedMistakesCount: Int,
        recentAccuracyPercent: Int?,
        accuracyTrend: AccuracyTrend
    ) {
        self.completedLessons = completedLessons
        self.totalLessons = max(1, totalLessons)
        self.goldMasteredLessons = goldMasteredLessons
        self.readyForGoldLessons = readyForGoldLessons
        self.bossQuestsCleared = bossQuestsCleared
        self.totalBossQuests = max(1, totalBossQuests)
        self.unresolvedMistakesCount = unresolvedMistakesCount
        self.recentAccuracyPercent = recentAccuracyPercent
        self.accuracyTrend = accuracyTrend
    }
}

/// Unified CEFR A1–C2 level progress combining Play Path topics and Classic Course units.
public struct CEFRLevelUnifiedProgress: Identifiable, Equatable, Sendable {
    public var id: String { level.rawValue }
    public let level: CEFRLevel
    public let playPathPercent: Int
    public let classicCoursePercent: Int
    public let combinedPercent: Int

    public init(level: CEFRLevel, playPathPercent: Int, classicCoursePercent: Int) {
        self.level = level
        self.playPathPercent = min(100, max(0, playPathPercent))
        self.classicCoursePercent = min(100, max(0, classicCoursePercent))
        if self.playPathPercent > 0 && self.classicCoursePercent > 0 {
            self.combinedPercent = Int((Double(self.playPathPercent) * 0.65 + Double(self.classicCoursePercent) * 0.35).rounded())
        } else {
            self.combinedPercent = max(self.playPathPercent, self.classicCoursePercent)
        }
    }
}

/// Complete snapshot driving both the Progress Dashboard Hero (`1B`) and Play Path Right Rail (`1B`).
public struct ProgressMilestoneSnapshot: Equatable, Sendable {
    public let languageId: String
    public let languageName: String
    public let activeLevel: CEFRLevel
    public let standingLine: String
    public let primaryMilestone: MilestoneItem
    public let quickWinMilestones: [MilestoneItem]
    public let playPathMastery: PlayPathMasterySummary
    public let levelBreakdown: [CEFRLevelUnifiedProgress]

    public init(
        languageId: String,
        languageName: String,
        activeLevel: CEFRLevel,
        standingLine: String,
        primaryMilestone: MilestoneItem,
        quickWinMilestones: [MilestoneItem],
        playPathMastery: PlayPathMasterySummary,
        levelBreakdown: [CEFRLevelUnifiedProgress]
    ) {
        self.languageId = languageId
        self.languageName = languageName
        self.activeLevel = activeLevel
        self.standingLine = standingLine
        self.primaryMilestone = primaryMilestone
        self.quickWinMilestones = quickWinMilestones
        self.playPathMastery = playPathMastery
        self.levelBreakdown = levelBreakdown
    }
}
