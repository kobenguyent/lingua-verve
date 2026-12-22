import Foundation

// MARK: - Studio Audio Pack Models & Pronunciation Shadowing

public enum AudioPlaybackSource: String, Codable, Equatable, Sendable {
    case studioPack = "studio-pack"
    case neuralCache = "neural-cache"
    case neuralLive = "neural-live"
    case systemVoice = "system-voice"

    public var badgeLabel: String {
        switch self {
        case .studioPack: return "Studio"
        case .neuralCache: return "Neural Cached"
        case .neuralLive: return "Neural Live"
        case .systemVoice: return "On-Device"
        }
    }
}

public enum StudioAudioCategory: String, Codable, Equatable, Sendable {
    case examTrack = "exam_track"
    case preTest = "pre_test"
    case unitListening = "unit_listening"
    case funnyReading = "funny_reading"
    case crosswordClue = "crossword_clue"
    case connectionWord = "connection_word"
    case keyVocab = "key_vocab"
}

public struct StudioAudioPackEntry: Codable, Identifiable, Equatable, Sendable {
    public var id: String { languageId }
    public let languageId: String
    public let accentCode: String
    public let version: String
    public let title: String
    public let subtitle: String
    public let generatorEngine: String
    public let voicesUsed: [String]
    public let clipCount: Int
    public let durationSeconds: Double
    public let archiveBytes: Int64
    public let sha256: String
    public let downloadURL: String

    public init(
        languageId: String,
        accentCode: String,
        version: String,
        title: String,
        subtitle: String,
        generatorEngine: String,
        voicesUsed: [String],
        clipCount: Int,
        durationSeconds: Double,
        archiveBytes: Int64,
        sha256: String,
        downloadURL: String
    ) {
        self.languageId = languageId
        self.accentCode = accentCode
        self.version = version
        self.title = title
        self.subtitle = subtitle
        self.generatorEngine = generatorEngine
        self.voicesUsed = voicesUsed
        self.clipCount = clipCount
        self.durationSeconds = durationSeconds
        self.archiveBytes = archiveBytes
        self.sha256 = sha256
        self.downloadURL = downloadURL
    }
}

public struct StudioAudioPackIndex: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let releaseTag: String
    public let generatedAt: String
    public let packs: [StudioAudioPackEntry]

    public init(
        schemaVersion: Int = 1,
        releaseTag: String,
        generatedAt: String,
        packs: [StudioAudioPackEntry]
    ) {
        self.schemaVersion = schemaVersion
        self.releaseTag = releaseTag
        self.generatedAt = generatedAt
        self.packs = packs
    }
}

public struct StudioAudioClipEntry: Codable, Equatable, Sendable {
    public let trackId: String
    public let contentHash: String
    public let category: StudioAudioCategory
    public let relativePath: String
    public let durationSeconds: Double
    public let speakers: [String]
    public let bytes: Int64

    public init(
        trackId: String,
        contentHash: String,
        category: StudioAudioCategory,
        relativePath: String,
        durationSeconds: Double,
        speakers: [String],
        bytes: Int64
    ) {
        self.trackId = trackId
        self.contentHash = contentHash
        self.category = category
        self.relativePath = relativePath
        self.durationSeconds = durationSeconds
        self.speakers = speakers
        self.bytes = bytes
    }
}

public struct StudioAudioPackManifest: Codable, Equatable, Sendable {
    public let schemaVersion: Int
    public let languageId: String
    public let accentCode: String
    public let version: String
    public let format: String
    public let sampleRateHz: Int
    public let bitrateKbps: Int
    public let clips: [StudioAudioClipEntry]

    public init(
        schemaVersion: Int = 1,
        languageId: String,
        accentCode: String,
        version: String,
        format: String = "mp3",
        sampleRateHz: Int = 24000,
        bitrateKbps: Int = 96,
        clips: [StudioAudioClipEntry]
    ) {
        self.schemaVersion = schemaVersion
        self.languageId = languageId
        self.accentCode = accentCode
        self.version = version
        self.format = format
        self.sampleRateHz = sampleRateHz
        self.bitrateKbps = bitrateKbps
        self.clips = clips
    }
}

public enum StudioPackInstallState: Equatable, Sendable {
    case notInstalled
    case downloading(progress: Double)
    case verifying
    case installed(version: String, clipCount: Int, diskBytes: Int64)
    case failed(message: String)

    public var isInstalled: Bool {
        if case .installed = self { return true }
        return false
    }
}

public enum StudioAudioPackError: LocalizedError, Equatable, Sendable {
    case invalidURL(String)
    case untrustedDownloadHost(String)
    case downloadFailed(String)
    case sha256Mismatch(expected: String, actual: String)
    case archiveTooLarge(bytes: Int64)
    case unsafeArchiveEntry(String)
    case invalidManifest(String)
    case extractionFailed(String)

    public var errorDescription: String? {
        switch self {
        case .invalidURL(let raw):
            return "Invalid studio pack URL: \(raw)"
        case .untrustedDownloadHost(let host):
            return "Blocked download from untrusted host: \(host)"
        case .downloadFailed(let detail):
            return "Pack download failed: \(detail)"
        case .sha256Mismatch:
            return "Pack integrity check failed (SHA-256 mismatch)."
        case .archiveTooLarge:
            return "Pack exceeds the maximum allowed size."
        case .unsafeArchiveEntry(let entry):
            return "Rejected unsafe path in pack archive: \(entry)"
        case .invalidManifest(let detail):
            return "Invalid studio pack manifest: \(detail)"
        case .extractionFailed(let detail):
            return "Could not unpack studio audio archive: \(detail)"
        }
    }
}

public struct ShadowingComparisonResult: Equatable, Sendable {
    public let targetText: String
    public let spokenTranscript: String
    public let matchScore: Double
    public let matchedWords: [String]
    public let missedWords: [String]
    public let recordingDurationSeconds: Double
    public let recordedFileURL: URL

    public init(
        targetText: String,
        spokenTranscript: String,
        matchScore: Double,
        matchedWords: [String],
        missedWords: [String],
        recordingDurationSeconds: Double,
        recordedFileURL: URL
    ) {
        self.targetText = targetText
        self.spokenTranscript = spokenTranscript
        self.matchScore = matchScore
        self.matchedWords = matchedWords
        self.missedWords = missedWords
        self.recordingDurationSeconds = recordingDurationSeconds
        self.recordedFileURL = recordedFileURL
    }
}

public enum ShadowingPhase: Equatable, Sendable {
    case idle
    case recording
    case processing
    case comparingNative
    case comparingUser
    case ready
}
