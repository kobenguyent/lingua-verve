import Foundation

// MARK: - Cloudflare Worker + D1 Cloud Sync & Live Leaderboard Client

public enum CloudSyncStatus: Equatable, Sendable {
    case idle
    case syncing
    case live(Date)
    case offline(String)
}

public struct CloudLessonAttemptPayload: Codable, Sendable, Equatable {
    public let attemptId: String
    public let topicId: String
    public let lessonId: String
    public let kind: String
    public let xpEarned: Int
    public let createdAt: String

    public init(
        attemptId: String = UUID().uuidString.lowercased(),
        topicId: String,
        lessonId: String,
        kind: String,
        xpEarned: Int,
        createdAt: String = ISO8601DateFormatter().string(from: Date())
    ) {
        self.attemptId = attemptId
        self.topicId = topicId
        self.lessonId = lessonId
        self.kind = kind
        self.xpEarned = xpEarned
        self.createdAt = createdAt
    }
}

public struct CloudExamAttemptPayload: Codable, Sendable, Equatable {
    public let attemptId: String
    public let languageId: String
    public let cefrLevel: String
    public let overallScore: Int
    public let passed: Bool
    public let createdAt: String

    public init(
        attemptId: String,
        languageId: String,
        cefrLevel: String,
        overallScore: Int,
        passed: Bool,
        createdAt: String
    ) {
        self.attemptId = attemptId
        self.languageId = languageId
        self.cefrLevel = cefrLevel
        self.overallScore = overallScore
        self.passed = passed
        self.createdAt = createdAt
    }
}

public struct CloudSyncRequestPayload: Codable, Sendable {
    public let learnerId: String
    public let displayName: String
    public let avatarId: String
    public let avatarFrameId: String
    public let cefrLevel: String
    public let roomCode: String
    public let weekKey: String
    public let weeklyXP: Int
    public let totalXP: Int
    public let currentStreak: Int
    public let leagueTier: String
    public let completedLessonsCount: Int
    public let lessonAttempts: [CloudLessonAttemptPayload]
    public let examAttempts: [CloudExamAttemptPayload]

    public init(
        learnerId: String,
        displayName: String,
        avatarId: String,
        avatarFrameId: String = PlayAvatarFrameID.classic.rawValue,
        cefrLevel: String,
        roomCode: String,
        weekKey: String,
        weeklyXP: Int,
        totalXP: Int,
        currentStreak: Int,
        leagueTier: String,
        completedLessonsCount: Int,
        lessonAttempts: [CloudLessonAttemptPayload],
        examAttempts: [CloudExamAttemptPayload]
    ) {
        self.learnerId = learnerId
        self.displayName = displayName
        self.avatarId = avatarId
        self.avatarFrameId = avatarFrameId
        self.cefrLevel = cefrLevel
        self.roomCode = roomCode
        self.weekKey = weekKey
        self.weeklyXP = weeklyXP
        self.totalXP = totalXP
        self.currentStreak = currentStreak
        self.leagueTier = leagueTier
        self.completedLessonsCount = completedLessonsCount
        self.lessonAttempts = lessonAttempts
        self.examAttempts = examAttempts
    }
}

public struct CloudLeagueEntryDTO: Codable, Sendable, Equatable {
    public let learnerId: String
    public let displayName: String
    public let avatarId: String
    public let avatarFrameId: String?
    public let cefrLevel: String
    public let roomCode: String
    public let weekKey: String
    public let weeklyXP: Int
    public let totalXP: Int
    public let currentStreak: Int
    public let leagueTier: String
    public let completedLessonsCount: Int
    public let updatedAt: String
}

public struct CloudLeagueResponseDTO: Codable, Sendable {
    public let roomCode: String
    public let weekKey: String
    public let count: Int
    public let standings: [CloudLeagueEntryDTO]
}

public actor CloudSyncService {
    public static let defaultEndpoint = "https://lingua-verve-sync.lingua-verve-sync.workers.dev"
    public static let shared = CloudSyncService()

    private let baseURLString: String
    private let session: URLSession

    public init(baseURLString: String = CloudSyncService.defaultEndpoint) {
        self.baseURLString = baseURLString.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
        let config = URLSessionConfiguration.ephemeral
        config.timeoutIntervalForRequest = 8
        config.timeoutIntervalForResource = 12
        self.session = URLSession(configuration: config)
    }

    public nonisolated static func isoWeekKey(for date: Date = Date()) -> String {
        var cal = Calendar(identifier: .iso8601)
        cal.timeZone = TimeZone(secondsFromGMT: 0) ?? .current
        let year = cal.component(.yearForWeekOfYear, from: date)
        let week = cal.component(.weekOfYear, from: date)
        return String(format: "%04d-W%02d", year, week)
    }

    public nonisolated static func sanitizeRoomCode(_ raw: String) -> String {
        let trimmed = raw.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let allowed = CharacterSet(charactersIn: "abcdefghijklmnopqrstuvwxyz0123456789_-")
        let filtered = trimmed.unicodeScalars.filter { allowed.contains($0) }.map(String.init).joined()
        let bounded = String(filtered.prefix(24))
        return bounded.isEmpty ? "global" : bounded
    }

    public func syncProfile(
        payload: CloudSyncRequestPayload,
        writeToken: String
    ) async throws {
        guard let url = URL(string: "\(baseURLString)/api/sync") else {
            throw URLError(.badURL)
        }
        var request = URLRequest(url: url)
        request.httpMethod = "POST"
        request.setValue("application/json", forHTTPHeaderField: "Content-Type")
        request.setValue(writeToken, forHTTPHeaderField: "X-LinguaVerve-Token")
        request.httpBody = try JSONEncoder().encode(payload)

        let (_, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
    }

    public func fetchLeague(roomCode: String, date: Date = Date()) async throws -> CloudLeagueResponseDTO {
        let safeRoom = Self.sanitizeRoomCode(roomCode)
        let week = Self.isoWeekKey(for: date)
        guard var components = URLComponents(string: "\(baseURLString)/api/league") else {
            throw URLError(.badURL)
        }
        components.queryItems = [
            URLQueryItem(name: "room", value: safeRoom),
            URLQueryItem(name: "week", value: week)
        ]
        guard let url = components.url else { throw URLError(.badURL) }

        var request = URLRequest(url: url)
        request.httpMethod = "GET"
        request.setValue("application/json", forHTTPHeaderField: "Accept")

        let (data, response) = try await session.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            throw URLError(.badServerResponse)
        }
        return try JSONDecoder().decode(CloudLeagueResponseDTO.self, from: data)
    }
}
