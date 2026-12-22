import Foundation
import AVFoundation
import NaturalLanguage
import Observation
#if canImport(Speech)
import Speech
#endif

/// Ephemeral, privacy-first local shadowing recorder for the `ShadowCompare` workflow:
/// records user voice to `Caches/LinguaVerveShadowing/latest.m4a`, never uploads audio,
/// computes an on-device word-match breakdown, and supports back-to-back Native -> You replay.
@Observable
public final class ShadowingRecorderService: NSObject {
    public var phase: ShadowingPhase = .idle
    public var audioLevel: Double = 0.0
    public var lastResult: ShadowingComparisonResult?
    public var statusMessage: String?

    public let recordingDirectory: URL
    public let recordingFileURL: URL

    @ObservationIgnored private var recorder: AVAudioRecorder?
    @ObservationIgnored private var meterTimer: Timer?
    @ObservationIgnored private var maxDurationTask: Task<Void, Never>?
    @ObservationIgnored private var compareTask: Task<Void, Never>?
    @ObservationIgnored private var userPlayer: AVAudioPlayer?
    @ObservationIgnored private var recordingStartedAt: Date?
    @ObservationIgnored private var activeTargetText: String = ""
    @ObservationIgnored private var activeLanguageId: String = "english"
    @ObservationIgnored private var activeTrackId: String?

    public init(recordingDirectory: URL? = nil) {
        if let recordingDirectory {
            self.recordingDirectory = recordingDirectory
        } else {
            self.recordingDirectory = FileManager.default
                .urls(for: .cachesDirectory, in: .userDomainMask)
                .first?
                .appendingPathComponent("LinguaVerveShadowing", isDirectory: true)
                ?? FileManager.default.temporaryDirectory.appendingPathComponent("LinguaVerveShadowing", isDirectory: true)
        }
        self.recordingFileURL = self.recordingDirectory.appendingPathComponent("latest.m4a")
        super.init()
        try? FileManager.default.createDirectory(at: self.recordingDirectory, withIntermediateDirectories: true)
    }

    // MARK: - Word-Match Diff (Pure, Cross-Language)

    public static func computeWordMatch(
        targetText: String,
        spokenTranscript: String,
        languageId: String,
        durationSeconds: Double,
        fileURL: URL
    ) -> ShadowingComparisonResult {
        let lang = NativeAudioEngine.normalizeLanguageKey(languageId)
        let targetTokens = tokenize(targetText, languageId: lang)
        let spokenTokens = tokenize(spokenTranscript, languageId: lang)

        if targetTokens.isEmpty {
            return ShadowingComparisonResult(
                targetText: targetText,
                spokenTranscript: spokenTranscript,
                matchScore: 0,
                matchedWords: [],
                missedWords: [],
                recordingDurationSeconds: durationSeconds,
                recordedFileURL: fileURL
            )
        }

        // Multiset overlap preserves repeated word counts honestly
        var remainingSpoken: [String: Int] = [:]
        for tok in spokenTokens {
            remainingSpoken[normalizeToken(tok, languageId: lang), default: 0] += 1
        }

        var matched: [String] = []
        var missed: [String] = []
        for tok in targetTokens {
            let key = normalizeToken(tok, languageId: lang)
            if let count = remainingSpoken[key], count > 0 {
                matched.append(tok)
                remainingSpoken[key] = count - 1
            } else {
                missed.append(tok)
            }
        }

        let score = Double(matched.count) / Double(targetTokens.count)
        return ShadowingComparisonResult(
            targetText: targetText,
            spokenTranscript: spokenTranscript,
            matchScore: min(1.0, max(0.0, score)),
            matchedWords: matched,
            missedWords: missed,
            recordingDurationSeconds: durationSeconds,
            recordedFileURL: fileURL
        )
    }

