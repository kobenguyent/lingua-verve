import Foundation

// MARK: - News & Stories Content Models

/// Provenance of a News & Stories study item so learners always know whether content is
/// grounded in real published journalism, a verified curated story, or AI-generated fiction.
public enum NewsStoryContentKind: String, Codable, CaseIterable, Identifiable, Sendable {
    case liveNews = "live_news"
    case curatedStory = "curated_story"
    case aiStory = "ai_story"
    case customArticle = "custom_article"

    public var id: String { rawValue }

    public var badgeLabel: String {
        switch self {
        case .liveNews: return "Live News · Grounded"
        case .curatedStory: return "Curated Story"
        case .aiStory: return "AI Graded Story"
        case .customArticle: return "Your Article"
        }
    }

    public var shortLabel: String {
        switch self {
        case .liveNews: return "News"
        case .curatedStory: return "Story"
        case .aiStory: return "AI Story"
        case .customArticle: return "Custom"
        }
    }

    public var systemImage: String {
        switch self {
        case .liveNews: return "newspaper.fill"
        case .curatedStory: return "book.closed.fill"
        case .aiStory: return "sparkles.rectangle.stack.fill"
        case .customArticle: return "doc.text.fill"
        }
    }

    public var isNewsOrSourceGrounded: Bool {
        self == .liveNews || self == .customArticle
    }
}

public enum NewsStoryFilterTab: String, CaseIterable, Identifiable, Sendable {
    case all = "All"
    case news = "Live News"
    case stories = "Stories"
    case saved = "Saved & Done"

    public var id: String { rawValue }
}

public enum NewsStoryStudyStage: String, CaseIterable, Identifiable, Sendable {
    case read = "Read & Listen"
    case quiz = "Quiz"
    case keywords = "Keywords"
    case grammar = "Grammar"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .read: return "book.fill"
        case .quiz: return "checkmark.circle.fill"
        case .keywords: return "key.fill"
        case .grammar: return "text.magnifyingglass"
        }
    }
}

public struct NewsStoryParagraph: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let targetText: String
    public let englishTranslation: String

    public init(
        id: String = UUID().uuidString,
        targetText: String,
        englishTranslation: String
    ) {
        self.id = id
        self.targetText = targetText
        self.englishTranslation = englishTranslation
    }
}

public struct NewsStoryKeyword: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let term: String
    public let reading: String?
    public let partOfSpeech: String
    public let meaning: String
    public let cefrLevel: CEFRLevel
    public let exampleInContext: String

    public init(
        id: String = UUID().uuidString,
        term: String,
        reading: String? = nil,
        partOfSpeech: String,
        meaning: String,
        cefrLevel: CEFRLevel,
        exampleInContext: String
    ) {
        self.id = id
        self.term = term
        self.reading = reading
        self.partOfSpeech = partOfSpeech
        self.meaning = meaning
        self.cefrLevel = cefrLevel
        self.exampleInContext = exampleInContext
    }
}

public struct NewsStoryGrammarPoint: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let title: String
    public let formula: String
    public let explanation: String
    public let exampleFromText: String
    public let pitfallTip: String

    public init(
        id: String = UUID().uuidString,
        title: String,
        formula: String,
        explanation: String,
        exampleFromText: String,
        pitfallTip: String
    ) {
        self.id = id
        self.title = title
        self.formula = formula
        self.explanation = explanation
        self.exampleFromText = exampleFromText
        self.pitfallTip = pitfallTip
    }
}

public struct NewsStoryQuizQuestion: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let prompt: String
    public let options: [String]
    public let correctIndex: Int
    public let explanation: String
    public let evidenceQuote: String

    public init(
        id: String = UUID().uuidString,
        prompt: String,
        options: [String],
        correctIndex: Int,
        explanation: String,
        evidenceQuote: String
    ) {
        self.id = id
        self.prompt = prompt
        self.options = options
        self.correctIndex = correctIndex
        self.explanation = explanation
        self.evidenceQuote = evidenceQuote
    }
}

