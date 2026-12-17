import Foundation

// MARK: - Learning Resource Taxonomy (Issue #2)

/// Media / study format for curated and user-added learning materials.
public enum LearningResourceFormat: String, Codable, CaseIterable, Identifiable, Sendable {
    case video
    case tipsAndMethod
    case podcast
    case workbookPDF
    case gradedNews
    case referenceTool
    case personalMaterial

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .video: return "Videos"
        case .tipsAndMethod: return "Tips & Method"
        case .podcast: return "Podcasts"
        case .workbookPDF: return "Workbooks & PDFs"
        case .gradedNews: return "Graded News"
        case .referenceTool: return "Reference"
        case .personalMaterial: return "My Materials"
        }
    }

    public var badgeLabel: String {
        switch self {
        case .video: return "Video"
        case .tipsAndMethod: return "Tips & Method"
        case .podcast: return "Podcast"
        case .workbookPDF: return "Workbook"
        case .gradedNews: return "Graded News"
        case .referenceTool: return "Reference"
        case .personalMaterial: return "My Material"
        }
    }

    public var systemImage: String {
        switch self {
        case .video: return "play.rectangle.fill"
        case .tipsAndMethod: return "lightbulb.fill"
        case .podcast: return "headphones"
        case .workbookPDF: return "doc.text.fill"
        case .gradedNews: return "newspaper.fill"
        case .referenceTool: return "books.vertical.fill"
        case .personalMaterial: return "folder.fill"
        }
    }

    public var primaryActionLabel: String {
        switch self {
        case .video: return "Watch"
        case .tipsAndMethod: return "Watch"
        case .podcast: return "Listen"
        case .workbookPDF: return "Study"
        case .gradedNews: return "Read"
        case .referenceTool: return "Open Tool"
        case .personalMaterial: return "Open"
        }
    }
}

/// Core language skill reinforced by a learning resource.
public enum LearningResourceSkill: String, Codable, CaseIterable, Identifiable, Sendable {
    case listening
    case reading
    case grammar
    case speaking
    case examPrep
    case vocabulary
    case culture

    public var id: String { rawValue }

    public var displayName: String {
        switch self {
        case .listening: return "Listening"
        case .reading: return "Reading"
        case .grammar: return "Grammar"
        case .speaking: return "Speaking"
        case .examPrep: return "Exam Prep"
        case .vocabulary: return "Vocabulary"
        case .culture: return "Culture"
        }
    }
}

/// Curated or user-added learning material (video, podcast, official workbook/PDF, graded news, or local PDF).
public struct LearningResourceItem: Identifiable, Codable, Equatable, Hashable, Sendable {
    public let id: String
    /// Language identifier (`"german"`, extensible to `"french"`, `"japanese"`, `"english"`).
    public let languageId: String
    public let title: String
    public let provider: String
    public let summary: String
    public let cefrLevel: CEFRLevel
    public let cefrRangeLabel: String
    public let format: LearningResourceFormat
    public let skills: [LearningResourceSkill]
    public let durationLabel: String
    /// Strict `https://` URL for web/YouTube resources (empty when backed purely by a local PDF).
    public let urlString: String
    /// Optional 11-char verified YouTube video ID for in-app playback.
    public let youtubeVideoId: String?
    /// Optional verified YouTube playlist ID for in-app multi-episode playback (`embed/videoseries?list=...`).
    public let youtubePlaylistId: String?
    /// Optional stored local PDF filename inside `Application Support/LinguaVerve/materials/`.
    public let localPDFFileName: String?
    /// Keywords used to surface contextual recommendations inside Topic Guidebooks.
    public let topicKeywords: [String]
    public let isCurated: Bool
    public let isOfficial: Bool
    public let createdAt: Date

