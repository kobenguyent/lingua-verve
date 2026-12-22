import Foundation
import CryptoKit
import Observation

/// Manages downloadable, SHA-256-verified per-language offline Studio Audio Packs
/// (hosted on GitHub Releases, never committed to Git) with dual-key lookup
/// (`trackId` + normalized `contentHash`), Zip-Slip protection, and local sideloading.
@Observable
public final class StudioAudioPackManager {
    public static let shared = StudioAudioPackManager()

    public static let defaultReleaseTag = "studio-audio-v1"
    public static let defaultIndexURL = URL(
        string: "https://github.com/kobenguyent/lingua-verve/releases/download/\(defaultReleaseTag)/studio-audio-index.json"
    )!
    public static let allowedInitialDownloadPrefix = "https://github.com/kobenguyent/lingua-verve/releases/download/"
    public static let maxArchiveBytes: Int64 = 120 * 1024 * 1024
    public static let maxUncompressedBytes: Int64 = 160 * 1024 * 1024
    public static let supportedLanguages: [String] = ["german", "french", "english", "japanese"]

    private static let allowedArchiveExtensions: Set<String> = ["mp3", "m4a", "json"]

    public private(set) var index: StudioAudioPackIndex?
    public private(set) var installStates: [String: StudioPackInstallState] = [:]
    public private(set) var isRefreshingIndex: Bool = false
    public private(set) var lastIndexError: String?

    @ObservationIgnored public let baseDirectory: URL
    @ObservationIgnored private let lock = NSLock()
    @ObservationIgnored private var manifestsByLanguage: [String: StudioAudioPackManifest] = [:]
    @ObservationIgnored private var trackIndex: [String: (languageId: String, fileURL: URL)] = [:]
    @ObservationIgnored private var hashIndex: [String: (languageId: String, fileURL: URL)] = [:]
    @ObservationIgnored private var downloadTasks: [String: Task<Void, Never>] = [:]

    public init(baseDirectory: URL? = nil) {
        if let baseDirectory {
            self.baseDirectory = baseDirectory
        } else {
            let appSupport = FileManager.default
                .urls(for: .applicationSupportDirectory, in: .userDomainMask)
                .first?
                .appendingPathComponent("LinguaVerve/StudioAudioPacks", isDirectory: true)
                ?? FileManager.default.temporaryDirectory.appendingPathComponent("LinguaVerveStudioAudioPacks", isDirectory: true)
            self.baseDirectory = appSupport
        }
        try? FileManager.default.createDirectory(at: self.baseDirectory, withIntermediateDirectories: true)
        loadCachedIndex()
        scanInstalledPacks()
    }

    // MARK: - Canonical Shared Content Hash (Parity with scripts/studio-audio/generate_packs.py)

    public static func contentHash(text: String, languageId: String) -> String {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        let collapsed = text
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: #"\s+"#, with: " ", options: .regularExpression)
        let normalized = collapsed.precomposedStringWithCanonicalMapping.lowercased()
        let payload = "\(lang)|\(normalized)"
        let digest = SHA256.hash(data: Data(payload.utf8))
        return digest.prefix(12).map { String(format: "%02x", $0) }.joined()
    }

    public static func sha256Hex(of fileURL: URL) throws -> String {
        let handle = try FileHandle(forReadingFrom: fileURL)
        defer { try? handle.close() }
        var hasher = SHA256()
        while true {
            let chunk = try handle.read(upToCount: 65_536) ?? Data()
            if chunk.isEmpty { break }
            hasher.update(data: chunk)
        }
        return hasher.finalize().map { String(format: "%02x", $0) }.joined()
    }

    public static func isTrustedDownloadURL(_ url: URL) -> Bool {
        guard url.scheme?.lowercased() == "https" else { return false }
        return url.absoluteString.hasPrefix(allowedInitialDownloadPrefix)
    }

    // MARK: - Dual-Key Playback Resolution