/// Deterministic anti-hallucination telemetry computed locally after AI generation or news adaptation.
public struct NewsStoryGroundingReport: Codable, Equatable, Sendable {
    public let isSourceGrounded: Bool
    public let verifiedKeywordCount: Int
    public let totalKeywordCount: Int
    public let verifiedGrammarExamples: Int
    public let totalGrammarPoints: Int
    public let ungroundedNumbersFlagged: [String]
    public let notes: [String]

    public var isHighConfidence: Bool {
        ungroundedNumbersFlagged.isEmpty
            && (totalKeywordCount == 0 || verifiedKeywordCount == totalKeywordCount)
            && (totalGrammarPoints == 0 || verifiedGrammarExamples == totalGrammarPoints)
    }

    public init(
        isSourceGrounded: Bool,
        verifiedKeywordCount: Int,
        totalKeywordCount: Int,
        verifiedGrammarExamples: Int,
        totalGrammarPoints: Int,
        ungroundedNumbersFlagged: [String] = [],
        notes: [String] = []
    ) {
        self.isSourceGrounded = isSourceGrounded
        self.verifiedKeywordCount = verifiedKeywordCount
        self.totalKeywordCount = totalKeywordCount
        self.verifiedGrammarExamples = verifiedGrammarExamples
        self.totalGrammarPoints = totalGrammarPoints
        self.ungroundedNumbersFlagged = ungroundedNumbersFlagged
        self.notes = notes
    }
}

public struct NewsStoryArticle: Identifiable, Codable, Equatable, Sendable {
    public let id: String
    public let languageId: String
    public let cefrLevel: CEFRLevel
    public let kind: NewsStoryContentKind
    public let topicTag: String
    public let title: String
    public let englishSubtitle: String
    public let summary: String
    public let paragraphs: [NewsStoryParagraph]
    public let keywords: [NewsStoryKeyword]
    public let grammarPoints: [NewsStoryGrammarPoint]
    public let quiz: [NewsStoryQuizQuestion]
    public let estimatedReadMinutes: Int
    public let sourceName: String?
    public let sourceURL: String?
    public let publishedAtISO: String?
    public let originalSourceExcerpt: String?
    public let createdAtISO: String
    public let modelLabel: String?
    public let groundingReport: NewsStoryGroundingReport?

    public var fullTargetText: String {
        paragraphs.map(\.targetText).joined(separator: "\n\n")
    }

    public var spokenArticleText: String {
        let joined = paragraphs.map(\.targetText).joined(separator: "\n")
        return "\(title).\n\(joined)"
    }

    public var isVerbatimWithoutAIAdaptation: Bool {
        modelLabel == "Verbatim RSS Feed" || modelLabel == "Direct Grounded Reader"
    }

    public var isAIAdapted: Bool {
        guard let label = modelLabel, !label.isEmpty else { return false }
        return !isVerbatimWithoutAIAdaptation
    }

    public var wordCount: Int {
        if LearningLanguage.normalize(languageId) == "japanese" {
            return fullTargetText.filter { !$0.isWhitespace && !$0.isNewline }.count
        }
        return fullTargetText.split(whereSeparator: { $0.isWhitespace || $0.isNewline }).count
    }

    public init(
        id: String = UUID().uuidString,
        languageId: String,
        cefrLevel: CEFRLevel,
        kind: NewsStoryContentKind,
        topicTag: String,
        title: String,
        englishSubtitle: String,
        summary: String,
        paragraphs: [NewsStoryParagraph],
        keywords: [NewsStoryKeyword],
        grammarPoints: [NewsStoryGrammarPoint],
        quiz: [NewsStoryQuizQuestion],
        estimatedReadMinutes: Int = 2,
        sourceName: String? = nil,
        sourceURL: String? = nil,
        publishedAtISO: String? = nil,
        originalSourceExcerpt: String? = nil,
        createdAtISO: String = ISO8601DateFormatter().string(from: Date()),
        modelLabel: String? = nil,
        groundingReport: NewsStoryGroundingReport? = nil
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.cefrLevel = cefrLevel
        self.kind = kind
        self.topicTag = topicTag
        self.title = title
        self.englishSubtitle = englishSubtitle
        self.summary = summary
        self.paragraphs = paragraphs
        self.keywords = keywords
        self.grammarPoints = grammarPoints
        self.quiz = quiz
        self.estimatedReadMinutes = max(1, estimatedReadMinutes)
        self.sourceName = sourceName
        self.sourceURL = sourceURL
        self.publishedAtISO = publishedAtISO
        self.originalSourceExcerpt = originalSourceExcerpt
        self.createdAtISO = createdAtISO
        self.modelLabel = modelLabel
        self.groundingReport = groundingReport
    }
}

