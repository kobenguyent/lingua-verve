import XCTest
import Foundation
@testable import LinguaVerveCore

final class ShadowingAndVoiceRoutingTests: XCTestCase {
    func testVoiceSettingsDecodesLegacyPayloadWithSafeDefaults() throws {
        let legacyJSON = """
        {
          "provider": "system",
          "accents": { "german": "de-AT" },
          "preferredSystemVoices": {},
          "rateMultiplier": 1.0,
          "speakingStyle": "natural",
          "endpoint": "https://api.openai.com/v1/audio/speech",
          "apiKey": "",
          "model": "gpt-4o-mini-tts",
          "neuralVoice": "coral",
          "reuseOpenAIKey": true,
          "reuseGeminiKey": true
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(VoiceSettings.self, from: legacyJSON)
        XCTAssertTrue(decoded.preferStudioPacks)
        XCTAssertEqual(decoded.preferredNeuralVoices, [:])
        XCTAssertEqual(decoded.accents["german"], "de-AT")
    }

    func testPerLanguageNeuralVoiceRoutingPicksNativeVoice() {
        var cfg = VoiceSettings(
            provider: .localOpenAI,
            neuralVoice: "bf_emma",
            preferredNeuralVoices: ["japanese": "jm_kumo"]
        )
        // Explicit override wins
        XCTAssertEqual(NativeAudioEngine.resolveSingleSpeakerVoice(cfg: cfg, bcp47: "ja-JP"), "jm_kumo")
        // English Kokoro voice stays for English
        XCTAssertEqual(NativeAudioEngine.resolveSingleSpeakerVoice(cfg: cfg, bcp47: "en-GB"), "bf_emma")
        // English Kokoro voice does NOT leak to German or French
        XCTAssertEqual(NativeAudioEngine.resolveSingleSpeakerVoice(cfg: cfg, bcp47: "de-DE"), "de_DE-thorsten-high")
        XCTAssertEqual(NativeAudioEngine.resolveSingleSpeakerVoice(cfg: cfg, bcp47: "fr-FR"), "ff_siwis")

        // Clearing override restores language-appropriate default
        cfg.preferredNeuralVoices.removeValue(forKey: "japanese")
        XCTAssertEqual(NativeAudioEngine.resolveSingleSpeakerVoice(cfg: cfg, bcp47: "ja-JP"), "jf_alpha")
    }

    func testPlaybackRateClampsSafelyForSlowAndNormalModes() {
        XCTAssertEqual(NativeAudioEngine.clampedStudioPlaybackRate(slow: false, rateMultiplier: 1.0), 1.0, accuracy: 0.001)
        XCTAssertEqual(NativeAudioEngine.clampedStudioPlaybackRate(slow: true, rateMultiplier: 1.0), 0.82, accuracy: 0.001)
        XCTAssertEqual(NativeAudioEngine.clampedStudioPlaybackRate(slow: true, rateMultiplier: 0.75), 0.75, accuracy: 0.001)
        XCTAssertEqual(NativeAudioEngine.clampedStudioPlaybackRate(slow: false, rateMultiplier: 1.50), 1.25, accuracy: 0.001)
    }

    func testWordMatchDiffHandlesDiacriticsAndPunctuation() {
        let dummyURL = URL(fileURLWithPath: "/tmp/dummy.m4a")
        let result = ShadowingRecorderService.computeWordMatch(
            targetText: "Guten Morgen, ich möchte einen Café!",
            spokenTranscript: "guten morgen ich mochte einen",
            languageId: "german",
            durationSeconds: 2.4,
            fileURL: dummyURL
        )
        XCTAssertEqual(result.matchedWords.count, 5)
        XCTAssertEqual(result.missedWords, ["Café"])
        XCTAssertEqual(result.matchScore, 5.0 / 6.0, accuracy: 0.001)
    }

    func testWordMatchDiffSupportsJapaneseText() {
        let dummyURL = URL(fileURLWithPath: "/tmp/dummy.m4a")
        let result = ShadowingRecorderService.computeWordMatch(
            targetText: "こんにちは、今日はいい天気ですね。",
            spokenTranscript: "こんにちは 今日は いい天気",
            languageId: "japanese",
            durationSeconds: 3.0,
            fileURL: dummyURL
        )
        XCTAssertGreaterThan(result.matchScore, 0.4)
        XCTAssertFalse(result.matchedWords.isEmpty)
    }

    @MainActor
    func testShadowingRecorderCleansUpTempFile() throws {
        let dir = FileManager.default.temporaryDirectory
            .appendingPathComponent("ShadowingCleanup-\(UUID().uuidString)", isDirectory: true)
        let service = ShadowingRecorderService(recordingDirectory: dir)
        defer { try? FileManager.default.removeItem(at: dir) }

        try Data("fake-audio".utf8).write(to: service.recordingFileURL)
        XCTAssertTrue(FileManager.default.fileExists(atPath: service.recordingFileURL.path))

        service.cleanup()
        XCTAssertFalse(FileManager.default.fileExists(atPath: service.recordingFileURL.path))
        XCTAssertEqual(service.phase, .idle)
        XCTAssertNil(service.lastResult)
    }
}