    /// Resolves a local studio MP3 file URL by explicit `trackId` first, then normalized `contentHash`.
    public func resolveAudioFileURL(
        trackId: String? = nil,
        text: String,
        rawText: String? = nil,
        languageId: String
    ) -> URL? {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        lock.lock()
        defer { lock.unlock() }

        if let trackId, !trackId.isEmpty,
           let entry = trackIndex[trackId],
           FileManager.default.fileExists(atPath: entry.fileURL.path) {
            return entry.fileURL
        }

        let candidates = [text, rawText].compactMap { $0 }.filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        for candidate in candidates {
            let key = "\(lang)|\(Self.contentHash(text: candidate, languageId: lang))"
            if let entry = hashIndex[key], FileManager.default.fileExists(atPath: entry.fileURL.path) {
                return entry.fileURL
            }
        }
        return nil
    }

    public func isInstalled(languageId: String) -> Bool {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        return installStates[lang]?.isInstalled == true
    }

    public func installedSummary(for languageId: String) -> (version: String, clipCount: Int, diskBytes: Int64)? {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        if case .installed(let version, let clipCount, let diskBytes) = installStates[lang] {
            return (version, clipCount, diskBytes)
        }
        return nil
    }

    /// Returns a sample installed MP3 file URL for quick 1-tap listening preview in Voice Studio.
    public func sampleClipURL(for languageId: String) -> URL? {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        lock.lock()
        defer { lock.unlock() }
        if let manifest = manifestsByLanguage[lang] {
            let langDir = baseDirectory.appendingPathComponent(lang, isDirectory: true)
            let preferred = manifest.clips.first(where: { $0.category == .funnyReading || $0.category == .examTrack })
                ?? manifest.clips.first
            if let clip = preferred {
                let url = langDir.appendingPathComponent(clip.relativePath)
                if FileManager.default.fileExists(atPath: url.path) {
                    return url
                }
            }
        }
        return nil
    }

    public func fallbackPackEntry(for languageId: String) -> StudioAudioPackEntry {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        if let existing = index?.packs.first(where: { $0.languageId == lang }) {
            return existing
        }
        let meta: (short: String, accent: String, title: String, subtitle: String, voices: [String])
        switch lang {
        case "german":
            meta = ("de", "de-DE", "German Studio Voices", "Hochdeutsch · Multi-speaker neural voices", ["de_DE-thorsten-high", "de_DE-kerstin-low"])
        case "french":
            meta = ("fr", "fr-FR", "French Studio Voices", "Standard Parisian · Multi-speaker neural voices", ["ff_siwis", "fr_FR-tom-medium"])
        case "japanese":
            meta = ("ja", "ja-JP", "Japanese Studio Voices", "Standard Tokyo · Multi-speaker neural voices", ["jf_alpha", "jm_kumo"])
        default:
            meta = ("en", "en-GB", "English Studio Voices", "British RP · Multi-speaker neural voices", ["bf_emma", "bm_george"])
        }
        return StudioAudioPackEntry(
            languageId: lang,
            accentCode: meta.accent,
            version: "1.0.0",
            title: meta.title,
            subtitle: meta.subtitle,
            generatorEngine: "open-source-local-tts",
            voicesUsed: meta.voices,
            clipCount: 0,
            durationSeconds: 0,
            archiveBytes: 0,
            sha256: "",
            downloadURL: "\(Self.allowedInitialDownloadPrefix)\(Self.defaultReleaseTag)/studio-audio-\(meta.short)-v1.zip"
        )
    }

    // MARK: - Scan & Index Management

