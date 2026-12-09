import Foundation

/// Atomic, local-first rolling JSON backup manager stored in Apple's standard
/// `Application Support/LinguaVerve/backups/` directory (automatically covered by
/// Time Machine on macOS and iCloud Device Backup on iOS/iPadOS).
public struct LocalBackupManager: Sendable {
    public let backupDirectory: URL
    public let maxDailySnapshots: Int

    public static let latestFileName = "linguaverve-backup-latest.json"
    private static let dailyPrefix = "linguaverve-backup-"
    private static let dailySuffix = ".json"

    public init(backupDirectory: URL? = nil, maxDailySnapshots: Int = 7) {
        self.backupDirectory = backupDirectory ?? Self.defaultBackupDirectory()
        self.maxDailySnapshots = max(1, maxDailySnapshots)
    }

    public static func defaultBackupDirectory() -> URL {
        let base = FileManager.default.urls(for: .applicationSupportDirectory, in: .userDomainMask).first
            ?? FileManager.default.temporaryDirectory
        return base
            .appendingPathComponent("LinguaVerve", isDirectory: true)
            .appendingPathComponent("backups", isDirectory: true)
    }

    public var latestBackupURL: URL {
        backupDirectory.appendingPathComponent(Self.latestFileName, isDirectory: false)
    }

    /// Atomically writes `latest.json` and today's `YYYY-MM-DD.json` snapshot,
    /// then prunes daily snapshots older than `maxDailySnapshots`.
    public func writeSnapshot(
        _ state: LearnerProgressState,
        now: Date = Date(),
        calendar: Calendar = .current
    ) throws {
        let fm = FileManager.default
        if !fm.fileExists(atPath: backupDirectory.path) {
            try fm.createDirectory(at: backupDirectory, withIntermediateDirectories: true)
        }

        let encoder = JSONEncoder()
        encoder.outputFormatting = [.prettyPrinted, .sortedKeys]
        let data = try encoder.encode(state)

        // Atomic write guarantees a crash mid-write can never corrupt the backup file
        try data.write(to: latestBackupURL, options: .atomic)

        let dayKey = LearningPatternAnalyzer.dayKey(from: now, calendar: calendar)
        let dailyURL = backupDirectory.appendingPathComponent("\(Self.dailyPrefix)\(dayKey)\(Self.dailySuffix)", isDirectory: false)
        try data.write(to: dailyURL, options: .atomic)

        pruneOldDailySnapshots(fileManager: fm)
    }

    /// Lists daily backup snapshots sorted newest-first.
    public func listDailySnapshotURLs() -> [URL] {
        let fm = FileManager.default
        guard let urls = try? fm.contentsOfDirectory(
            at: backupDirectory,
            includingPropertiesForKeys: [.contentModificationDateKey],
            options: [.skipsHiddenFiles]
        ) else {
            return []
        }

        return urls
            .filter { url in
                let name = url.lastPathComponent
                return name.hasPrefix(Self.dailyPrefix)
                    && name.hasSuffix(Self.dailySuffix)
                    && name != Self.latestFileName
            }
            .sorted { $0.lastPathComponent > $1.lastPathComponent }
    }

    /// Decodes a `LearnerProgressState` from a JSON backup file (supports raw or `{ "state": ... }` wrapper).
    public func loadState(from url: URL) throws -> LearnerProgressState {
        let data = try Data(contentsOf: url)
        struct Wrapper: Decodable { let state: LearnerProgressState }
        if let wrapped = try? JSONDecoder().decode(Wrapper.self, from: data) {
            return wrapped.state
        }
        return try JSONDecoder().decode(LearnerProgressState.self, from: data)
    }

    /// Loads `linguaverve-backup-latest.json` if present and valid.
    public func loadLatestSnapshot() -> LearnerProgressState? {
        guard FileManager.default.fileExists(atPath: latestBackupURL.path) else { return nil }
        return try? loadState(from: latestBackupURL)
    }

    private func pruneOldDailySnapshots(fileManager: FileManager) {
        let dailyFiles = listDailySnapshotURLs()
        guard dailyFiles.count > maxDailySnapshots else { return }
        for staleURL in dailyFiles.dropFirst(maxDailySnapshots) {
            try? fileManager.removeItem(at: staleURL)
        }
    }
}