    public init(
        id: String = UUID().uuidString,
        languageId: String = "german",
        title: String,
        provider: String,
        summary: String,
        cefrLevel: CEFRLevel,
        cefrRangeLabel: String? = nil,
        format: LearningResourceFormat,
        skills: [LearningResourceSkill] = [.listening],
        durationLabel: String,
        urlString: String = "",
        youtubeVideoId: String? = nil,
        youtubePlaylistId: String? = nil,
        localPDFFileName: String? = nil,
        topicKeywords: [String] = [],
        isCurated: Bool = false,
        isOfficial: Bool = false,
        createdAt: Date = Date()
    ) {
        self.id = id
        self.languageId = languageId
        self.title = title
        self.provider = provider
        self.summary = summary
        self.cefrLevel = cefrLevel
        self.cefrRangeLabel = cefrRangeLabel ?? cefrLevel.rawValue
        self.format = format
        self.skills = skills
        self.durationLabel = durationLabel
        self.urlString = urlString
        self.youtubeVideoId = youtubeVideoId ?? LearningResourceURLValidator.extractYouTubeVideoID(from: urlString)
        self.youtubePlaylistId = youtubePlaylistId ?? LearningResourceURLValidator.extractYouTubePlaylistID(from: urlString)
        self.localPDFFileName = localPDFFileName
        self.topicKeywords = topicKeywords
        self.isCurated = isCurated
        self.isOfficial = isOfficial
        self.createdAt = createdAt
    }

    public var resolvedWebURL: URL? {
        LearningResourceURLValidator.sanitizedHTTPSURL(from: urlString)
    }

    public var hasEmbeddedYouTubePlayer: Bool {
        if let vid = youtubeVideoId, LearningResourceURLValidator.isValidYouTubeVideoID(vid) {
            return true
        }
        if let pid = youtubePlaylistId, LearningResourceURLValidator.isValidYouTubePlaylistID(pid) {
            return true
        }
        return false
    }

    public var isLocalPDF: Bool {
        guard let name = localPDFFileName else { return false }
        return !name.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }
}

/// Per-resource personal state persisted inside `LearnerProgressState` and backed up to JSON snapshots.
public struct ResourceUserRecord: Codable, Equatable, Sendable {
    public var isBookmarked: Bool
    public var isCompleted: Bool
    public var personalNotes: String
    public var lastOpenedAt: Date?
    /// Individual YouTube episode video IDs marked watched inside a playlist course.
    public var watchedEpisodeIds: [String]
    /// Most recently played episode video ID so reopening a course resumes seamlessly.
    public var lastEpisodeVideoId: String?

    enum CodingKeys: String, CodingKey {
        case isBookmarked, isCompleted, personalNotes, lastOpenedAt, watchedEpisodeIds, lastEpisodeVideoId
    }

    public init(
        isBookmarked: Bool = false,
        isCompleted: Bool = false,
        personalNotes: String = "",
        lastOpenedAt: Date? = nil,
        watchedEpisodeIds: [String] = [],
        lastEpisodeVideoId: String? = nil
    ) {
        self.isBookmarked = isBookmarked
        self.isCompleted = isCompleted
        self.personalNotes = personalNotes
        self.lastOpenedAt = lastOpenedAt
        self.watchedEpisodeIds = watchedEpisodeIds
        self.lastEpisodeVideoId = lastEpisodeVideoId
    }

    public init(from decoder: Decoder) throws {
        let c = try decoder.container(keyedBy: CodingKeys.self)
        self.isBookmarked = try c.decodeIfPresent(Bool.self, forKey: .isBookmarked) ?? false
        self.isCompleted = try c.decodeIfPresent(Bool.self, forKey: .isCompleted) ?? false
        self.personalNotes = try c.decodeIfPresent(String.self, forKey: .personalNotes) ?? ""
        self.lastOpenedAt = try c.decodeIfPresent(Date.self, forKey: .lastOpenedAt)
        self.watchedEpisodeIds = try c.decodeIfPresent([String].self, forKey: .watchedEpisodeIds) ?? []
        self.lastEpisodeVideoId = try c.decodeIfPresent(String.self, forKey: .lastEpisodeVideoId)
    }