/// A real headline fetched verbatim from an official public RSS/Atom news feed (zero LLM fabrication).
public struct NewsHeadlineItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    public let languageId: String
    public let sourceName: String
    public let title: String
    public let summary: String
    public let linkURL: String
    public let publishedAtISO: String?

    public init(
        id: String = UUID().uuidString,
        languageId: String,
        sourceName: String,
        title: String,
        summary: String,
        linkURL: String,
        publishedAtISO: String? = nil
    ) {
        self.id = id
        self.languageId = LearningLanguage.normalize(languageId)
        self.sourceName = sourceName
        self.title = title
        self.summary = summary
        self.linkURL = linkURL
        self.publishedAtISO = publishedAtISO
    }
}

/// Persisted learner progress for a single News & Stories study item.
public struct NewsStoryProgressRecord: Codable, Equatable, Sendable {
    public var articleId: String
    public var isCompleted: Bool
    public var bestQuizPercent: Int
    public var attempts: Int
    public var masteredKeywordIds: [String]
    public var isBookmarked: Bool
    public var lastStudiedISO: String

    public init(
        articleId: String,
        isCompleted: Bool = false,
        bestQuizPercent: Int = 0,
        attempts: Int = 0,
        masteredKeywordIds: [String] = [],
        isBookmarked: Bool = false,
        lastStudiedISO: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.articleId = articleId
        self.isCompleted = isCompleted
        self.bestQuizPercent = bestQuizPercent
        self.attempts = attempts
        self.masteredKeywordIds = masteredKeywordIds
        self.isBookmarked = isBookmarked
        self.lastStudiedISO = lastStudiedISO
    }
}

public struct NewsStoriesCacheSnapshot: Codable, Equatable, Sendable {
    public var articles: [NewsStoryArticle]
    public var progressByArticleId: [String: NewsStoryProgressRecord]
    public var cachedHeadlinesByLanguage: [String: [NewsHeadlineItem]]
    public var updatedAtISO: String

    public init(
        articles: [NewsStoryArticle] = [],
        progressByArticleId: [String: NewsStoryProgressRecord] = [:],
        cachedHeadlinesByLanguage: [String: [NewsHeadlineItem]] = [:],
        updatedAtISO: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.articles = articles
        self.progressByArticleId = progressByArticleId
        self.cachedHeadlinesByLanguage = cachedHeadlinesByLanguage
        self.updatedAtISO = updatedAtISO
    }
}

/// Curated topic presets for instant graded story generation.
public enum NewsStoryTopicPreset: String, CaseIterable, Identifiable, Sendable {
    case dailyLife = "Everyday City Life"
    case techAI = "Technology & Work"
    case travelCulture = "Travel & Local Culture"
    case foodCafe = "Food, Café & Markets"
    case scienceNature = "Science & Sustainability"
    case shortMystery = "Mini Mystery"

    public var id: String { rawValue }

    public var systemImage: String {
        switch self {
        case .dailyLife: return "building.2.fill"
        case .techAI: return "laptopcomputer"
        case .travelCulture: return "tram.fill"
        case .foodCafe: return "cup.and.saucer.fill"
        case .scienceNature: return "leaf.fill"
        case .shortMystery: return "magnifyingglass"
        }
    }
}
