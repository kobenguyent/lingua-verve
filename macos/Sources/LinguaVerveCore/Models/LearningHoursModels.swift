import Foundation

// MARK: - Learning Activity & Time-of-Day Buckets

/// High-level learning mode tracked for personal study-hour analytics.
public enum StudyActivityKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case playPath
    case practiceLounge
    case classicCourse
    case newsStories
    case examSimulator
    case preTest
    case aiCoach
    case resources
    case fieldManual

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .playPath: return "Play Path"
        case .practiceLounge: return "Practice Lounge"
        case .classicCourse: return "Courses"
        case .newsStories: return "News & Stories"
        case .examSimulator: return "Exams"
        case .preTest: return "Pre-Test"
        case .aiCoach: return "AI Coach"
        case .resources: return "Resources"
        case .fieldManual: return "Manual"
        }
    }

    public var systemImage: String {
        switch self {
        case .playPath: return "sparkles"
        case .practiceLounge: return "gamecontroller.fill"
        case .classicCourse: return "graduationcap.fill"
        case .newsStories: return "newspaper.fill"
        case .examSimulator: return "doc.text.magnifyingglass"
        case .preTest: return "checklist"
        case .aiCoach: return "bubble.left.and.waveform.fill"
        case .resources: return "play.square.stack.fill"
        case .fieldManual: return "book.closed.fill"
        }
    }

    /// Whether this mode represents active spoken/productive output (used for balance suggestions).
    public var isActiveSpeakingMode: Bool {
        self == .aiCoach
    }
}

/// 4 natural daily focus windows for pattern correlation.
public enum StudyTimeBucket: String, Codable, CaseIterable, Identifiable, Sendable {
    case morning    // 05:00 - 11:59
    case afternoon  // 12:00 - 16:59
    case evening    // 17:00 - 21:59
    case lateNight  // 22:00 - 04:59

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .morning: return "Morning"
        case .afternoon: return "Afternoon"
        case .evening: return "Evening"
        case .lateNight: return "Late Night"
        }
    }

    public var shortRangeLabel: String {
        switch self {
        case .morning: return "05–11h"
        case .afternoon: return "12–16h"
        case .evening: return "17–21h"
        case .lateNight: return "22–04h"
        }
    }

    public var windowSubtitle: String {
        switch self {
        case .morning: return "05:00–11:59"
        case .afternoon: return "12:00–16:59"
        case .evening: return "17:00–21:59"
        case .lateNight: return "22:00–04:59"
        }
    }

    public var systemImage: String {
        switch self {
        case .morning: return "sunrise.fill"
        case .afternoon: return "sun.max.fill"
        case .evening: return "sunset.fill"
        case .lateNight: return "moon.stars.fill"
        }
    }

    public static func from(date: Date, calendar: Calendar = .current) -> StudyTimeBucket {
        let hour = calendar.component(.hour, from: date)
        switch hour {
        case 5..<12: return .morning
        case 12..<17: return .afternoon
        case 17..<22: return .evening
        default: return .lateNight
        }
    }
}

// MARK: - Persisted Session & Lifetime Rollup Records

/// Single contiguous, foreground-active study session (idle time excluded).
public struct StudyTimeSession: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let startedAt: Date
    public let endedAt: Date
    /// Local calendar day key (`YYYY-MM-DD`) for fast grouping and midnight splits.
    public let dayKey: String
    /// Verified active foreground seconds (idle and sleep time excluded).
    public let activeSeconds: Int
    public let activityKind: StudyActivityKind
    public let languageId: String
    public let cefrLevel: CEFRLevel?
    /// Optional 0...100 outcome accuracy recorded when the session completed an exercise/exam.
    public let accuracyPercent: Int?
    public let xpEarned: Int

    public init(
        id: String = UUID().uuidString,
        startedAt: Date,
        endedAt: Date,
        dayKey: String,
        activeSeconds: Int,
        activityKind: StudyActivityKind,
        languageId: String,
        cefrLevel: CEFRLevel? = nil,
        accuracyPercent: Int? = nil,
        xpEarned: Int = 0
    ) {
        self.id = id
        self.startedAt = startedAt
        self.endedAt = endedAt
        self.dayKey = dayKey
        self.activeSeconds = max(0, activeSeconds)
        self.activityKind = activityKind
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.accuracyPercent = accuracyPercent.map { min(100, max(0, $0)) }
        self.xpEarned = max(0, xpEarned)
    }

    public var timeBucket: StudyTimeBucket {
        StudyTimeBucket.from(date: startedAt)
    }
}

/// Compacted daily aggregate for sessions older than 90 days so lifetime hours stay exact with tiny storage.
public struct DailyStudyRollup: Identifiable, Codable, Equatable, Sendable {
    public var id: String { dayKey }
    public let dayKey: String
    public var totalSeconds: Int
    public var sessionCount: Int
    public var secondsByActivity: [String: Int]
    public var secondsByBucket: [String: Int]
    public var accuracySum: Int
    public var accuracySamples: Int