    public func scanInstalledPacks() {
        var newManifests: [String: StudioAudioPackManifest] = [:]
        var newTrackIndex: [String: (String, URL)] = [:]
        var newHashIndex: [String: (String, URL)] = [:]
        var newStates: [String: StudioPackInstallState] = [:]

        for lang in Self.supportedLanguages {
            let langDir = baseDirectory.appendingPathComponent(lang, isDirectory: true)
            let manifestURL = langDir.appendingPathComponent("manifest.json")
            guard let data = try? Data(contentsOf: manifestURL),
                  let manifest = try? JSONDecoder().decode(StudioAudioPackManifest.self, from: data),
                  let validPairs = try? Self.validateManifestPaths(manifest: manifest, inside: langDir) else {
                newStates[lang] = .notInstalled
                continue
            }

            newManifests[lang] = manifest
            var totalBytes: Int64 = 0
            for (clip, resolvedURL) in validPairs {
                newTrackIndex[clip.trackId] = (lang, resolvedURL)
                newHashIndex["\(lang)|\(clip.contentHash)"] = (lang, resolvedURL)
                totalBytes += clip.bytes
            }
            if totalBytes == 0 {
                totalBytes = Self.directorySizeBytes(at: langDir)
            }
            newStates[lang] = .installed(version: manifest.version, clipCount: validPairs.count, diskBytes: totalBytes)
        }

        lock.lock()
        manifestsByLanguage = newManifests
        trackIndex = newTrackIndex
        hashIndex = newHashIndex
        lock.unlock()

        for (lang, state) in newStates {
            if case .downloading = installStates[lang] { continue }
            if case .verifying = installStates[lang] { continue }
            installStates[lang] = state
        }
    }

    private func loadCachedIndex() {
        let cachedURL = baseDirectory.appendingPathComponent("index-cache.json")
        if let data = try? Data(contentsOf: cachedURL),
           let decoded = try? JSONDecoder().decode(StudioAudioPackIndex.self, from: data) {
            self.index = decoded
        }
    }