    private static func tokenize(_ text: String, languageId: String) -> [String] {
        let cleaned = text.precomposedStringWithCanonicalMapping
        if languageId == "japanese" {
            let tokenizer = NLTokenizer(unit: .word)
            tokenizer.setLanguage(.japanese)
            tokenizer.string = cleaned
            var tokens: [String] = []
            tokenizer.enumerateTokens(in: cleaned.startIndex..<cleaned.endIndex) { range, _ in
                let tok = String(cleaned[range]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !tok.isEmpty && tok.unicodeScalars.contains(where: { CharacterSet.alphanumerics.contains($0) }) {
                    tokens.append(tok)
                }
                return true
            }
            if !tokens.isEmpty { return tokens }
        }

        return cleaned
            .components(separatedBy: CharacterSet.alphanumerics.union(CharacterSet(charactersIn: "'’")).inverted)
            .map { $0.trimmingCharacters(in: CharacterSet(charactersIn: "'’")) }
            .filter { !$0.isEmpty }
    }

    private static func normalizeToken(_ token: String, languageId: String) -> String {
        if languageId == "japanese" {
            return token.precomposedStringWithCanonicalMapping
        }
        return token
            .folding(options: [.diacriticInsensitive, .caseInsensitive], locale: Locale(identifier: "en_US_POSIX"))
            .lowercased()
    }

    // MARK: - Recording Control

    @MainActor
    public func startRecording(targetText: String, languageId: String, trackId: String? = nil) {
        stopPlaybackOnly()
        NativeAudioEngine.shared.stopSpeech()
        statusMessage = nil
        activeTargetText = targetText
        activeLanguageId = languageId
        activeTrackId = trackId

        try? FileManager.default.createDirectory(at: recordingDirectory, withIntermediateDirectories: true)
        try? FileManager.default.removeItem(at: recordingFileURL)

        let settings: [String: Any] = [
            AVFormatIDKey: Int(kAudioFormatMPEG4AAC),
            AVSampleRateKey: 24_000,
            AVNumberOfChannelsKey: 1,
            AVEncoderBitRateKey: 48_000,
            AVEncoderAudioQualityKey: AVAudioQuality.high.rawValue
        ]

        #if os(macOS)
        let micStatus = AVCaptureDevice.authorizationStatus(for: .audio)
        if micStatus == .denied || micStatus == .restricted {
            statusMessage = "Microphone access is disabled in System Settings → Privacy & Security."
            return
        }
        #endif

        do {
            let rec = try AVAudioRecorder(url: recordingFileURL, settings: settings)
            rec.isMeteringEnabled = true
            guard rec.record() else {
                statusMessage = "Could not start microphone recording. Check your input device."
                return
            }
            self.recorder = rec
            self.recordingStartedAt = Date()
            self.phase = .recording
            self.audioLevel = 0.08

            meterTimer?.invalidate()
            nonisolated(unsafe) let meterRec = rec
            meterTimer = Timer.scheduledTimer(withTimeInterval: 0.06, repeats: true) { [weak self] _ in
                guard meterRec.isRecording else { return }
                meterRec.updateMeters()
                let power = meterRec.averagePower(forChannel: 0)
                let norm = max(0.05, min(1.0, Double((power + 50) / 45)))
                Task { @MainActor [weak self] in
                    self?.audioLevel = norm
                }
            }

            maxDurationTask?.cancel()
            maxDurationTask = Task { @MainActor [weak self] in
                try? await Task.sleep(nanoseconds: 30_000_000_000)
                guard let self, self.phase == .recording else { return }
                await self.stopRecordingAndAnalyze()
            }
        } catch {
            statusMessage = "Microphone unavailable: \(error.localizedDescription)"
            phase = .idle
        }
    }

    @MainActor
    public func stopRecordingAndAnalyze() async {
        meterTimer?.invalidate()
        meterTimer = nil
        maxDurationTask?.cancel()
        maxDurationTask = nil

        let duration = recordingStartedAt.map { max(0.2, Date().timeIntervalSince($0)) } ?? 0.5
        recorder?.stop()
        recorder = nil
        audioLevel = 0

        guard FileManager.default.fileExists(atPath: recordingFileURL.path) else {
            phase = .idle
            return
        }

        phase = .processing
        let transcript = await transcribeOnDeviceIfAuthorized(url: recordingFileURL, languageId: activeLanguageId)
        let result = Self.computeWordMatch(
            targetText: activeTargetText,
            spokenTranscript: transcript,
            languageId: activeLanguageId,
            durationSeconds: duration,
            fileURL: recordingFileURL
        )
        self.lastResult = result
        self.phase = .ready
    }

    @MainActor
    public func playCompareSequence() {
        guard let result = lastResult,
              FileManager.default.fileExists(atPath: result.recordedFileURL.path) else { return }

        stopPlaybackOnly()
        compareTask = Task { @MainActor [weak self] in
            guard let self else { return }
            self.phase = .comparingNative
            let spoken = NativeAudioEngine.sanitizeToTargetLanguage(self.activeTargetText, languageId: self.activeLanguageId)
            let nativeURL = StudioAudioPackManager.shared.resolveAudioFileURL(
                trackId: self.activeTrackId,
                text: spoken,
                rawText: self.activeTargetText,
                languageId: self.activeLanguageId
            )

            if let nativeURL, let p = try? AVAudioPlayer(contentsOf: nativeURL) {
                self.userPlayer = p
                p.prepareToPlay()
                p.play()
                let ms = UInt64(max(0.3, p.duration) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ms)
            } else {
                NativeAudioEngine.shared.speak(
                    self.activeTargetText,
                    languageId: self.activeLanguageId,
                    slow: false,
                    trackId: self.activeTrackId
                )
                try? await Task.sleep(nanoseconds: 1_800_000_000)
            }
            if Task.isCancelled { return }

            try? await Task.sleep(nanoseconds: 350_000_000)
            if Task.isCancelled { return }

            self.phase = .comparingUser
            if let yp = try? AVAudioPlayer(contentsOf: result.recordedFileURL) {
                self.userPlayer = yp
                yp.prepareToPlay()
                yp.play()
                let ms = UInt64(max(0.3, yp.duration) * 1_000_000_000)
                try? await Task.sleep(nanoseconds: ms)
            }
            if !Task.isCancelled {
                self.phase = .ready
            }
        }
    }

    @MainActor
    public func stopPlaybackOnly() {
        compareTask?.cancel()
        compareTask = nil
        userPlayer?.stop()
        userPlayer = nil
        if phase == .comparingNative || phase == .comparingUser {
            phase = lastResult != nil ? .ready : .idle
        }
    }

    /// Stops recording/playback and deletes ephemeral local shadowing audio immediately (privacy guarantee).
    @MainActor
    public func cleanup() {
        meterTimer?.invalidate()
        meterTimer = nil
        maxDurationTask?.cancel()
        maxDurationTask = nil
        recorder?.stop()
        recorder = nil
        stopPlaybackOnly()
        lastResult = nil
        statusMessage = nil
        audioLevel = 0
        phase = .idle
        try? FileManager.default.removeItem(at: recordingFileURL)
    }

    private func transcribeOnDeviceIfAuthorized(url: URL, languageId: String) async -> String {
        #if canImport(Speech)
        guard SFSpeechRecognizer.authorizationStatus() == .authorized else {
            return ""
        }
        let localeId = NativeAudioEngine.bcp47LanguageCode(for: languageId)
        guard let recognizer = SFSpeechRecognizer(locale: Locale(identifier: localeId)),
              recognizer.isAvailable else {
            return ""
        }
        return await withCheckedContinuation { continuation in
            let req = SFSpeechURLRecognitionRequest(url: url)
            req.shouldReportPartialResults = false
            if #available(macOS 13.0, iOS 16.0, *), recognizer.supportsOnDeviceRecognition {
                req.requiresOnDeviceRecognition = true
            }
            var resumed = false
            recognizer.recognitionTask(with: req) { result, error in
                guard !resumed else { return }
                if let result, result.isFinal {
                    resumed = true
                    continuation.resume(returning: result.bestTranscription.formattedString)
                } else if error != nil {
                    resumed = true
                    continuation.resume(returning: "")
                }
            }
        }
        #else
        return ""
        #endif
    }
}
