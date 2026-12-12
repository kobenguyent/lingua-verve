import Foundation

/// Atomic disk-backed cache for AI-generated Play Path remix rounds and Guidebook phrases.
/// Keeps `UserDefaults` lean while making generated AI rounds instantly replayable offline.
public final class LocalPlayAICache: @unchecked Sendable {
    public static let maxRoundsPerNode = 5
    public static let maxGuidebookPhrases = 9

    private let fileURL: URL
    private let lock = NSLock()
    private var entries: [String: PlayAITopicCacheEntry] = [:]

    public init(directory: URL? = nil) {
        let baseDir = directory ?? Self.defaultCacheDirectory()
        self.fileURL = baseDir.appendingPathComponent("play-ai-cache-v1.json")
        self.entries = Self.loadFromDisk(url: fileURL)
    }

    public static func defaultCacheDirectory() -> URL {
        let appSupport = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return appSupport.appendingPathComponent("LinguaVerve", isDirectory: true)
    }

    public func rounds(for topicId: String, kind: PlayLessonKind) -> [PlayAIRemixRound] {
        lock.lock()
        defer { lock.unlock() }
        return entries[topicId]?.roundsByKind[kind.rawValue] ?? []
    }

    public func saveRound(_ round: PlayAIRemixRound) {
        lock.lock()
        defer { lock.unlock() }
        var entry = entries[round.topicId] ?? PlayAITopicCacheEntry(
            topicId: round.topicId,
            languageId: round.languageId
        )
        var list = entry.roundsByKind[round.kind.rawValue] ?? []
        list.removeAll { $0.id == round.id }
        list.append(round)
        if list.count > Self.maxRoundsPerNode {
            list = Array(list.suffix(Self.maxRoundsPerNode))
        }
        entry.roundsByKind[round.kind.rawValue] = list
        entry.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        entries[round.topicId] = entry
        persistLocked()
    }

    public func guidebookPhrases(for topicId: String) -> [GuidebookPhrase] {
        lock.lock()
        defer { lock.unlock() }
        return entries[topicId]?.guidebookPhrases ?? []
    }

    public func appendGuidebookPhrases(_ newPhrases: [GuidebookPhrase], topicId: String, languageId: String) -> [GuidebookPhrase] {
        lock.lock()
        defer { lock.unlock() }
        var entry = entries[topicId] ?? PlayAITopicCacheEntry(
            topicId: topicId,
            languageId: languageId
        )
        var existing = entry.guidebookPhrases
        var seen = Set(existing.map { $0.german.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) })
        for phrase in newPhrases {
            let key = phrase.german.lowercased().trimmingCharacters(in: .whitespacesAndNewlines)
            guard !key.isEmpty, seen.insert(key).inserted else { continue }
            existing.append(phrase)
        }
        if existing.count > Self.maxGuidebookPhrases {
            existing = Array(existing.suffix(Self.maxGuidebookPhrases))
        }
        entry.guidebookPhrases = existing
        entry.updatedAtISO = ISO8601DateFormatter().string(from: Date())
        entries[topicId] = entry
        persistLocked()
        return existing
    }

    public func clearAll() {
        lock.lock()
        defer { lock.unlock() }
        entries.removeAll()
        try? FileManager.default.removeItem(at: fileURL)
    }

    private static func loadFromDisk(url: URL) -> [String: PlayAITopicCacheEntry] {
        guard let data = try? Data(contentsOf: url),
              let decoded = try? JSONDecoder().decode([String: PlayAITopicCacheEntry].self, from: data) else {
            return [:]
        }
        return decoded
    }

    private func persistLocked() {
        let dir = fileURL.deletingLastPathComponent()
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        if let data = try? JSONEncoder().encode(entries) {
            try? data.write(to: fileURL, options: .atomic)
        }
    }
}