    @MainActor
    public func refreshIndex(from url: URL = defaultIndexURL) async {
        guard !isRefreshingIndex else { return }
        guard Self.isTrustedDownloadURL(url) else {
            lastIndexError = StudioAudioPackError.untrustedDownloadHost(url.host ?? "").localizedDescription
            return
        }
        isRefreshingIndex = true
        lastIndexError = nil
        defer { isRefreshingIndex = false }

        do {
            var req = URLRequest(url: url)
            req.timeoutInterval = 12
            let (data, resp) = try await URLSession.shared.data(for: req)
            guard let http = resp as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
                let code = (resp as? HTTPURLResponse)?.statusCode ?? 0
                if code == 404 {
                    lastIndexError = "Studio packs are not published yet. Generate & import locally via \"Import Local Pack…\"."
                } else {
                    lastIndexError = "Could not fetch pack catalog (HTTP \(code))."
                }
                return
            }
            let decoded = try JSONDecoder().decode(StudioAudioPackIndex.self, from: data)
            self.index = decoded
            let cachedURL = baseDirectory.appendingPathComponent("index-cache.json")
            try? data.write(to: cachedURL, options: .atomic)
        } catch {
            lastIndexError = "Offline or catalog unreachable — installed packs remain ready offline."
        }
    }

    // MARK: - Download, Verify & Atomic Install

    @MainActor
    public func startDownload(for entry: StudioAudioPackEntry) {
        let lang = NativeAudioEngine.normalizeLanguageKey(entry.languageId)
        cancelDownload(for: lang)
        installStates[lang] = .downloading(progress: 0.0)

        let task = Task { @MainActor [weak self] in
            guard let self else { return }
            do {
                guard let url = URL(string: entry.downloadURL) else {
                    throw StudioAudioPackError.invalidURL(entry.downloadURL)
                }
                guard Self.isTrustedDownloadURL(url) else {
                    throw StudioAudioPackError.untrustedDownloadHost(url.host ?? "")
                }
                guard !entry.sha256.isEmpty else {
                    throw StudioAudioPackError.downloadFailed("Pack checksum missing from catalog.")
                }
                let localZip = try await self.downloadFile(from: url) { [weak self] progress in
                    Task { @MainActor in
                        self?.installStates[lang] = .downloading(progress: progress)
                    }
                }
                defer { try? FileManager.default.removeItem(at: localZip) }

                self.installStates[lang] = .verifying
                try self.installPackArchive(
                    zipURL: localZip,
                    expectedLanguageId: lang,
                    expectedSHA256: entry.sha256
                )
            } catch is CancellationError {
                self.scanInstalledPacks()
            } catch {
                self.installStates[lang] = .failed(message: error.localizedDescription)
            }
            self.downloadTasks.removeValue(forKey: lang)
        }
        downloadTasks[lang] = task
    }

    @MainActor
    public func cancelDownload(for languageId: String) {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        downloadTasks[lang]?.cancel()
        downloadTasks.removeValue(forKey: lang)
    }

    /// Imports a locally generated `.zip` archive or extracted pack directory for instant offline QA.
    @discardableResult
    public func importLocalPack(at url: URL) throws -> StudioAudioPackManifest {
        let fm = FileManager.default
        var isDir: ObjCBool = false
        guard fm.fileExists(atPath: url.path, isDirectory: &isDir) else {
            throw StudioAudioPackError.invalidManifest("Selected file does not exist.")
        }
        if isDir.boolValue {
            return try installExtractedDirectory(sourceDir: url)
        }
        return try installPackArchive(zipURL: url, expectedLanguageId: nil, expectedSHA256: nil)
    }

    /// Validates SHA-256 (when provided), inspects entries for Zip-Slip/symlink/size safety,
    /// extracts into a temp staging directory, validates `manifest.json`, and atomically swaps into place.
    @discardableResult
    public func installPackArchive(
        zipURL: URL,
        expectedLanguageId: String? = nil,
        expectedSHA256: String? = nil
    ) throws -> StudioAudioPackManifest {
        let fm = FileManager.default
        let attrs = try fm.attributesOfItem(atPath: zipURL.path)
        let zipBytes = (attrs[.size] as? NSNumber)?.int64Value ?? 0
        if zipBytes > Self.maxArchiveBytes {
            throw StudioAudioPackError.archiveTooLarge(bytes: zipBytes)
        }

        if let expected = expectedSHA256?.trimmingCharacters(in: .whitespacesAndNewlines).lowercased(),
           !expected.isEmpty {
            let actual = try Self.sha256Hex(of: zipURL).lowercased()
            if actual != expected {
                throw StudioAudioPackError.sha256Mismatch(expected: expected, actual: actual)
            }
        }

        // Security audit every zip entry before extraction (prevents Zip-Slip, symlinks, zip bombs)
        try Self.auditZipArchive(at: zipURL)

        let stagingDir = baseDirectory.appendingPathComponent(".staging-\(UUID().uuidString)", isDirectory: true)
        try fm.createDirectory(at: stagingDir, withIntermediateDirectories: true)
        defer { try? fm.removeItem(at: stagingDir) }

        #if os(macOS)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/unzip")
        proc.arguments = ["-q", "-o", zipURL.path, "-d", stagingDir.path]
        let errPipe = Pipe()
        proc.standardError = errPipe
        try proc.run()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else {
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw StudioAudioPackError.extractionFailed(errText.isEmpty ? "unzip exited \(proc.terminationStatus)" : errText)
        }
        #else
        throw StudioAudioPackError.extractionFailed("Archive extraction is supported on macOS.")
        #endif

        // Reject any symbolic link that somehow slipped through
        if let enumerator = fm.enumerator(at: stagingDir, includingPropertiesForKeys: [.isSymbolicLinkKey]) {
            for case let itemURL as URL in enumerator {
                let vals = try itemURL.resourceValues(forKeys: [.isSymbolicLinkKey])
                if vals.isSymbolicLink == true {
                    throw StudioAudioPackError.unsafeArchiveEntry(itemURL.lastPathComponent)
                }
            }
        }

        return try finalizeInstall(fromStaging: stagingDir, expectedLanguageId: expectedLanguageId)
    }

    private func installExtractedDirectory(sourceDir: URL) throws -> StudioAudioPackManifest {
        let fm = FileManager.default
        let stagingDir = baseDirectory.appendingPathComponent(".staging-\(UUID().uuidString)", isDirectory: true)
        defer { try? fm.removeItem(at: stagingDir) }
        try fm.copyItem(at: sourceDir, to: stagingDir)
        return try finalizeInstall(fromStaging: stagingDir, expectedLanguageId: nil)
    }

    private func finalizeInstall(
        fromStaging stagingDir: URL,
        expectedLanguageId: String?
    ) throws -> StudioAudioPackManifest {
        let fm = FileManager.default
        let manifestURL = stagingDir.appendingPathComponent("manifest.json")
        guard let data = try? Data(contentsOf: manifestURL),
              let manifest = try? JSONDecoder().decode(StudioAudioPackManifest.self, from: data) else {
            throw StudioAudioPackError.invalidManifest("manifest.json is missing or unreadable.")
        }

        let lang = NativeAudioEngine.normalizeLanguageKey(manifest.languageId)
        if let expectedLanguageId, lang != NativeAudioEngine.normalizeLanguageKey(expectedLanguageId) {
            throw StudioAudioPackError.invalidManifest("Expected '\(expectedLanguageId)' pack but found '\(lang)'.")
        }

        _ = try Self.validateManifestPaths(manifest: manifest, inside: stagingDir)

        let totalBytes = Self.directorySizeBytes(at: stagingDir)
        if totalBytes > Self.maxUncompressedBytes {
            throw StudioAudioPackError.archiveTooLarge(bytes: totalBytes)
        }

        let finalDir = baseDirectory.appendingPathComponent(lang, isDirectory: true)
        let backupDir = baseDirectory.appendingPathComponent(".backup-\(UUID().uuidString)", isDirectory: true)

        if fm.fileExists(atPath: finalDir.path) {
            try fm.moveItem(at: finalDir, to: backupDir)
        }
        do {
            try fm.moveItem(at: stagingDir, to: finalDir)
            try? fm.removeItem(at: backupDir)
        } catch {
            if fm.fileExists(atPath: backupDir.path) {
                try? fm.moveItem(at: backupDir, to: finalDir)
            }
            throw error
        }

        scanInstalledPacks()
        return manifest
    }

    public func removePack(for languageId: String) {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        let langDir = baseDirectory.appendingPathComponent(lang, isDirectory: true)
        try? FileManager.default.removeItem(at: langDir)
        scanInstalledPacks()
    }

    // MARK: - Archive Security Auditors

    public static func auditZipArchive(at zipURL: URL) throws {
        #if os(macOS)
        let proc = Process()
        proc.executableURL = URL(fileURLWithPath: "/usr/bin/zipinfo")
        proc.arguments = ["-l", zipURL.path]
        let outPipe = Pipe()
        let errPipe = Pipe()
        proc.standardOutput = outPipe
        proc.standardError = errPipe
        try proc.run()
        proc.waitUntilExit()
        guard proc.terminationStatus == 0 else {
            let errText = String(data: errPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
            throw StudioAudioPackError.extractionFailed(errText.isEmpty ? "Corrupt ZIP archive" : errText)
        }
        let listing = String(data: outPipe.fileHandleForReading.readDataToEndOfFile(), encoding: .utf8) ?? ""
        var totalUncompressed: Int64 = 0

        for line in listing.split(separator: "\n") {
            let s = line.trimmingCharacters(in: .whitespaces)
            // Skip header / summary lines
            if s.hasPrefix("Archive:") || s.hasPrefix("Zip file size:") || s.contains("bytes uncompressed") {
                continue
            }
            // zipinfo -l format: permissions version os size type comp date time path
            let parts = s.split(maxSplits: 9, omittingEmptySubsequences: true, whereSeparator: { $0.isWhitespace })
            guard parts.count >= 10 else { continue }
            let perms = String(parts[0])
            let sizeBytes = Int64(parts[3]) ?? 0
            let entryPath = String(parts[9])

            if perms.hasPrefix("l") {
                throw StudioAudioPackError.unsafeArchiveEntry(entryPath)
            }
            if entryPath.hasPrefix("/") || entryPath.hasPrefix("\\") || entryPath.contains("\\") {
                throw StudioAudioPackError.unsafeArchiveEntry(entryPath)
            }
            let components = entryPath.split(separator: "/").map(String.init)
            if components.contains("..") {
                throw StudioAudioPackError.unsafeArchiveEntry(entryPath)
            }
            if !entryPath.hasSuffix("/") {
                let ext = (entryPath as NSString).pathExtension.lowercased()
                if !allowedArchiveExtensions.contains(ext) {
                    throw StudioAudioPackError.unsafeArchiveEntry(entryPath)
                }
            }
            totalUncompressed += sizeBytes
            if totalUncompressed > maxUncompressedBytes {
                throw StudioAudioPackError.archiveTooLarge(bytes: totalUncompressed)
            }
        }
        #endif
    }

    public static func validateManifestPaths(
        manifest: StudioAudioPackManifest,
        inside rootDir: URL
    ) throws -> [(StudioAudioClipEntry, URL)] {
        let rootPath = rootDir.standardizedFileURL.path
        let rootPrefix = rootPath.hasSuffix("/") ? rootPath : rootPath + "/"
        var pairs: [(StudioAudioClipEntry, URL)] = []

        for clip in manifest.clips {
            let rel = clip.relativePath.trimmingCharacters(in: .whitespacesAndNewlines)
            if rel.isEmpty || rel.hasPrefix("/") || rel.contains("\\") || rel.split(separator: "/").contains("..") {
                throw StudioAudioPackError.unsafeArchiveEntry(rel)
            }
            let resolved = rootDir.appendingPathComponent(rel).standardizedFileURL
            guard resolved.path.hasPrefix(rootPrefix) else {
                throw StudioAudioPackError.unsafeArchiveEntry(rel)
            }
            let ext = resolved.pathExtension.lowercased()
            guard ext == "mp3" || ext == "m4a" else {
                throw StudioAudioPackError.unsafeArchiveEntry(rel)
            }
            guard FileManager.default.fileExists(atPath: resolved.path) else {
                throw StudioAudioPackError.invalidManifest("Missing audio file referenced by manifest: \(rel)")
            }
            pairs.append((clip, resolved))
        }
        return pairs
    }

    private static func directorySizeBytes(at url: URL) -> Int64 {
        let fm = FileManager.default
        guard let enumerator = fm.enumerator(at: url, includingPropertiesForKeys: [.fileSizeKey]) else {
            return 0
        }
        var total: Int64 = 0
        for case let fileURL as URL in enumerator {
            if let size = try? fileURL.resourceValues(forKeys: [.fileSizeKey]).fileSize {
                total += Int64(size)
            }
        }
        return total
    }

    // MARK: - Streaming Download Helper

    private func downloadFile(
        from url: URL,
        onProgress: @escaping @Sendable (Double) -> Void
    ) async throws -> URL {
        let delegate = PackDownloadProgressDelegate(onProgress: onProgress)
        let session = URLSession(configuration: .ephemeral, delegate: delegate, delegateQueue: nil)
        defer { session.finishTasksAndInvalidate() }

        let (tempURL, response) = try await session.download(from: url)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode) else {
            try? FileManager.default.removeItem(at: tempURL)
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw StudioAudioPackError.downloadFailed("HTTP \(code)")
        }
        let persistentTemp = baseDirectory.appendingPathComponent(".dl-\(UUID().uuidString).zip")
        try? FileManager.default.removeItem(at: persistentTemp)
        try FileManager.default.moveItem(at: tempURL, to: persistentTemp)
        return persistentTemp
    }
}

private final class PackDownloadProgressDelegate: NSObject, URLSessionDownloadDelegate, @unchecked Sendable {
    let onProgress: @Sendable (Double) -> Void

    init(onProgress: @escaping @Sendable (Double) -> Void) {
        self.onProgress = onProgress
    }

    func urlSession(_ session: URLSession, downloadTask: URLSessionDownloadTask, didFinishDownloadingTo location: URL) {
        // Handled by async download(from:)
    }

    func urlSession(
        _ session: URLSession,
        downloadTask: URLSessionDownloadTask,
        didWriteData bytesWritten: Int64,
        totalBytesWritten: Int64,
        totalBytesExpectedToWrite: Int64
    ) {
        guard totalBytesExpectedToWrite > 0 else { return }
        let fraction = min(1.0, max(0.0, Double(totalBytesWritten) / Double(totalBytesExpectedToWrite)))
        onProgress(fraction)
    }
}