    public var hasNotes: Bool {
        !personalNotes.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
    }

    public func isEpisodeWatched(_ videoId: String) -> Bool {
        watchedEpisodeIds.contains(videoId)
    }
}

// MARK: - Security & URL Validation Helpers

public enum LearningResourceURLValidator {
    /// Strictly validates that a URL uses `https://` and has a non-empty host.
    /// Rejects `javascript:`, `data:`, `file://`, and plain `http://` schemes.
    public static func sanitizedHTTPSURL(from raw: String) -> URL? {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty,
              let components = URLComponents(string: trimmed),
              components.scheme?.lowercased() == "https",
              let host = components.host,
              !host.isEmpty,
              host.contains(".") else {
            return nil
        }
        return components.url
    }

    /// Extracts an 11-character YouTube video ID from standard watch, short, embed, or shorts URLs.
    public static func extractYouTubeVideoID(from raw: String) -> String? {
        guard let url = sanitizedHTTPSURL(from: raw),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else {
            return nil
        }

        let isYouTubeDomain = host == "youtu.be"
            || host == "youtube.com"
            || host == "www.youtube.com"
            || host == "m.youtube.com"
            || host == "youtube-nocookie.com"
            || host == "www.youtube-nocookie.com"
        guard isYouTubeDomain else { return nil }

        let pathParts = url.pathComponents.filter { $0 != "/" }

        // https://youtu.be/<id>
        if host == "youtu.be", let first = pathParts.first, isValidYouTubeVideoID(first) {
            return first
        }

        // https://www.youtube.com/watch?v=<id>
        if let v = components.queryItems?.first(where: { $0.name == "v" })?.value,
           isValidYouTubeVideoID(v) {
            return v
        }

        // https://www.youtube.com/embed/<id> or /shorts/<id> or /live/<id>
        if pathParts.count >= 2,
           ["embed", "shorts", "live"].contains(pathParts[0].lowercased()),
           isValidYouTubeVideoID(pathParts[1]) {
            return pathParts[1]
        }

        return nil
    }

    public static func isValidYouTubeVideoID(_ candidate: String) -> Bool {
        guard candidate.count == 11 else { return false }
        return candidate.allSatisfy { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_")
        }
    }

    /// Extracts a YouTube playlist ID (`list=PL...`) from official YouTube playlist or watch URLs.
    public static func extractYouTubePlaylistID(from raw: String) -> String? {
        guard let url = sanitizedHTTPSURL(from: raw),
              let components = URLComponents(url: url, resolvingAgainstBaseURL: false),
              let host = components.host?.lowercased() else {
            return nil
        }

        let isYouTubeDomain = host == "youtube.com"
            || host == "www.youtube.com"
            || host == "m.youtube.com"
            || host == "youtube-nocookie.com"
            || host == "www.youtube-nocookie.com"
        guard isYouTubeDomain else { return nil }

        if let list = components.queryItems?.first(where: { $0.name == "list" })?.value,
           isValidYouTubePlaylistID(list) {
            return list
        }

        // YouTube Course / Show URLs: https://www.youtube.com/show/VLPL...
        let pathParts = url.pathComponents.filter { $0 != "/" }
        if pathParts.count >= 2, pathParts[0].lowercased() == "show" {
            let token = pathParts[1]
            let stripped = token.hasPrefix("VL") ? String(token.dropFirst(2)) : token
            if isValidYouTubePlaylistID(stripped) {
                return stripped
            }
        }
        return nil
    }

    public static func isValidYouTubePlaylistID(_ candidate: String) -> Bool {
        guard candidate.count >= 12, candidate.count <= 64 else { return false }
        return candidate.allSatisfy { ch in
            ch.isASCII && (ch.isLetter || ch.isNumber || ch == "-" || ch == "_")
        }
    }
}