    public init(
        dayKey: String,
        totalSeconds: Int = 0,
        sessionCount: Int = 0,
        secondsByActivity: [String: Int] = [:],
        secondsByBucket: [String: Int] = [:],
        accuracySum: Int = 0,
        accuracySamples: Int = 0
    ) {
        self.dayKey = dayKey
        self.totalSeconds = max(0, totalSeconds)
        self.sessionCount = max(0, sessionCount)
        self.secondsByActivity = secondsByActivity
        self.secondsByBucket = secondsByBucket
        self.accuracySum = accuracySum
        self.accuracySamples = accuracySamples
    }

    public mutating func absorb(_ session: StudyTimeSession, calendar: Calendar = .current) {
        totalSeconds += session.activeSeconds
        sessionCount += 1
        secondsByActivity[session.activityKind.rawValue, default: 0] += session.activeSeconds
        let bucket = StudyTimeBucket.from(date: session.startedAt, calendar: calendar)
        secondsByBucket[bucket.rawValue, default: 0] += session.activeSeconds
        if let acc = session.accuracyPercent {
            accuracySum += acc
            accuracySamples += 1
        }
    }
}

// MARK: - Pattern Analysis & Smart Suggestion Snapshots

public struct DailyStudyBarPoint: Identifiable, Equatable, Sendable {
    public var id: String { dayKey }
    public let dayKey: String
    public let shortLabel: String
    public let minutes: Int
    public let metGoal: Bool
    public let isToday: Bool
}

public struct TimeBucketStat: Identifiable, Equatable, Sendable {
    public var id: String { bucket.rawValue }
    public let bucket: StudyTimeBucket
    public let totalMinutes: Int
    public let sessionCount: Int
    public let averageAccuracy: Int?
    public let shareOfMax: Double
    public let isPeak: Bool
}

public struct ActivityMixStat: Identifiable, Equatable, Sendable {
    public var id: String { kind.rawValue }
    public let kind: StudyActivityKind
    public let totalMinutes: Int
    public let sharePercent: Int
}

public enum SuggestionActionTarget: String, Equatable, Sendable {
    case playPath
    case practiceHub
    case classicCourses
    case aiCoach
    case examSimulator
    case preTest
    case resources
    case fieldManual

    public var buttonLabel: String {
        switch self {
        case .playPath: return "Open Play Path"
        case .practiceHub: return "Open Practice Hub"
        case .classicCourses: return "Open Courses"
        case .aiCoach: return "Launch AI Coach"
        case .examSimulator: return "Open Exam Arena"
        case .preTest: return "Take Pre-Test"
        case .resources: return "Open Resources"
        case .fieldManual: return "Open Manual"
        }
    }
}

public enum SuggestionAccent: String, Equatable, Sendable {
    case emerald
    case sky
    case lilac
    case amber
    case rose
}

public struct LearningSuggestion: Identifiable, Equatable, Sendable {
    public let id: String
    public let category: String
    /// Short concrete time + method badge (e.g. "8 min · AI Dialogue", "15 min · Evening Grammar").
    public let protocolBadge: String
    public let title: String
    public let detail: String
    /// Concise evidence-based SLA / cognitive-science rationale.
    public let scienceNote: String
    public let accent: SuggestionAccent
    public let actionTarget: SuggestionActionTarget
    /// Optional 4-skill target automatically applied when routing into AI Coach.
    public let targetSkill: SkillType?

    public init(
        id: String,
        category: String,
        protocolBadge: String = "10 min · Practice",
        title: String,
        detail: String,
        scienceNote: String = "",
        accent: SuggestionAccent,
        actionTarget: SuggestionActionTarget,
        targetSkill: SkillType? = nil
    ) {
        self.id = id
        self.category = category
        self.protocolBadge = protocolBadge
        self.title = title
        self.detail = detail
        self.scienceNote = scienceNote
        self.accent = accent
        self.actionTarget = actionTarget
        self.targetSkill = targetSkill
    }
}

/// Complete computed analytics snapshot rendered by `LearningHoursDashboardView`.
public struct LearningAnalyticsSnapshot: Equatable, Sendable {
    public let dailyGoalMinutes: Int
    public let todayMinutes: Int
    public let todayProgressFraction: Double
    public let sevenDayMinutes: Int
    public let previousSevenDayMinutes: Int
    public let weekOverWeekDeltaPercent: Int?
    public let lifetimeSeconds: Int
    public let lifetimeSessionCount: Int
    public let averageSessionMinutes: Int
    public let sevenDayGoalHitCount: Int
    public let peakWindow: StudyTimeBucket?
    public let peakWindowAccuracy: Int?
    public let dailySeries7: [DailyStudyBarPoint]
    public let dailySeries14: [DailyStudyBarPoint]
    public let bucketStats: [TimeBucketStat]
    public let activityMix: [ActivityMixStat]
    public let weekdayAverageMinutes: Int
    public let weekendAverageMinutes: Int
    public let suggestions: [LearningSuggestion]

    public var sevenDayHoursFormatted: String {
        Self.formatHours(seconds: sevenDayMinutes * 60)
    }

    public var lifetimeHoursFormatted: String {
        Self.formatHours(seconds: lifetimeSeconds)
    }

    public static func formatHours(seconds: Int) -> String {
        let mins = max(0, seconds) / 60
        if mins < 60 {
            return "\(mins)m"
        }
        let hours = Double(seconds) / 3600.0
        if hours >= 100 {
            return "\(Int(hours.rounded()))h"
        }
        return String(format: "%.1fh", hours)
    }
}
