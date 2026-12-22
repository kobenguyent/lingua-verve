import Foundation
import AVFoundation
import CryptoKit
import NaturalLanguage
import Observation

#if os(macOS)
import AppKit
#elseif canImport(UIKit)
import UIKit
import AudioToolbox
#endif

// MARK: - Human Voice & Multi-Accent Models

public enum VoiceProviderType: String, Codable, CaseIterable, Identifiable, Sendable {
    case system = "system"
    case gemini = "gemini"
    case openai = "openai"
    case elevenlabs = "elevenlabs"
    case localOpenAI = "local-openai"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .system: return "On-Device Siri / Neural (Free · Offline)"
        case .gemini: return "Google Gemini Native Dialogue (2.5 Flash TTS)"
        case .openai: return "OpenAI Human TTS (gpt-4o-mini-tts)"
        case .elevenlabs: return "ElevenLabs Ultra-Human Voices (v3 & v2)"
        case .localOpenAI: return "Local Neural TTS (MLX-Audio / Kokoro / Piper)"
        }
    }

    public var shortLabel: String {
        switch self {
        case .system: return "Siri / Neural"
        case .gemini: return "Gemini TTS"
        case .openai: return "OpenAI TTS"
        case .elevenlabs: return "ElevenLabs"
        case .localOpenAI: return "Local Neural"
        }
    }

    public var defaultEndpoint: String {
        switch self {
        case .system: return ""
        case .gemini: return "https://generativelanguage.googleapis.com/v1beta/models"
        case .openai: return "https://api.openai.com/v1/audio/speech"
        case .elevenlabs: return "https://api.elevenlabs.io/v1/text-to-speech"
        case .localOpenAI: return "http://localhost:8000/v1/audio/speech"
        }
    }

    public var defaultModel: String {
        switch self {
        case .system: return "system-neural"
        case .gemini: return "gemini-2.5-flash-preview-tts"
        case .openai: return "gpt-4o-mini-tts"
        case .elevenlabs: return "eleven_multilingual_v2"
        case .localOpenAI: return "mlx-community/Kokoro-82M-bf16"
        }
    }

    public var defaultVoice: String {
        switch self {
        case .system: return ""
        case .gemini: return "Aoede"
        case .openai: return "coral"
        case .elevenlabs: return "JBFqnCBsd6RMkjVDRZzb"
        case .localOpenAI: return "bf_emma"
        }
    }

    public var suggestedModels: [String] {
        switch self {
        case .system: return ["system-neural"]
        case .gemini: return ["gemini-2.5-flash-preview-tts", "gemini-2.5-pro-preview-tts"]
        case .openai: return ["gpt-4o-mini-tts", "tts-1-hd", "tts-1"]
        case .elevenlabs: return ["eleven_v3", "eleven_multilingual_v2", "eleven_flash_v2_5"]
        case .localOpenAI: return ["kokoro", "mlx-community/Kokoro-82M-bf16", "mlx-community/chatterbox-multilingual", "tts-1"]
        }
    }

    public var requiresAPIKey: Bool {
        self == .gemini || self == .openai || self == .elevenlabs
    }

    public var setupHint: String {
        switch self {
        case .system:
            return "Prioritizes Siri Neural, Gryphon Neural, and Apple Enhanced/Premium voices while blocking legacy robotic/Eloquence voices. Works 100% offline."
        case .gemini:
            return "Renders 2-speaker English & German dialogues in a single API call with genuine human breaths, reactions, and natural turn-taking. Reuses your Gemini AI key."
        case .openai:
            return "Uses gpt-4o-mini-tts with accent & conversational turn-context instructions so British, American, Australian, Irish, Indian, Austrian & Swiss accents sound genuinely human."
        case .elevenlabs:
            return "Lifelike multilingual human voices with continuous turn prosody (previous/next text context), language locking, and expressive style tuning."
        case .localOpenAI:
            return "100% private local neural voices via MLX-Audio (Apple Silicon GPU, port 8000), Kokoro-FastAPI (port 8880), or Speaches/Piper (port 8000). No cloud key required."
        }
    }
}

public enum VoiceSpeakingStyle: String, Codable, CaseIterable, Identifiable, Sendable {
    case natural = "natural"
    case tutor = "tutor"
    case conversational = "conversational"
    case broadcast = "broadcast"

    public var id: String { rawValue }

    public var label: String {
        switch self {
        case .natural: return "Natural Human"
        case .tutor: return "Warm Language Coach"
        case .conversational: return "Conversational Friend"
        case .broadcast: return "Crisp News Broadcast"
        }
    }
}

public struct AccentOption: Identifiable, Equatable, Sendable {
    public var id: String { code }
    public let code: String
    public let languageId: String
    public let flag: String
    public let label: String
    public let region: String
    public let sampleText: String
    public let neuralHint: String

    public init(
        code: String,
        languageId: String,
        flag: String,
        label: String,
        region: String,
        sampleText: String,
        neuralHint: String
    ) {
        self.code = code
        self.languageId = languageId
        self.flag = flag
        self.label = label
        self.region = region
        self.sampleText = sampleText
        self.neuralHint = neuralHint
    }
}

public struct NeuralVoicePreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let note: String

    public init(id: String, label: String, note: String) {
        self.id = id
        self.label = label
        self.note = note
    }
}

public struct LocalTTSServerPreset: Identifiable, Equatable, Sendable {
    public let id: String
    public let label: String
    public let endpoint: String
    public let model: String
    public let voice: String
    public let note: String

    public init(id: String, label: String, endpoint: String, model: String, voice: String, note: String) {
        self.id = id
        self.label = label
        self.endpoint = endpoint
        self.model = model
        self.voice = voice
        self.note = note
    }
}

public struct VoiceSettings: Codable, Equatable, Sendable {
    public var provider: VoiceProviderType
    public var accents: [String: String]
    public var preferredSystemVoices: [String: String]
    public var rateMultiplier: Double
    public var speakingStyle: VoiceSpeakingStyle
    public var endpoint: String
    public var apiKey: String
    public var model: String
    public var neuralVoice: String
    public var reuseOpenAIKey: Bool
    public var reuseGeminiKey: Bool
    public var preferStudioPacks: Bool
    public var preferredNeuralVoices: [String: String]

    public init(
        provider: VoiceProviderType = .system,
        accents: [String: String] = [
            "english": "en-GB",
            "german": "de-DE",
            "spanish": "es-ES",
            "french": "fr-FR",
            "japanese": "ja-JP"
        ],
        preferredSystemVoices: [String: String] = [:],
        rateMultiplier: Double = 1.0,
        speakingStyle: VoiceSpeakingStyle = .natural,
        endpoint: String = VoiceProviderType.openai.defaultEndpoint,
        apiKey: String = "",
        model: String = VoiceProviderType.openai.defaultModel,
        neuralVoice: String = VoiceProviderType.openai.defaultVoice,
        reuseOpenAIKey: Bool = true,
        reuseGeminiKey: Bool = true,
        preferStudioPacks: Bool = true,
        preferredNeuralVoices: [String: String] = [:]
    ) {
        self.provider = provider
        self.accents = accents
        self.preferredSystemVoices = preferredSystemVoices
        self.rateMultiplier = rateMultiplier
        self.speakingStyle = speakingStyle
        self.endpoint = endpoint
        self.apiKey = apiKey
        self.model = model
        self.neuralVoice = neuralVoice
        self.reuseOpenAIKey = reuseOpenAIKey
        self.reuseGeminiKey = reuseGeminiKey
        self.preferStudioPacks = preferStudioPacks
        self.preferredNeuralVoices = preferredNeuralVoices
    }

    public init(from decoder: Decoder) throws {
        let container = try decoder.container(keyedBy: CodingKeys.self)
        self.provider = try container.decodeIfPresent(VoiceProviderType.self, forKey: .provider) ?? .system
        var decodedAccents = try container.decodeIfPresent([String: String].self, forKey: .accents) ?? [:]
        for (k, v) in ["english": "en-GB", "german": "de-DE", "spanish": "es-ES", "french": "fr-FR", "japanese": "ja-JP"] where decodedAccents[k] == nil {
            decodedAccents[k] = v
        }
        self.accents = decodedAccents
        self.preferredSystemVoices = try container.decodeIfPresent([String: String].self, forKey: .preferredSystemVoices) ?? [:]
        self.rateMultiplier = try container.decodeIfPresent(Double.self, forKey: .rateMultiplier) ?? 1.0
        self.speakingStyle = try container.decodeIfPresent(VoiceSpeakingStyle.self, forKey: .speakingStyle) ?? .natural
        self.endpoint = try container.decodeIfPresent(String.self, forKey: .endpoint) ?? VoiceProviderType.openai.defaultEndpoint
        self.apiKey = try container.decodeIfPresent(String.self, forKey: .apiKey) ?? ""
        self.model = try container.decodeIfPresent(String.self, forKey: .model) ?? VoiceProviderType.openai.defaultModel
        self.neuralVoice = try container.decodeIfPresent(String.self, forKey: .neuralVoice) ?? VoiceProviderType.openai.defaultVoice
        self.reuseOpenAIKey = try container.decodeIfPresent(Bool.self, forKey: .reuseOpenAIKey) ?? true
        self.reuseGeminiKey = try container.decodeIfPresent(Bool.self, forKey: .reuseGeminiKey) ?? true
        self.preferStudioPacks = try container.decodeIfPresent(Bool.self, forKey: .preferStudioPacks) ?? true
        self.preferredNeuralVoices = try container.decodeIfPresent([String: String].self, forKey: .preferredNeuralVoices) ?? [:]
    }
}

public struct VoiceCandidateDescriptor: Equatable, Sendable {
    public let identifier: String
    public let name: String
    public let language: String
    public let qualityRaw: Int

    public init(identifier: String, name: String, language: String, qualityRaw: Int) {
        self.identifier = identifier
        self.name = name
        self.language = language
        self.qualityRaw = qualityRaw
    }
}

// MARK: - Native Audio & Multi-Accent Human Voice Engine

public struct DialogueTurn: Equatable, Sendable {
    public let speaker: String
    public let text: String
    public let speakerIndex: Int

    public init(speaker: String, text: String, speakerIndex: Int) {
        self.speaker = speaker
        self.text = text
        self.speakerIndex = speakerIndex
    }
}

private final class SpeechTurnDelegate: NSObject, AVSpeechSynthesizerDelegate, @unchecked Sendable {
    private let lock = NSLock()
    private var entriesByUtteranceId: [ObjectIdentifier: (speaker: String, generation: UInt64)] = [:]
    var onSpeakerChange: (@Sendable (String?, UInt64) -> Void)?
    var onFinishAll: (@Sendable (UInt64) -> Void)?

    func register(utterance: AVSpeechUtterance, speaker: String, generation: UInt64) {
        lock.lock()
        entriesByUtteranceId[ObjectIdentifier(utterance)] = (speaker, generation)
        lock.unlock()
    }

    func clearAll() {
        lock.lock()
        entriesByUtteranceId.removeAll()
        lock.unlock()
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didStart utterance: AVSpeechUtterance) {
        lock.lock()
        let entry = entriesByUtteranceId[ObjectIdentifier(utterance)]
        lock.unlock()
        if let entry {
            onSpeakerChange?(entry.speaker.isEmpty ? nil : entry.speaker, entry.generation)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didFinish utterance: AVSpeechUtterance) {
        lock.lock()
        let entry = entriesByUtteranceId.removeValue(forKey: ObjectIdentifier(utterance))
        let remainingForGen = entry.map { gen in
            entriesByUtteranceId.values.contains { $0.generation == gen.generation }
        } ?? false
        lock.unlock()
        if let entry, !remainingForGen {
            onSpeakerChange?(nil, entry.generation)
            onFinishAll?(entry.generation)
        }
    }

    func speechSynthesizer(_ synthesizer: AVSpeechSynthesizer, didCancel utterance: AVSpeechUtterance) {
        lock.lock()
        let entry = entriesByUtteranceId.removeValue(forKey: ObjectIdentifier(utterance))
        if let entry {
            entriesByUtteranceId = entriesByUtteranceId.filter { $0.value.generation != entry.generation }
        }
        lock.unlock()
        if let entry {
            onSpeakerChange?(nil, entry.generation)
        }
    }
}

private final class AudioPlaybackContinuationBox: @unchecked Sendable {
    private let lock = NSLock()
    private var continuation: CheckedContinuation<Void, Never>?

    func storeOrResumeImmediately(isPlaying: Bool, _ cont: CheckedContinuation<Void, Never>) {
        lock.lock()
        if !isPlaying {
            lock.unlock()
            cont.resume()
            return
        }
        continuation = cont
        lock.unlock()
    }

    func resumeOnce() {
        lock.lock()
        let cont = continuation
        continuation = nil
        lock.unlock()
        cont?.resume()
    }
}

private final class AudioPlaybackDelegate: NSObject, AVAudioPlayerDelegate, @unchecked Sendable {
    private let box = AudioPlaybackContinuationBox()

    nonisolated func waitForFinish(player: AVAudioPlayer) async {
        await withTaskCancellationHandler {
            await withCheckedContinuation { (cont: CheckedContinuation<Void, Never>) in
                box.storeOrResumeImmediately(isPlaying: player.isPlaying, cont)
            }
        } onCancel: {
            player.stop()
            box.resumeOnce()
        }
    }

    nonisolated func resumeOnce() {
        box.resumeOnce()
    }

    nonisolated func audioPlayerDidFinishPlaying(_ player: AVAudioPlayer, successfully flag: Bool) {
        box.resumeOnce()
    }

    nonisolated func audioPlayerDecodeErrorDidOccur(_ player: AVAudioPlayer, error: Error?) {
        box.resumeOnce()
    }
}

@Observable
public final class NativeAudioEngine {
    public static let shared = NativeAudioEngine()

    public static let accentCatalog: [AccentOption] = [
        // English (6 global accents)
        AccentOption(
            code: "en-GB",
            languageId: "english",
            flag: "🇬🇧",
            label: "British (UK)",
            region: "London · Received Pronunciation",
            sampleText: "Good afternoon! Shall we practise crisp British pronunciation and natural human intonation together?",
            neuralHint: "Speak in a warm, natural British English (London RP) accent with authentic UK vowel cadence."
        ),
        AccentOption(
            code: "en-US",
            languageId: "english",
            flag: "🇺🇸",
            label: "American (US)",
            region: "General American",
            sampleText: "Good morning! Let's practice smooth connected speech and natural American rhythm together.",
            neuralHint: "Speak in a warm, natural General American English accent with relaxed everyday flow."
        ),
        AccentOption(
            code: "en-AU",
            languageId: "english",
            flag: "🇦🇺",
            label: "Australian (AU)",
            region: "Sydney · General Australian",
            sampleText: "G'day! Let's train your ear on relaxed Australian vowel glides and natural intonation.",
            neuralHint: "Speak in an authentic, friendly General Australian English (Sydney) accent."
        ),
        AccentOption(
            code: "en-IE",
            languageId: "english",
            flag: "🇮🇪",
            label: "Irish (IE)",
            region: "Dublin · Hiberno-English",
            sampleText: "Hello there! Listen to the warm cadence and melodic rhythm of natural Irish English.",
            neuralHint: "Speak in a warm, natural educated Irish English (Dublin) accent."
        ),
        AccentOption(
            code: "en-IN",
            languageId: "english",
            flag: "🇮🇳",
            label: "Indian (IN)",
            region: "Educated Indian English",
            sampleText: "Welcome! Practising international accents like Indian English builds real-world exam listening fluency.",
            neuralHint: "Speak in a clear, warm, articulate educated Indian English accent."
        ),
        AccentOption(
            code: "en-ZA",
            languageId: "english",
            flag: "🇿🇦",
            label: "South African (ZA)",
            region: "Cape Town",
            sampleText: "Hello! Training across global English accents sharpens your ear for IELTS and Cambridge audio.",
            neuralHint: "Speak in an authentic, clear educated South African English (Cape Town) accent."
        ),
        // German (3 pluricentric DACH accents)
        AccentOption(
            code: "de-DE",
            languageId: "german",
            flag: "🇩🇪",
            label: "Germany (DE)",
            region: "Standard Hochdeutsch · Berlin / Hanover",
            sampleText: "Guten Tag! Heute trainieren wir klares Hochdeutsch mit natürlicher menschlicher Betonung.",
            neuralHint: "Speak in warm, authentic Standard German (Bundesdeutsch / Hochdeutsch) with natural cadence."
        ),
        AccentOption(
            code: "de-AT",
            languageId: "german",
            flag: "🇦🇹",
            label: "Austria (AT)",
            region: "Österreichisches Deutsch · Vienna",
            sampleText: "Grüß Gott! Heute üben wir weiches, natürliches österreichisches Hochdeutsch aus Wien.",
            neuralHint: "Speak in an authentic, warm educated Austrian Standard German (Viennese) accent."
        ),
        AccentOption(
            code: "de-CH",
            languageId: "german",
            flag: "🇨🇭",
            label: "Switzerland (CH)",
            region: "Schweizer Hochdeutsch · Zurich",
            sampleText: "Grüezi! Willkommen beim Hörtraining für authentisches Schweizer Hochdeutsch.",
            neuralHint: "Speak in an authentic, clear Swiss Standard German (Schweizer Hochdeutsch, Zurich) accent."
        ),
        // Extensible languages
        AccentOption(
            code: "es-ES",
            languageId: "spanish",
            flag: "🇪🇸",
            label: "Spain (ES)",
            region: "Castilian · Madrid",
            sampleText: "¡Hola! Practiquemos la pronunciación natural del español de España.",
            neuralHint: "Speak in natural Castilian Spanish (Madrid) with clear articulation."
        ),
        AccentOption(
            code: "es-MX",
            languageId: "spanish",
            flag: "🇲🇽",
            label: "Mexico (MX)",
            region: "Latin American · Mexico City",
            sampleText: "¡Hola! Practiquemos el ritmo natural y cálido del español mexicano.",
            neuralHint: "Speak in warm, natural Mexican Spanish (Mexico City)."
        ),
        AccentOption(
            code: "fr-FR",
            languageId: "french",
            flag: "🇫🇷",
            label: "France (FR)",
            region: "Standard Parisian",
            sampleText: "Bonjour ! Entraînons notre oreille au français naturel et expressif.",
            neuralHint: "Speak in natural, warm Parisian French."
        ),
        AccentOption(
            code: "fr-CA",
            languageId: "french",
            flag: "🇨🇦",
            label: "Canada (CA)",
            region: "Québécois · Montreal",
            sampleText: "Bonjour ! Découvrons la cadence chaleureuse du français québécois.",
            neuralHint: "Speak in natural, warm Canadian French (Montreal)."
        ),
        AccentOption(
            code: "fr-CH",
            languageId: "french",
            flag: "🇨🇭",
            label: "Switzerland (CH)",
            region: "Suisse romande · Geneva",
            sampleText: "Bonjour ! Entraînons notre écoute avec le français clair et posé de Suisse romande.",
            neuralHint: "Speak in warm, articulate Swiss French (Suisse romande, Geneva) with clear cadence."
        ),
        AccentOption(
            code: "ja-JP",
            languageId: "japanese",
            flag: "🇯🇵",
            label: "Japan (JP)",
            region: "Standard Tokyo · 標準語",
            sampleText: "こんにちは！今日は自然な日本語の発音とリズムを一緒に練習しましょう。",
            neuralHint: "Speak in warm, natural Standard Tokyo Japanese (Hyōjungo) with authentic pitch accent and mora timing."
        )
    ]

    public static let openAINeuralVoices: [NeuralVoicePreset] = [
        NeuralVoicePreset(id: "coral", label: "Coral", note: "Warm, expressive human conversationalist (recommended)"),
        NeuralVoicePreset(id: "sage", label: "Sage", note: "Calm, articulate language tutor cadence"),
        NeuralVoicePreset(id: "nova", label: "Nova", note: "Bright, natural everyday clarity"),
        NeuralVoicePreset(id: "ash", label: "Ash", note: "Grounded, natural male voice"),
        NeuralVoicePreset(id: "ballad", label: "Ballad", note: "Smooth, melodic storytelling tone"),
        NeuralVoicePreset(id: "fable", label: "Fable", note: "Expressive British-leaning narrator"),
        NeuralVoicePreset(id: "echo", label: "Echo", note: "Balanced, clear male broadcast tone"),
        NeuralVoicePreset(id: "onyx", label: "Onyx", note: "Deep, authoritative lecture voice"),
        NeuralVoicePreset(id: "shimmer", label: "Shimmer", note: "Gentle, crisp female articulation"),
        NeuralVoicePreset(id: "alloy", label: "Alloy", note: "Neutral studio all-rounder")
    ]

    public static let elevenLabsNeuralVoices: [NeuralVoicePreset] = [
        NeuralVoicePreset(id: "JBFqnCBsd6RMkjVDRZzb", label: "George (British Male)", note: "Warm, studio-grade British · Multilingual v2"),
        NeuralVoicePreset(id: "IKne3meq5aSn9XLyUdCD", label: "Charlie (Australian Male)", note: "Natural Australian conversational · Multilingual"),
        NeuralVoicePreset(id: "onwK4e9ZLuTAKqWW03F9", label: "Daniel (British News)", note: "Crisp BBC-style British articulation · Multilingual"),
        NeuralVoicePreset(id: "EXAVITQu4vr4xnSDxMaL", label: "Sarah (Natural Female)", note: "Soft, lifelike human warmth · Multilingual"),
        NeuralVoicePreset(id: "9BWtsMINqrJLrRacOk9x", label: "Aria (Expressive Female)", note: "Dynamic everyday intonation · Multilingual"),
        NeuralVoicePreset(id: "TX3LPaxmHKxFdv7VOQHJ", label: "Liam (American Male)", note: "Clear General American · Multilingual"),
        NeuralVoicePreset(id: "XB0fDUnXU5powFXDhCwa", label: "Charlotte (European Female)", note: "Smooth European EN & DE articulation")
    ]

    public static let geminiNeuralVoices: [NeuralVoicePreset] = [
        NeuralVoicePreset(id: "Aoede", label: "Aoede (Warm Female)", note: "Smooth, natural conversational warmth (recommended)"),
        NeuralVoicePreset(id: "Kore", label: "Kore (Clear Female)", note: "Crisp, articulate language tutor cadence"),
        NeuralVoicePreset(id: "Zephyr", label: "Zephyr (Bright Female)", note: "Clear, upbeat everyday intonation"),
        NeuralVoicePreset(id: "Leda", label: "Leda (Expressive Female)", note: "Youthful, dynamic conversational flow"),
        NeuralVoicePreset(id: "Charon", label: "Charon (Calm Male)", note: "Measured, authoritative host & tutor voice"),
        NeuralVoicePreset(id: "Puck", label: "Puck (Lively Male)", note: "Upbeat, engaging everyday dialogue partner"),
        NeuralVoicePreset(id: "Orus", label: "Orus (Grounded Male)", note: "Warm, firm narrative clarity"),
        NeuralVoicePreset(id: "Fenrir", label: "Fenrir (Expressive Male)", note: "Rich, emotive storytelling delivery")
    ]

    public static let localServerPresets: [LocalTTSServerPreset] = [
        LocalTTSServerPreset(
            id: "mlx-audio-qwen3",
            label: "Qwen3-TTS 1.7B (MLX-Audio · DE/FR/EN/JA)",
            endpoint: "http://localhost:8000/v1/audio/speech",
            model: "mlx-community/Qwen3-TTS-12Hz-1.7B-CustomVoice-8bit",
            voice: "Serena",
            note: "Ultra-natural expressive local voices across German, French, English & Japanese (Apache 2.0, zero cloud cost)."
        ),
        LocalTTSServerPreset(
            id: "mlx-audio",
            label: "MLX-Audio Kokoro-82M (Apple Silicon)",
            endpoint: "http://localhost:8000/v1/audio/speech",
            model: "mlx-community/Kokoro-82M-bf16",
            voice: "bf_emma",
            note: "Ultra-fast local Apple Silicon GPU speech server (Kokoro-82M EN/FR/JA)."
        ),
        LocalTTSServerPreset(
            id: "kokoro-fastapi",
            label: "Kokoro-FastAPI",
            endpoint: "http://localhost:8880/v1/audio/speech",
            model: "kokoro",
            voice: "bf_emma",
            note: "Fast local OpenAI-compatible Kokoro server on port 8880."
        ),
        LocalTTSServerPreset(
            id: "speaches-piper",
            label: "Speaches / Piper (DE & EN)",
            endpoint: "http://localhost:8000/v1/audio/speech",
            model: "tts-1",
            voice: "de_DE-thorsten-high",
            note: "Privacy-first Piper VITS voices with strong German (Thorsten/Eva) & English models."
        )
    ]

    public static let localNeuralVoices: [NeuralVoicePreset] = [
        NeuralVoicePreset(id: "Serena", label: "Qwen3 Serena (Warm Female · DE/FR/EN/JA)", note: "Expressive human warmth via Qwen3-TTS 1.7B CustomVoice"),
        NeuralVoicePreset(id: "Vivian", label: "Qwen3 Vivian (Bright Female · DE/FR/EN/JA)", note: "Natural conversational female via Qwen3-TTS 1.7B"),
        NeuralVoicePreset(id: "Ryan", label: "Qwen3 Ryan (Natural Male · DE/FR/EN/JA)", note: "Warm conversational male via Qwen3-TTS 1.7B"),
        NeuralVoicePreset(id: "Aiden", label: "Qwen3 Aiden (Clear Male · DE/FR/EN/JA)", note: "Crisp studio male via Qwen3-TTS 1.7B"),
        NeuralVoicePreset(id: "Ono_Anna", label: "Qwen3 Ono Anna (Japanese Female)", note: "Native Standard Tokyo Japanese via Qwen3-TTS 1.7B"),
        NeuralVoicePreset(id: "de_DE-thorsten-high", label: "Thorsten High (German M · Piper/Speaches)", note: "Ultra-natural studio German male neural voice (Piper / OpenedAI-Speech)"),
        NeuralVoicePreset(id: "de_DE-eva_k-x_low", label: "Eva K (German F · Piper/Speaches)", note: "Warm German female neural voice (Piper / Speaches)"),
        NeuralVoicePreset(id: "de_DE-kerstin-low", label: "Kerstin (German F · Piper/Speaches)", note: "Clear German female conversational neural voice"),
        NeuralVoicePreset(id: "bf_emma", label: "Kokoro Emma (British F)", note: "Natural British neural voice (Kokoro / MLX-Audio)"),
        NeuralVoicePreset(id: "bm_george", label: "Kokoro George (British M)", note: "Natural British male neural voice"),
        NeuralVoicePreset(id: "af_heart", label: "Kokoro Heart (American F)", note: "Top-rated warm US neural voice"),
        NeuralVoicePreset(id: "am_michael", label: "Kokoro Michael (American M)", note: "Natural US male neural voice"),
        NeuralVoicePreset(id: "af_bella", label: "Kokoro Bella (American F)", note: "Expressive conversational US voice"),
        NeuralVoicePreset(id: "ff_siwis", label: "Kokoro Siwis (French F)", note: "Natural Parisian French neural voice (Kokoro / MLX-Audio)"),
        NeuralVoicePreset(id: "jf_alpha", label: "Kokoro Alpha (Japanese F)", note: "Clear Standard Tokyo Japanese female neural voice (Kokoro / MLX-Audio)"),
        NeuralVoicePreset(id: "jm_kumo", label: "Kokoro Kumo (Japanese M)", note: "Natural Tokyo Japanese male neural voice (Kokoro / MLX-Audio)"),
        NeuralVoicePreset(id: "chatterbox-multilingual", label: "Chatterbox Multilingual (EN/DE/FR/JA)", note: "Expressive local multilingual voice via MLX-Audio")
    ]

    private static let roboticVoiceNames: Set<String> = [
        "albert", "bad news", "bahh", "bells", "boing", "bubbles", "cellos",
        "deranged", "eddy", "flo", "fred", "good news", "grandma", "grandpa",
        "hysterical", "jester", "junior", "kathy", "organ", "princess", "ralph",
        "reed", "rocko", "sandy", "shelley", "superstar", "trinoids", "whisper",
        "wobble", "zarvox"
    ]

    private static let knownHumanNames: Set<String> = [
        "samantha", "daniel", "karen", "moira", "rishi", "tessa", "aman", "tara",
        "anna", "markus", "petra", "viktor", "yannick", "martin", "helena", "quinn",
        "simone", "ava", "allison", "zoe", "serena", "kate", "oliver", "arthur",
        "martha", "tom", "evan", "aaron", "nicky", "amélie", "thomas", "mónica",
        "paulina", "audrey", "aurélie", "nicolas", "chloé", "denise", "henri",
        "kyoko", "otoya", "hattori", "o-ren", "nanami", "keita", "haruka", "ayumi"
    ]

    private static let settingsKey = "linguaverve_voice_settings_v1"
    private static let sharedAIConfigKey = "linguaverve.apple.aiConfig.v1"
    private static let legacySharedAIConfigKey = "linguaverve_ai_provider_v1"
    private static let voiceCatalogLock = NSLock()
    private static var cachedVoiceCatalog: (voices: [AVSpeechSynthesisVoice], descriptors: [VoiceCandidateDescriptor])?
    private static var cachedDescriptorOnly: [VoiceCandidateDescriptor]?
    private static let dialogueTurnRegex: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"(?:^|\n|(?<=[.!?。！？—–]\s))([A-ZÄÖÜÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸ][A-Za-zÄÖÜäöüßÀ-ÿ.\- ]{0,22})[:：]\s*"#,
        options: []
    )

    @ObservationIgnored private var synthesizer = AVSpeechSynthesizer()
    @ObservationIgnored private let speechDelegate = SpeechTurnDelegate()
    @ObservationIgnored private let speechQueue = DispatchQueue(label: "com.linguaverve.audio.speech", qos: .userInteractive)
    @ObservationIgnored private let generationLock = NSLock()
    @ObservationIgnored private var speechGeneration: UInt64 = 0
    @ObservationIgnored private let playbackDelegate = AudioPlaybackDelegate()
    @ObservationIgnored private var audioPlayer: AVAudioPlayer?
    @ObservationIgnored private var neuralTask: Task<Void, Never>?
    @ObservationIgnored private var prefetchTask: Task<Void, Never>?
    @ObservationIgnored private var progressTimer: Timer?
    @ObservationIgnored private var neuralCache: [String: Data] = [:]
    @ObservationIgnored private var neuralCacheOrder: [String] = []
    @ObservationIgnored private let cacheDirectory: URL?
    @ObservationIgnored private let defaults: UserDefaults
    @ObservationIgnored public var studioPackManager: StudioAudioPackManager = .shared
    #if os(macOS)
    @ObservationIgnored private var cachedTinkSound: NSSound?
    @ObservationIgnored private var didLoadTinkSound: Bool = false
    @ObservationIgnored private var cachedGlassSound: NSSound?
    @ObservationIgnored private var didLoadGlassSound: Bool = false
    #endif

    public var isMuted: Bool = false
    public var slowPace: Bool = false
    public var isPaused: Bool = false
    public var isLooping: Bool = false
    public var playbackProgress: Double = 0.0
    public var playbackDuration: Double = 0.0
    public var activePlaybackSource: AudioPlaybackSource?
    public var currentlySpeakingText: String?
    public var activeSpeakerName: String?
    public var isLoadingNeuralAudio: Bool = false
    public var lastVoiceNotice: String?
    public var voiceSettings: VoiceSettings

    public init(defaults: UserDefaults = .standard, cacheDirectory: URL? = nil) {
        self.defaults = defaults
        if let cacheDirectory {
            self.cacheDirectory = cacheDirectory
        } else {
            self.cacheDirectory = FileManager.default
                .urls(for: .cachesDirectory, in: .userDomainMask)
                .first?
                .appendingPathComponent("LinguaVerveAudioCache", isDirectory: true)
        }
        if let dir = self.cacheDirectory {
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
        if let raw = defaults.data(forKey: Self.settingsKey),
           let decoded = try? JSONDecoder().decode(VoiceSettings.self, from: raw) {
            self.voiceSettings = decoded
        } else {
            self.voiceSettings = VoiceSettings()
        }
        self.synthesizer.delegate = self.speechDelegate
        self.speechDelegate.onSpeakerChange = { [weak self] name, generation in
            Task { @MainActor in
                guard let self, self.currentSpeechGeneration() == generation else { return }
                if self.activeSpeakerName != name {
                    self.activeSpeakerName = name
                }
            }
        }
        self.speechDelegate.onFinishAll = { [weak self] generation in
            Task { @MainActor in
                guard let self, self.currentSpeechGeneration() == generation else { return }
                if self.currentlySpeakingText != nil {
                    self.currentlySpeakingText = nil
                }
                if self.activeSpeakerName != nil {
                    self.activeSpeakerName = nil
                }
            }
        }
    }

    private func nextSpeechGeneration() -> UInt64 {
        generationLock.lock()
        speechGeneration &+= 1
        let next = speechGeneration
        generationLock.unlock()
        return next
    }

    private func currentSpeechGeneration() -> UInt64 {
        generationLock.lock()
        let current = speechGeneration
        generationLock.unlock()
        return current
    }

    /// Populates the cached voice descriptor catalog if not yet loaded.
    public func warmVoiceCache() {
        _ = Self.systemVoiceCatalog()
    }

    private static func systemVoiceCatalog() -> (voices: [AVSpeechSynthesisVoice], descriptors: [VoiceCandidateDescriptor]) {
        voiceCatalogLock.lock()
        if let cached = cachedVoiceCatalog {
            voiceCatalogLock.unlock()
            return cached
        }
        voiceCatalogLock.unlock()

        let voices = AVSpeechSynthesisVoice.speechVoices()
        let descriptors = voices.map {
            VoiceCandidateDescriptor(
                identifier: $0.identifier,
                name: $0.name,
                language: $0.language,
                qualityRaw: $0.quality.rawValue
            )
        }
        let snapshot = (voices: voices, descriptors: descriptors)

        voiceCatalogLock.lock()
        cachedVoiceCatalog = snapshot
        voiceCatalogLock.unlock()
        return snapshot
    }

    /// Clears the cached system voice catalog so newly downloaded macOS/iOS voices are picked up on next lookup.
    public func invalidateVoiceCache() {
        Self.voiceCatalogLock.lock()
        Self.cachedVoiceCatalog = nil
        Self.cachedDescriptorOnly = nil
        Self.voiceCatalogLock.unlock()
    }

    /// Ranked human voice descriptors from the cached catalog (`loader` injectable for headless tests).
    public static func cachedHumanVoiceDescriptors(
        for languageOrLocale: String,
        loader: (() -> [VoiceCandidateDescriptor])? = nil
    ) -> [VoiceCandidateDescriptor] {
        let target = languageOrLocale.replacingOccurrences(of: "_", with: "-")
        let base = String(target.prefix(2)).lowercased()
        let descriptors: [VoiceCandidateDescriptor]
        if let loader {
            voiceCatalogLock.lock()
            if let cached = cachedDescriptorOnly {
                descriptors = cached
                voiceCatalogLock.unlock()
            } else {
                voiceCatalogLock.unlock()
                let loaded = loader()
                voiceCatalogLock.lock()
                cachedDescriptorOnly = loaded
                descriptors = loaded
                voiceCatalogLock.unlock()
            }
        } else {
            descriptors = systemVoiceCatalog().descriptors
        }
        return descriptors
            .filter { $0.language.lowercased().hasPrefix(base) && !isRoboticVoice($0) }
            .sorted { scoreVoice($0, targetBcp47: target) > scoreVoice($1, targetBcp47: target) }
    }

    public func updateVoiceSettings(_ next: VoiceSettings) {
        var clamped = next
        clamped.rateMultiplier = max(0.75, min(1.25, next.rateMultiplier))
        self.voiceSettings = clamped
        self.lastVoiceNotice = nil
        if let encoded = try? JSONEncoder().encode(clamped) {
            defaults.set(encoded, forKey: Self.settingsKey)
        }
    }

    public func setAccent(for languageId: String, accentCode: String) {
        let key = Self.normalizeLanguageKey(languageId)
        var next = voiceSettings
        next.accents[key] = accentCode
        updateVoiceSettings(next)
    }

    public func activeAccentCode(for languageId: String) -> String {
        let trimmed = languageId.replacingOccurrences(of: "_", with: "-")
        if trimmed.count == 5, trimmed.contains("-") {
            return trimmed
        }
        let key = Self.normalizeLanguageKey(languageId)
        if let saved = voiceSettings.accents[key], !saved.isEmpty {
            return saved
        }
        switch key {
        case "german": return "de-DE"
        case "spanish": return "es-ES"
        case "french": return "fr-FR"
        case "japanese": return "ja-JP"
        default: return "en-GB"
        }
    }

    public func activeAccentOption(for languageId: String) -> AccentOption? {
        Self.accentOption(for: activeAccentCode(for: languageId))
    }

    public static func normalizeLanguageKey(_ languageId: String) -> String {
        let lower = languageId.lowercased()
        if lower == "german" || lower == "de" || lower.hasPrefix("de-") { return "german" }
        if lower == "spanish" || lower == "es" || lower.hasPrefix("es-") { return "spanish" }
        if lower == "french" || lower == "fr" || lower.hasPrefix("fr-") { return "french" }
        if lower == "japanese" || lower == "ja" || lower.hasPrefix("ja-") { return "japanese" }
        return "english"
    }

    public static func accents(for languageId: String) -> [AccentOption] {
        let key = normalizeLanguageKey(languageId)
        return accentCatalog.filter { $0.languageId == key }
    }

    public static func accentOption(for code: String) -> AccentOption? {
        let norm = code.replacingOccurrences(of: "_", with: "-").lowercased()
        return accentCatalog.first { $0.code.lowercased() == norm }
    }

    public static func bcp47LanguageCode(for languageId: String) -> String {
        shared.activeAccentCode(for: languageId)
    }

    public func effectiveAPIKey(for cfg: VoiceSettings? = nil) -> String {
        let target = cfg ?? voiceSettings
        let direct = target.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
        if !direct.isEmpty { return direct }

        let targetAIProvider: AIProviderType?
        if target.provider == .openai && target.reuseOpenAIKey {
            targetAIProvider = .openai
        } else if target.provider == .gemini && target.reuseGeminiKey {
            targetAIProvider = .gemini
        } else {
            targetAIProvider = nil
        }

        if let targetAIProvider {
            for key in [Self.sharedAIConfigKey, Self.legacySharedAIConfigKey] {
                if let raw = defaults.data(forKey: key),
                   let aiCfg = try? JSONDecoder().decode(AIProviderConfig.self, from: raw),
                   aiCfg.provider == targetAIProvider {
                    let trimmed = aiCfg.apiKey.trimmingCharacters(in: .whitespacesAndNewlines)
                    if !trimmed.isEmpty { return trimmed }
                }
            }
        }
        return ""
    }

    public func isNeuralProviderReady(for cfg: VoiceSettings? = nil) -> Bool {
        let target = cfg ?? voiceSettings
        switch target.provider {
        case .system:
            return false
        case .localOpenAI:
            return !target.endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
        case .gemini, .openai, .elevenlabs:
            return !target.endpoint.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
                && !effectiveAPIKey(for: target).isEmpty
        }
    }

    public func toggleMute() -> Bool {
        isMuted.toggle()
        if isMuted {
            stopSpeech()
        }
        return isMuted
    }

    public func playClickSound() {
        guard !isMuted else { return }
        #if os(macOS)
        if !didLoadTinkSound {
            didLoadTinkSound = true
            cachedTinkSound = NSSound(named: NSSound.Name("Tink"))
        }
        if cachedTinkSound?.isPlaying == true {
            cachedTinkSound?.stop()
        }
        cachedTinkSound?.play()
        #elseif canImport(UIKit)
        DispatchQueue.main.async {
            let generator = UIImpactFeedbackGenerator(style: .light)
            generator.impactOccurred()
        }
        #endif
    }

    public func playSuccessChime() {
        guard !isMuted else { return }
        #if os(macOS)
        if !didLoadGlassSound {
            didLoadGlassSound = true
            cachedGlassSound = NSSound(named: NSSound.Name("Glass"))
        }
        if let glassSound = cachedGlassSound {
            if glassSound.isPlaying {
                glassSound.stop()
            }
            glassSound.play()
        } else {
            NSSound.beep()
        }
        #elseif canImport(UIKit)
        DispatchQueue.main.async {
            let generator = UINotificationFeedbackGenerator()
            generator.notificationOccurred(.success)
        }
        AudioServicesPlaySystemSound(1057)
        #endif
    }

    // MARK: - Per-Language Neural Voice Routing & Studio Pack Resolution

    public static func defaultNeuralVoice(for provider: VoiceProviderType, languageId: String) -> String {
        let lang = normalizeLanguageKey(languageId)
        switch provider {
        case .localOpenAI:
            switch lang {
            case "german": return "de_DE-thorsten-high"
            case "french": return "ff_siwis"
            case "japanese": return "jf_alpha"
            default: return "bf_emma"
            }
        case .elevenlabs:
            switch lang {
            case "german": return "XB0fDUnXU5powFXDhCwa"
            case "french": return "EXAVITQu4vr4xnSDxMaL"
            case "japanese": return "9BWtsMINqrJLrRacOk9x"
            default: return "JBFqnCBsd6RMkjVDRZzb"
            }
        case .gemini:
            switch lang {
            case "german": return "Kore"
            case "french": return "Aoede"
            case "japanese": return "Zephyr"
            default: return "Aoede"
            }
        case .openai:
            switch lang {
            case "german": return "sage"
            case "french": return "coral"
            case "japanese": return "nova"
            default: return "coral"
            }
        case .system:
            return ""
        }
    }

    public static func resolveSingleSpeakerVoice(cfg: VoiceSettings, bcp47: String) -> String {
        let langKey = normalizeLanguageKey(bcp47)
        if let override = cfg.preferredNeuralVoices[langKey]?.trimmingCharacters(in: .whitespacesAndNewlines),
           !override.isEmpty {
            return override
        }
        if cfg.provider == .localOpenAI {
            // Qwen3-TTS CustomVoice speakers natively work across all 4 languages
            let qwenVoices: Set<String> = ["serena", "vivian", "ryan", "aiden", "ono_anna", "sohee", "uncle_fu", "dylan", "eric"]
            let lower = cfg.neuralVoice.lowercased()
            if qwenVoices.contains(lower) {
                return cfg.neuralVoice
            }
            // Avoid sending an English Kokoro voice ID to German/French/Japanese
            let matchesLang =
                (langKey == "german" && (lower.hasPrefix("de_") || lower.hasPrefix("dm_") || lower.hasPrefix("df_") || lower.contains("chatterbox"))) ||
                (langKey == "french" && (lower.hasPrefix("fr_") || lower.hasPrefix("ff_") || lower.hasPrefix("fm_") || lower.contains("chatterbox"))) ||
                (langKey == "japanese" && (lower.hasPrefix("jf_") || lower.hasPrefix("jm_") || lower.contains("chatterbox"))) ||
                (langKey == "english" && (lower.hasPrefix("af_") || lower.hasPrefix("am_") || lower.hasPrefix("bf_") || lower.hasPrefix("bm_") || lower.hasPrefix("en_") || lower.contains("chatterbox")))
            if matchesLang {
                return cfg.neuralVoice
            }
            return defaultNeuralVoice(for: .localOpenAI, languageId: langKey)
        }
        let configured = cfg.neuralVoice.trimmingCharacters(in: .whitespacesAndNewlines)
        return configured.isEmpty ? defaultNeuralVoice(for: cfg.provider, languageId: langKey) : configured
    }

    public func resolvePlaybackSource(
        text: String,
        languageId: String,
        trackId: String? = nil,
        cfg: VoiceSettings? = nil
    ) -> AudioPlaybackSource {
        let settings = cfg ?? voiceSettings
        let spoken = Self.sanitizeToTargetLanguage(text, languageId: languageId)
        if settings.preferStudioPacks,
           studioPackManager.resolveAudioFileURL(
               trackId: trackId,
               text: spoken,
               rawText: text,
               languageId: languageId
           ) != nil {
            return .studioPack
        }
        if isNeuralProviderReady(for: settings) {
            return .neuralLive
        }
        return .systemVoice
    }

    public static func clampedStudioPlaybackRate(slow: Bool, rateMultiplier: Double) -> Float {
        let base: Double = slow ? 0.82 : 1.0
        return Float(max(0.75, min(1.25, base * rateMultiplier)))
    }

    // MARK: - Transport Controls (Pause/Resume, Seek, Loop, Prefetch)

    public func togglePauseResume() {
        guard let player = audioPlayer else { return }
        if player.isPlaying {
            player.pause()
            isPaused = true
        } else {
            player.play()
            isPaused = false
        }
    }

    public func seek(by deltaSeconds: Double) {
        guard let player = audioPlayer, player.duration > 0 else { return }
        let target = max(0, min(player.duration - 0.05, player.currentTime + deltaSeconds))
        player.currentTime = target
        playbackProgress = target / player.duration
    }

    public func setLooping(_ enabled: Bool) {
        isLooping = enabled
        audioPlayer?.numberOfLoops = enabled ? -1 : 0
    }

    /// Background prefetch for upcoming live neural clips (no-op when Studio pack or system voice covers it).
    public func prefetch(texts: [String], languageId: String) {
        let cfg = voiceSettings
        guard isNeuralProviderReady(for: cfg), !isMuted else { return }
        let bcp47 = activeAccentCode(for: languageId)
        let manager = studioPackManager
        prefetchTask?.cancel()
        prefetchTask = Task.detached(priority: .utility) { [weak self] in
            guard let self else { return }
            for raw in texts.prefix(4) {
                if Task.isCancelled { return }
                let spoken = Self.sanitizeToTargetLanguage(raw, languageId: languageId)
                guard !spoken.isEmpty else { continue }
                if cfg.preferStudioPacks,
                   manager.resolveAudioFileURL(text: spoken, rawText: raw, languageId: languageId) != nil {
                    continue
                }
                let voice = Self.resolveSingleSpeakerVoice(cfg: cfg, bcp47: bcp47)
                _ = try? await self.fetchNeuralAudioData(
                    text: spoken,
                    bcp47: bcp47,
                    slow: false,
                    cfg: cfg,
                    voiceOverride: voice,
                    instructionsOverride: nil
                )
            }
        }
    }

    // MARK: - Speak & 3-Layer AudioPlaybackChain Dispatch

    public func speak(
        _ text: String,
        languageId: String = "english",
        slow: Bool? = nil,
        accentOverride: String? = nil,
        trackId: String? = nil
    ) {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !isMuted, !trimmed.isEmpty else { return }
        let spoken = Self.sanitizeToTargetLanguage(trimmed, languageId: languageId)
        guard !spoken.isEmpty else { return }
        let useSlow = slow ?? slowPace
        let bcp47 = accentOverride?.replacingOccurrences(of: "_", with: "-")
            ?? activeAccentCode(for: languageId)
        let cfg = voiceSettings

        let generation = stopSpeechInternal(clearDisplayState: false)
        if currentlySpeakingText != trimmed {
            currentlySpeakingText = trimmed
        }

        // Layer 1: Installed offline StudioVoicePack MP3 (0ms lag, $0 forever)
        if cfg.preferStudioPacks,
           let studioURL = studioPackManager.resolveAudioFileURL(
               trackId: trackId,
               text: spoken,
               rawText: trimmed,
               languageId: languageId
           ) {
            activePlaybackSource = .studioPack
            let rate = Self.clampedStudioPlaybackRate(slow: useSlow, rateMultiplier: cfg.rateMultiplier)
            neuralTask = Task { [weak self] in
                guard let self else { return }
                await self.playStudioFile(url: studioURL, playbackRate: rate, generation: generation)
            }
            return
        }

        // Layer 2: Live Neural Provider + Disk Cache (with per-language voice auto-routing)
        if isNeuralProviderReady(for: cfg) {
            activePlaybackSource = .neuralLive
            neuralTask = Task { [weak self] in
                guard let self else { return }
                await self.speakWithNeuralProvider(text: spoken, bcp47: bcp47, slow: useSlow, cfg: cfg)
            }
            return
        }

        // Layer 3: Apple Siri / Enhanced / Premium offline voice
        activePlaybackSource = .systemVoice
        dispatchSystemSpeech(text: spoken, bcp47: bcp47, slow: useSlow, cfg: cfg, generation: generation)
    }

    // MARK: - Target-Language-Only Speech Sanitizer

    private static let strictEnglishOnlyWords: Set<String> = [
        "the", "this", "that", "these", "those", "is", "are", "were", "been", "being",
        "have", "has", "had", "does", "did", "you", "your", "yours", "we", "our", "ours",
        "they", "their", "theirs", "them", "she", "it", "its", "my", "his", "her", "hers",
        "would", "should", "could", "must", "might", "please", "thank", "thanks", "hello",
        "welcome", "good", "great", "nice", "awesome", "brilliant", "excellent", "correct",
        "wrong", "try", "trying", "say", "saying", "speak", "speaking", "listen", "listening",
        "answer", "question", "questions", "example", "examples", "meaning", "meanings",
        "translation", "translate", "sentence", "sentences", "phrase", "phrases", "word",
        "words", "order", "literal", "notice", "remember", "because", "although", "however",
        "instead", "about", "with", "from", "into", "onto", "without", "between", "through",
        "during", "before", "after", "under", "over", "again", "always", "never", "often",
        "sometimes", "today", "tomorrow", "yesterday", "here", "there", "where", "when",
        "why", "how", "what", "which", "who", "whose", "very", "really", "just", "only",
        "also", "too", "don't", "doesn't", "didn't", "can't", "won't", "wouldn't",
        "shouldn't", "couldn't", "isn't", "aren't", "wasn't", "weren't", "i'm", "you're",
        "we're", "they're", "he's", "she's", "it's", "that's", "there's", "here's", "let's",
        "what's", "i've", "you've", "i'd", "you'd", "i'll", "you'll", "english", "german",
        "french", "japanese", "coffee", "friend", "avoid", "means", "refers", "implies",
        "used", "using", "use", "expand", "wrap", "register", "structure", "sounded",
        "spot", "can", "will", "not", "let", "put", "verb", "noun", "case", "dative",
        "accusative", "subjunctive", "polite", "formal", "informal", "clause", "subject",
        "object", "plural", "singular", "feminine", "masculine", "neuter", "prefix", "suffix"
    ]

    /// Words in `strictEnglishOnlyWords` that also exist as real words in German or French
    /// and therefore must not be treated as English-only when evaluating that target language.
    private static let germanSharedWords: Set<String> = [
        "was", "will", "not", "order", "word", "art", "bad", "bar", "fast", "hell", "kind", "last", "list",
        "also", "her", "formal", "verb", "register", "plural", "singular", "suffix", "spot", "wrap"
    ]

    private static let frenchSharedWords: Set<String> = [
        "question", "questions", "phrase", "phrases", "structure", "action", "station",
        "accent", "excellent", "just", "on", "or", "son", "ton", "car", "par", "pour", "but",
        "nice", "correct", "notice", "case", "clause", "use", "spot", "wrap"
    ]

    private static let germanCoreWords: Set<String> = [
        "ich", "du", "er", "sie", "es", "wir", "ihr", "man", "mich", "dich", "mir", "dir",
        "ihnen", "mein", "meine", "meinen", "dein", "deine", "sein", "seine", "unser", "unsere",
        "der", "die", "das", "den", "dem", "des", "ein", "eine", "einen", "einem", "einer",
        "kein", "keine", "keinen", "und", "oder", "aber", "denn", "weil", "dass", "wenn", "ob",
        "obwohl", "aus", "mit", "nach", "von", "vom", "zu", "zum", "zur", "für", "bei", "beim",
        "über", "unter", "vor", "seit", "bis", "um", "durch", "ohne", "nicht", "auch", "noch",
        "schon", "nur", "sehr", "gut", "gern", "gerne", "hier", "dort", "heute", "morgen",
        "gestern", "jetzt", "immer", "oft", "manchmal", "nie", "bitte", "danke", "hallo",
        "guten", "tag", "abend", "nacht", "tschüss", "entschuldigung", "wie", "wo", "woher",
        "wohin", "wann", "warum", "welche", "welcher", "bin", "bist", "ist", "sind", "seid",
        "habe", "hast", "hat", "haben", "heiße", "heißt", "heißen", "komme", "kommst", "kommt",
        "kommen", "wohne", "wohnst", "wohnt", "wohnen", "möchte", "möchten", "kann", "kannst",
        "können", "könnten", "muss", "müssen", "gehe", "geht", "gehen", "fahre", "fährt",
        "fahren", "nehme", "nimmt", "brauche", "suche", "finde", "kaufe", "bezahle", "bestelle",
        "trinke", "esse", "mache", "macht", "machen", "gibt", "weiß", "verstehe", "spreche",
        "spricht", "sprechen", "lerne", "lernen", "arbeite", "arbeiten", "deutsch", "uhr", "euro",
        "wunderbar", "perfekt", "gelöst", "thema", "praktisch", "üben", "vielen", "dank", "ja", "nein", "doch"
    ]

    private static let frenchCoreWords: Set<String> = [
        "je", "j'ai", "j'habite", "j'en", "j'y", "tu", "il", "elle", "on", "nous", "vous",
        "ils", "elles", "suis", "es", "est", "sommes", "êtes", "sont", "ai", "as", "avons",
        "avez", "ont", "le", "la", "les", "un", "une", "des", "du", "de", "d'un", "d'une",
        "au", "aux", "en", "dans", "avec", "pour", "sur", "sous", "sans", "et", "ou", "mais",
        "donc", "parce", "que", "qui", "quoi", "qu'est", "c'est", "s'il", "ne", "pas", "plus",
        "très", "bien", "aussi", "toujours", "jamais", "aujourd'hui", "demain", "hier",
        "maintenant", "ici", "là", "bonjour", "bonsoir", "salut", "merci", "oui", "non",
        "beaucoup", "comment", "pourquoi", "où", "quand", "combien", "quel", "quelle",
        "voudrais", "peux", "pouvez", "vais", "allez", "fais", "fait", "faire", "parle",
        "parlez", "parler", "habite", "viens", "venir", "prends", "prendre", "vois", "voir",
        "monsieur", "madame", "plaît", "français", "française", "bravo", "parfaitement"
    ]

    private static let englishMetaTagPattern: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"^\s*(?:akk(?:usativ)?|dat(?:iv)?|nom(?:inativ)?|gen(?:itiv)?|m|f|n|pl|sg|masc\.?|fem\.?|neut\.?|formal|informal|polite|casual|singular|plural|indicative|subjonctif|transitive|intransitive|kun|on|literal\s*:.*|=\s*.*|english\s*:.*|meaning\s*:.*|note\s*:.*|tip\s*:.*)\s*$"#,
        options: [.caseInsensitive]
    )

    private static let parentheticalPattern: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"\(([^()\n]{1,160})\)|\[([^\[\]\n]{1,160})\]"#,
        options: []
    )

    private static let leadingMetaLabelPattern: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"(?i)^(?:written|spoken|direct|indirect|verbal|nominal|standard\s+oral|standard|kansai|tokyo|osaka|colloquial|literal|polite|casual|formal|informal|example|translation|english|meaning|note|tip|hint|answer|review)\s*(?:[:：]|·)\s*"#,
        options: []
    )

    private static let quotedTargetPattern: NSRegularExpression? = try? NSRegularExpression(
        pattern: #"[„"«]([^"”»\n]{2,240})["”»]"#,
        options: []
    )

    private static func containsJapaneseScript(_ text: String) -> Bool {
        text.unicodeScalars.contains { s in
            let v = s.value
            return (0x3040...0x309F).contains(v) // Hiragana
                || (0x30A0...0x30FF).contains(v) // Katakana
                || (0x4E00...0x9FFF).contains(v) // CJK Unified Ideographs
                || (0x3400...0x4DBF).contains(v) // CJK Extension A
                || (0xFF66...0xFF9F).contains(v) // Halfwidth Katakana
        }
    }

    private static func containsTargetDiacritics(_ text: String, languageId: String) -> Bool {
        switch languageId {
        case "german":
            return text.contains(where: { "äöüßÄÖÜ".contains($0) })
        case "french":
            return text.contains(where: { "éèêëàâçîïôùûüœæÉÈÊËÀÂÇÎÏÔÙÛÜŒÆ".contains($0) })
        case "japanese":
            return containsJapaneseScript(text)
        default:
            return false
        }
    }

    private static func lowercaseWords(in text: String) -> [String] {
        var words: [String] = []
        var current = ""
        for ch in text.lowercased() {
            if ch.isLetter || ((ch == "'" || ch == "’") && !current.isEmpty) {
                current.append(ch == "’" ? "'" : ch)
            } else if !current.isEmpty {
                let cleaned = current.trimmingCharacters(in: CharacterSet(charactersIn: "'"))
                if !cleaned.isEmpty { words.append(cleaned) }
                current = ""
            }
        }
        if !current.isEmpty {
            let cleaned = current.trimmingCharacters(in: CharacterSet(charactersIn: "'"))
            if !cleaned.isEmpty { words.append(cleaned) }
        }
        return words
    }

    /// Returns `true` when `text` is predominantly English rather than `targetLanguageId`.
    /// Conservative on single-word cognates so valid German/French loanwords are never dropped.
    public static func isPredominantlyEnglish(_ text: String, targetLanguageId: String) -> Bool {
        let lang = LearningLanguage.normalize(targetLanguageId)
        guard lang != "english" else { return false }
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }

        if lang == "japanese" {
            return !containsJapaneseScript(trimmed)
        }

        let words = lowercaseWords(in: trimmed)
        guard !words.isEmpty else { return false }

        let targetSet = (lang == "french") ? frenchCoreWords : germanCoreWords
        let sharedSet = (lang == "french") ? frenchSharedWords : germanSharedWords
        let hasDiacritics = containsTargetDiacritics(trimmed, languageId: lang)

        var englishHits = 0
        var targetHits = 0
        for w in words {
            if targetSet.contains(w) {
                targetHits += 1
            } else if strictEnglishOnlyWords.contains(w) && !sharedSet.contains(w) {
                englishHits += 1
            }
        }

        // Single-word guard: drop only unmistakable English-only words (never German/French cognates like Hotel/Taxi/Name)
        if words.count == 1 {
            return !hasDiacritics && targetHits == 0 && englishHits == 1
        }

        // Clear target-language content with no dominant English signal
        if (targetHits > 0 || hasDiacritics) && englishHits == 0 {
            return false
        }

        // Zero target-language signal + clear English stopwords -> English
        if targetHits == 0 && !hasDiacritics {
            if englishHits >= 2 { return true }
            if words.count <= 4 && englishHits >= 1 { return true }
        }

        // Mixed sentence dominated by English commentary (e.g. English explanation mentioning 1 target word)
        if englishHits >= 3 && englishHits > targetHits * 2 {
            return true
        }

        // Use Apple's on-device NLLanguageRecognizer constrained strictly to English vs target language
        guard words.count >= 3 else { return false }
        let targetNL: NLLanguage = (lang == "french") ? .french : .german
        let recognizer = NLLanguageRecognizer()
        recognizer.languageConstraints = [.english, targetNL]
        recognizer.processString(trimmed)
        let probs = recognizer.languageHypotheses(withMaximum: 2)
        let engProb = probs[.english] ?? 0
        let tgtProb = probs[targetNL] ?? 0

        if targetHits == 0 && !hasDiacritics {
            return engProb >= 0.78 && tgtProb < 0.25
        }
        return englishHits >= 2 && engProb >= 0.85 && tgtProb < 0.15
    }

    /// Removes English glosses, translations, meta labels, and English sentences so voice-over speaks
    /// strictly in the active learning language (`german`, `french`, `japanese`; unchanged when learning `english`).
    public static func sanitizeToTargetLanguage(_ text: String, languageId: String) -> String {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return "" }
        let lang = LearningLanguage.normalize(languageId)
        guard lang != "english" else { return trimmed }

        let rawLines = trimmed
            .replacingOccurrences(of: "\r\n", with: "\n")
            .replacingOccurrences(of: "\r", with: "\n")
            .components(separatedBy: "\n")

        var cleanedLines: [String] = []
        for rawLine in rawLines {
            let line = rawLine.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !line.isEmpty else { continue }

            // Preserve multi-speaker dialogue prefix ("Lena: ...") while filtering only the spoken body
            var speakerPrefix = ""
            var body = line
            if let colonRange = line.range(of: ":") ?? line.range(of: "：") {
                let candidateSpeaker = String(line[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespaces)
                let afterColon = String(line[colonRange.upperBound...]).trimmingCharacters(in: .whitespaces)
                let lowerSpeaker = candidateSpeaker.lowercased()
                let isMetaLabel = [
                    "written", "spoken", "direct", "indirect", "verbal", "nominal",
                    "standard oral", "standard", "kansai", "tokyo", "osaka", "colloquial", "literal",
                    "polite", "casual", "formal", "informal",
                    "example", "translation", "english", "meaning", "note", "tip", "hint", "answer"
                ].contains(lowerSpeaker)
                if isMetaLabel {
                    body = afterColon
                } else if !candidateSpeaker.isEmpty,
                          candidateSpeaker.count <= 24,
                          candidateSpeaker.split(whereSeparator: \.isWhitespace).count <= 3,
                          !afterColon.isEmpty,
                          !isPredominantlyEnglish(candidateSpeaker, targetLanguageId: lang) || candidateSpeaker.first?.isUppercase == true {
                    // Check if speaker is an actual person/role label used in multi-speaker dialogue scripts
                    let isRolePrefix = candidateSpeaker.range(
                        of: #"^[A-ZÄÖÜÀÂÆÇÉÈÊËÎÏÔŒÙÛÜŸ][A-Za-zÄÖÜäöüßÀ-ÿ.\- ]{0,22}$"#,
                        options: .regularExpression
                    ) != nil
                    let isEnglishProseLead = candidateSpeaker.split(whereSeparator: \.isWhitespace).count >= 2
                        && isPredominantlyEnglish(candidateSpeaker, targetLanguageId: lang)
                    if isRolePrefix && !isEnglishProseLead {
                        speakerPrefix = "\(candidateSpeaker): "
                        body = afterColon
                    } else if isEnglishProseLead {
                        // Drop English prose lead-in before colon (e.g. "In German you say: ...")
                        body = afterColon
                    }
                }
            }

            let filteredBody = filterTargetLanguageBody(body, languageId: lang)
            if !filteredBody.isEmpty {
                cleanedLines.append(speakerPrefix + filteredBody)
            }
        }

        return cleanedLines.joined(separator: "\n").trimmingCharacters(in: .whitespacesAndNewlines)
    }

    private static func filterTargetLanguageBody(_ rawBody: String, languageId: String) -> String {
        var s = rawBody

        // 1. Strip English/meta parenthetical & bracketed glosses (keep genuine target-language parentheticals)
        if let regex = parentheticalPattern {
            let ns = s as NSString
            let matches = regex.matches(in: s, range: NSRange(location: 0, length: ns.length))
            if !matches.isEmpty {
                let mutable = NSMutableString(string: s)
                for match in matches.reversed() {
                    let g1 = match.range(at: 1)
                    let g2 = match.range(at: 2)
                    let innerRange = g1.location != NSNotFound ? g1 : g2
                    guard innerRange.location != NSNotFound else { continue }
                    let inner = ns.substring(with: innerRange).trimmingCharacters(in: .whitespacesAndNewlines)
                    let isMetaTag = englishMetaTagPattern?.firstMatch(
                        in: inner,
                        range: NSRange(location: 0, length: (inner as NSString).length)
                    ) != nil
                    let hasArrowOrEq = inner.contains("->") || inner.contains("→") || inner.contains("=")
                    if isMetaTag || hasArrowOrEq || isPredominantlyEnglish(inner, targetLanguageId: languageId) {
                        mutable.replaceCharacters(in: match.range, with: " ")
                    }
                }
                s = String(mutable)
            }
        }

        // 2. Strip leading English meta labels & comparison arrows/symbols
        if let labelRx = leadingMetaLabelPattern {
            let ns = s as NSString
            s = labelRx.stringByReplacingMatches(in: s, range: NSRange(location: 0, length: ns.length), withTemplate: "")
        }
        s = s
            .replacingOccurrences(of: " -> ", with: "\u{001E}")
            .replacingOccurrences(of: "->", with: "\u{001E}")
            .replacingOccurrences(of: " → ", with: "\u{001E}")
            .replacingOccurrences(of: "→", with: "\u{001E}")
            .replacingOccurrences(of: " ↔ ", with: "\u{001E}")
            .replacingOccurrences(of: "↔", with: "\u{001E}")
            .replacingOccurrences(of: " vs. ", with: ", ", options: .caseInsensitive)
            .replacingOccurrences(of: " vs ", with: ", ", options: .caseInsensitive)

        // 3. Split into sentences/clauses and keep strictly target-language segments
        let segments = splitIntoFilterableSegments(s)
        var kept: [String] = []
        for rawSeg in segments {
            var seg = rawSeg.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !seg.isEmpty else { continue }

            if let labelRx = leadingMetaLabelPattern {
                let ns = seg as NSString
                seg = labelRx.stringByReplacingMatches(in: seg, range: NSRange(location: 0, length: ns.length), withTemplate: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            guard seg.unicodeScalars.contains(where: { CharacterSet.alphanumerics.contains($0) }) else { continue }

            // Handle "target — English translation" while preserving em-dashes when BOTH halves are target language
            if let dashFiltered = filterDashSeparatedSegment(seg, languageId: languageId) {
                kept.append(contentsOf: dashFiltered)
                continue
            }

            // Handle "English lead-in: target phrase" inside a single sentence
            if let colonRange = seg.range(of: ":") ?? seg.range(of: "：") {
                let left = String(seg[..<colonRange.lowerBound]).trimmingCharacters(in: .whitespacesAndNewlines)
                let right = String(seg[colonRange.upperBound...]).trimmingCharacters(in: .whitespacesAndNewlines)
                if !right.isEmpty && isPredominantlyEnglish(left, targetLanguageId: languageId) && !isPredominantlyEnglish(right, targetLanguageId: languageId) {
                    seg = right.trimmingCharacters(in: CharacterSet(charactersIn: "\"„”«» "))
                }
            }

            if !isPredominantlyEnglish(seg, targetLanguageId: languageId) {
                kept.append(seg)
            } else if let quotes = extractTargetLanguageQuotes(from: seg, languageId: languageId), !quotes.isEmpty {
                // English explanation containing a quoted target-language example -> speak only the target quote!
                kept.append(contentsOf: quotes)
            }
        }

        let joinedRaw: String
        if languageId == "japanese" {
            joinedRaw = kept.reduce(into: "") { acc, seg in
                guard !acc.isEmpty else {
                    acc = seg
                    return
                }
                if let last = acc.last, "。！？、」』）".contains(last) {
                    acc += seg
                } else {
                    acc += " " + seg
                }
            }
        } else {
            joinedRaw = kept.joined(separator: " ")
        }

        let joined = joinedRaw
            .replacingOccurrences(of: "\\s{2,}", with: " ", options: .regularExpression)
            .replacingOccurrences(of: "\\s+([.,!?;:])", with: "$1", options: .regularExpression)
            .trimmingCharacters(in: .whitespacesAndNewlines)
        return joined
    }

    /// Handles ` — ` / ` – ` inside a sentence: keeps the original dash pause when all halves
    /// belong to `languageId`, or drops English gloss halves cleanly.
    private static func filterDashSeparatedSegment(_ seg: String, languageId: String) -> [String]? {
        let separator: String
        if seg.contains(" — ") {
            separator = " — "
        } else if seg.contains(" – ") {
            separator = " – "
        } else {
            return nil
        }

        let parts = seg.components(separatedBy: separator)
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }
        guard parts.count >= 2 else { return nil }

        var keptParts: [String] = []
        var droppedAny = false
        for part in parts {
            var cleanedPart = part
            if let labelRx = leadingMetaLabelPattern {
                let ns = cleanedPart as NSString
                cleanedPart = labelRx.stringByReplacingMatches(in: cleanedPart, range: NSRange(location: 0, length: ns.length), withTemplate: "")
                    .trimmingCharacters(in: .whitespacesAndNewlines)
            }
            if !cleanedPart.isEmpty && !isPredominantlyEnglish(cleanedPart, targetLanguageId: languageId) {
                keptParts.append(cleanedPart)
            } else {
                droppedAny = true
                if let quotes = extractTargetLanguageQuotes(from: cleanedPart, languageId: languageId) {
                    keptParts.append(contentsOf: quotes)
                }
            }
        }
        if !droppedAny {
            return [keptParts.joined(separator: separator)]
        }
        return keptParts
    }

    private static func splitIntoFilterableSegments(_ text: String) -> [String] {
        // Split around arrow/comparison delimiter (\u{001E}) and standard sentence terminators (. ! ? 。 ！ ？)
        // while respecting common abbreviations and closing quotation marks.
        let arrowParts = text.components(separatedBy: "\u{001E}")

        var out: [String] = []
        let abbreviations: Set<String> = ["dr.", "mr.", "mrs.", "ms.", "prof.", "st.", "z.", "b.", "u.", "a.", "hr.", "fr.", "m.", "mme.", "mlle."]
        let closingQuotes: Set<Character> = ["\"", "”", "»", "」"]
        let endPuncts: Set<Character> = [".", "!", "?", "。", "！", "？"]

        for part in arrowParts {
            var current = ""
            let chars = Array(part)
            for i in chars.indices {
                let ch = chars[i]
                current.append(ch)

                // Split right after a closing quote that immediately follows terminal punctuation (e.g. `."`, `. »`, `！」`)
                if closingQuotes.contains(ch) {
                    let prefixWithoutQuote = current.dropLast().trimmingCharacters(in: .whitespaces)
                    if let prev = prefixWithoutQuote.last, endPuncts.contains(prev) {
                        let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                        if !trimmed.isEmpty { out.append(trimmed) }
                        current = ""
                    }
                    continue
                }

                guard endPuncts.contains(ch) else { continue }

                // Don't split inside ellipses or right before closing quote (handled when closing quote is read)
                let nextChar: Character? = (i + 1 < chars.count) ? chars[i + 1] : nil
                let nextNextChar: Character? = (i + 2 < chars.count) ? chars[i + 2] : nil
                if let nextChar, (nextChar == "." || closingQuotes.contains(nextChar)) {
                    continue
                }
                if nextChar == " ", let nextNextChar, closingQuotes.contains(nextNextChar) {
                    continue
                }
                if ch == "." {
                    let lastWord = current.split(whereSeparator: \.isWhitespace).last.map { String($0).lowercased() } ?? ""
                    if abbreviations.contains(lastWord) {
                        continue
                    }
                }
                let trimmed = current.trimmingCharacters(in: .whitespacesAndNewlines)
                if !trimmed.isEmpty { out.append(trimmed) }
                current = ""
            }
            let tail = current.trimmingCharacters(in: .whitespacesAndNewlines)
            if !tail.isEmpty { out.append(tail) }
        }
        return out
    }

    private static func extractTargetLanguageQuotes(from text: String, languageId: String) -> [String]? {
        guard let regex = quotedTargetPattern else { return nil }
        let ns = text as NSString
        let matches = regex.matches(in: text, range: NSRange(location: 0, length: ns.length))
        var results: [String] = []
        for match in matches {
            let r = match.range(at: 1)
            guard r.location != NSNotFound else { continue }
            let quoted = ns.substring(with: r).trimmingCharacters(in: .whitespacesAndNewlines)
            guard quoted.count >= 2 else { continue }
            let words = lowercaseWords(in: quoted)
            // Require meaningful target-language content (not a single English grammar term)
            if languageId == "japanese" {
                if containsJapaneseScript(quoted) { results.append(quoted) }
            } else if words.count >= 2 && !isPredominantlyEnglish(quoted, targetLanguageId: languageId) {
                results.append(quoted)
            }
        }
        return results.isEmpty ? nil : results
    }

    private func dispatchSystemSpeech(
        text: String,
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings,
        generation: UInt64,
        completion: (@Sendable (AVSpeechSynthesisVoice?) -> Void)? = nil
    ) {
        speechQueue.async { [weak self] in
            guard let self, self.currentSpeechGeneration() == generation else {
                completion?(nil)
                return
            }
            let picked = self.speakWithSystemVoice(
                text: text,
                bcp47: bcp47,
                slow: slow,
                cfg: cfg,
                generation: generation
            )
            completion?(picked)
        }
    }

    public func previewVoice(
        text: String,
        accentCode: String,
        overrideSettings: VoiceSettings? = nil
    ) async -> (ok: Bool, summary: String) {
        let cfg = overrideSettings ?? voiceSettings
        let generation = stopSpeechInternal(clearDisplayState: false)
        if currentlySpeakingText != text {
            currentlySpeakingText = text
        }

        if isNeuralProviderReady(for: cfg) {
            return await speakWithNeuralProvider(text: text, bcp47: accentCode, slow: false, cfg: cfg)
        }

        let voice: AVSpeechSynthesisVoice? = await withCheckedContinuation { continuation in
            dispatchSystemSpeech(
                text: text,
                bcp47: accentCode,
                slow: false,
                cfg: cfg,
                generation: generation
            ) { picked in
                continuation.resume(returning: picked)
            }
        }
        if let voice {
            return (true, "On-Device · \(Self.friendlyDisplayName(for: voice)) (\(voice.language))")
        }
        return (true, "On-Device (\(accentCode))")
    }

    public func stopSpeech() {
        _ = stopSpeechInternal(clearDisplayState: true)
    }

    @discardableResult
    private func stopSpeechInternal(clearDisplayState: Bool) -> UInt64 {
        let generation = nextSpeechGeneration()
        neuralTask?.cancel()
        neuralTask = nil
        progressTimer?.invalidate()
        progressTimer = nil
        audioPlayer?.stop()
        audioPlayer = nil
        playbackDelegate.resumeOnce()
        speechDelegate.clearAll()
        speechQueue.async { [weak self] in
            guard let self else { return }
            if self.synthesizer.isSpeaking {
                self.synthesizer.stopSpeaking(at: .immediate)
            }
        }
        if isLoadingNeuralAudio {
            isLoadingNeuralAudio = false
        }
        if isPaused { isPaused = false }
        if playbackProgress != 0 { playbackProgress = 0 }
        if playbackDuration != 0 { playbackDuration = 0 }
        if clearDisplayState {
            if currentlySpeakingText != nil { currentlySpeakingText = nil }
            if activeSpeakerName != nil { activeSpeakerName = nil }
            if activePlaybackSource != nil { activePlaybackSource = nil }
        } else if activeSpeakerName != nil {
            activeSpeakerName = nil
        }
        return generation
    }

    // MARK: - Human Neural Voice Ranking & Robotic Filtering

    public static func isRoboticVoice(_ candidate: VoiceCandidateDescriptor) -> Bool {
        let idLower = candidate.identifier.lowercased()
        let baseName = candidate.name.lowercased().split(separator: "(").first.map {
            String($0).trimmingCharacters(in: .whitespaces)
        } ?? candidate.name.lowercased()

        if roboticVoiceNames.contains(baseName) { return true }
        if idLower.contains("eloquence") { return true }
        if idLower.contains("com.apple.speech.synthesis.voice.") { return true }
        if idLower.contains("espeak") { return true }
        return false
    }

    public struct ActiveVoiceDiagnostic: Equatable, Sendable {
        public let displayName: String
        public let identifier: String
        public let locale: String
        public let isHighQualityNeural: Bool
        public let qualityBadge: String
        public let highQualityCountForLanguage: Int

        public init(
            displayName: String,
            identifier: String,
            locale: String,
            isHighQualityNeural: Bool,
            qualityBadge: String,
            highQualityCountForLanguage: Int
        ) {
            self.displayName = displayName
            self.identifier = identifier
            self.locale = locale
            self.isHighQualityNeural = isHighQualityNeural
            self.qualityBadge = qualityBadge
            self.highQualityCountForLanguage = highQualityCountForLanguage
        }
    }

    public static func isHighQualityVoice(_ candidate: VoiceCandidateDescriptor) -> Bool {
        if isRoboticVoice(candidate) { return false }
        let idLower = candidate.identifier.lowercased()
        return idLower.contains("siri.natural")
            || idLower.contains("gryphon-neural")
            || idLower.contains("neural")
            || idLower.contains("premium")
            || idLower.contains("enhanced")
            || candidate.qualityRaw >= 2
    }

    public static func scoreVoice(_ candidate: VoiceCandidateDescriptor, targetBcp47: String) -> Int {
        if isRoboticVoice(candidate) { return -1000 }

        let vLang = candidate.language.replacingOccurrences(of: "_", with: "-").lowercased()
        let target = targetBcp47.replacingOccurrences(of: "_", with: "-").lowercased()
        let targetBase = String(target.prefix(2))

        guard vLang.hasPrefix(targetBase) else { return -500 }

        // Exact locale gets a strong bonus, but neural/premium/enhanced quality ALWAYS beats robotic compact voices
        var score = (vLang == target) ? 140 : 40
        let idLower = candidate.identifier.lowercased()
        let baseName = candidate.name.lowercased().split(separator: "(").first.map {
            String($0).trimmingCharacters(in: .whitespaces)
        } ?? candidate.name.lowercased()

        if idLower.contains("gryphon-neural") || (idLower.contains("premium") && idLower.contains("neural")) {
            score += 310
        } else if idLower.contains("siri.natural") || idLower.contains("neural") {
            score += 290
        } else if idLower.contains("premium") || candidate.qualityRaw >= 3 {
            score += 260
        } else if idLower.contains("enhanced") || candidate.qualityRaw == 2 {
            score += 210
        } else if idLower.contains("super-compact") {
            score -= 95
        } else if idLower.contains("compact") {
            score -= 60
        }

        // Known warm human voices (e.g. Petra, Markus, Anna Premium, Daniel Enhanced, Simone)
        if knownHumanNames.contains(baseName) {
            score += 35
        }
        // Petra & Markus Enhanced/Premium are Apple's most natural offline German voices
        if targetBase == "de" && (baseName == "petra" || baseName == "markus" || baseName == "viktor") && candidate.qualityRaw >= 2 {
            score += 35
        }

        return score
    }

    public func activeSystemVoiceDiagnostic(for accentCode: String, settings: VoiceSettings? = nil) -> ActiveVoiceDiagnostic {
        let cfg = settings ?? voiceSettings
        let catalog = Self.systemVoiceCatalog()
        let voices = catalog.voices
        let descriptors = catalog.descriptors
        let targetBase = String(accentCode.prefix(2)).lowercased()
        let hqCount = descriptors.filter {
            $0.language.lowercased().hasPrefix(targetBase) && Self.isHighQualityVoice($0)
        }.count

        let prefId = cfg.preferredSystemVoices[accentCode]
        if let chosenDesc = Self.pickBestCandidate(from: descriptors, targetBcp47: accentCode, preferredIdentifier: prefId),
           let voice = voices.first(where: { $0.identifier == chosenDesc.identifier }) {
            let isHQ = Self.isHighQualityVoice(chosenDesc)
            let idLower = voice.identifier.lowercased()
            let badge: String
            if idLower.contains("gryphon-neural") {
                badge = "Apple Neural Premium (48kHz)"
            } else if idLower.contains("siri.natural") {
                badge = "Apple Siri Neural (48kHz)"
            } else if idLower.contains("premium") || voice.quality == .premium {
                badge = "Apple Premium Offline"
            } else if idLower.contains("enhanced") || voice.quality == .enhanced {
                badge = "Apple Enhanced Offline"
            } else {
                badge = "Compact Fallback (22kHz · Robotic)"
            }
            return ActiveVoiceDiagnostic(
                displayName: Self.friendlyDisplayName(for: voice),
                identifier: voice.identifier,
                locale: voice.language,
                isHighQualityNeural: isHQ,
                qualityBadge: badge,
                highQualityCountForLanguage: hqCount
            )
        }

        return ActiveVoiceDiagnostic(
            displayName: "System Default",
            identifier: "",
            locale: accentCode,
            isHighQualityNeural: false,
            qualityBadge: "Compact Fallback",
            highQualityCountForLanguage: hqCount
        )
    }

    public static func pickBestCandidate(
        from candidates: [VoiceCandidateDescriptor],
        targetBcp47: String,
        preferredIdentifier: String? = nil
    ) -> VoiceCandidateDescriptor? {
        if let pref = preferredIdentifier, !pref.isEmpty,
           let match = candidates.first(where: { $0.identifier == pref && !isRoboticVoice($0) }) {
            return match
        }
        let scored = candidates
            .map { (candidate: $0, score: scoreVoice($0, targetBcp47: targetBcp47)) }
            .filter { $0.score > -500 }
            .sorted { $0.score > $1.score }
        return scored.first?.candidate
    }

    public static func humanSystemVoices(for languageOrLocale: String) -> [AVSpeechSynthesisVoice] {
        let target = languageOrLocale.replacingOccurrences(of: "_", with: "-")
        let base = String(target.prefix(2)).lowercased()
        let catalog = systemVoiceCatalog()
        return zip(catalog.voices, catalog.descriptors)
            .filter { pair in
                pair.0.language.lowercased().hasPrefix(base) && !isRoboticVoice(pair.1)
            }
            .sorted { lhs, rhs in
                scoreVoice(lhs.1, targetBcp47: target) > scoreVoice(rhs.1, targetBcp47: target)
            }
            .map(\.0)
    }

    public static func friendlyDisplayName(for voice: AVSpeechSynthesisVoice) -> String {
        let id = voice.identifier
        let idLower = id.lowercased()
        if idLower.contains("siri.natural.") {
            let persona = id.components(separatedBy: ".").last ?? voice.name
            return "Siri Neural · \(persona)"
        }
        if idLower.contains("gryphon-neural") {
            let parts = id.components(separatedBy: "_")
            let persona = parts.count > 1 ? parts[1] : voice.name
            return "Apple Neural Premium · \(persona)"
        }
        if idLower.contains("premium") || voice.quality == .premium {
            return "\(voice.name) (Premium)"
        }
        if idLower.contains("enhanced") || voice.quality == .enhanced {
            return "\(voice.name) (Enhanced)"
        }
        return voice.name
    }

    public static func buildNeuralInstructions(
        accentCode: String,
        style: VoiceSpeakingStyle,
        slow: Bool
    ) -> String {
        let accentCue = accentOption(for: accentCode)?.neuralHint
            ?? "Speak in natural, idiomatic \(accentCode) with authentic native pronunciation."

        let styleCue: String
        switch style {
        case .natural:
            styleCue = "Use warm, natural human prosody with subtle breathing pauses between sentences."
        case .tutor:
            styleCue = "Speak like an encouraging, crystal-clear native language coach articulating cleanly without sounding robotic."
        case .conversational:
            styleCue = "Speak casually and expressively like a native friend talking over coffee."
        case .broadcast:
            styleCue = "Speak with crisp, poised news-broadcast clarity and balanced pacing."
        }

        let paceCue = slow
            ? "Deliver at a gentle, deliberate learner pace (~0.8x) with clean enunciation."
            : "Deliver at a natural everyday speaking pace."

        return "\(accentCue) \(styleCue) \(paceCue) Never sound flat or mechanical."
    }

    // MARK: - Multi-Speaker Conversational Dialogue Parser & Casting

    private static let nonSpeakerLabels: Set<String> = [
        "angebot", "hinweis", "achtung", "preis", "uhrzeit", "öffnungszeiten", "datum",
        "note", "warning", "tip", "example", "beispiel", "track", "part", "teil", "fazit",
        "ergebnis", "regel", "summary", "context", "focus", "trap"
    ]

    private static let femaleNameHints: Set<String> = [
        "frau", "anna", "hannah", "lena", "clara", "mia", "sara", "sarah", "emma", "maya",
        "sophie", "julia", "petra", "helena", "nina", "laura", "lisa", "katharina", "elena",
        "priya", "chloe", "chloé", "rachel", "amira", "moderatorin", "kritikerin", "ärztin", "verkäuferin",
        "rezeptionistin", "studentin", "autorin", "professorin", "novak", "berger", "keller", "meier",
        "camille", "claire", "élodie", "elodie", "manon", "léa", "lea", "nadia", "marie", "céline", "celine",
        "madame", "mme", "yuki", "haruka", "sakura", "yumi", "aiko", "hina", "akiko", "keiko", "mai", "rin"
    ]

    private static let maleNameHints: Set<String> = [
        "herr", "lukas", "lucas", "markus", "viktor", "martin", "yannick", "tobias", "jonas", "max",
        "paul", "david", "tom", "ben", "liam", "leo", "daniel", "oliver", "james", "noah",
        "stefan", "felix", "alex", "moderator", "interviewer", "schaffner", "arzt", "verkäufer",
        "kellner", "becker", "steiner", "lindner", "gruber", "weber", "vance", "tutor", "host", "guest",
        "thomas", "julien", "antoine", "hugo", "marc", "nicolas", "pierre", "monsieur", "m",
        "kenji", "takashi", "hiroshi", "ren", "daiki", "kenta", "taro", "sato", "tanaka", "suzuki"
    ]

    /// Parses multi-speaker dialogue scripts (both newline-separated and inline `Name: ...` turns).
    /// Returns an empty array if the text is a single-speaker monologue (fewer than 2 speakers).
    public static func parseDialogueTurns(_ text: String) -> [DialogueTurn] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        // Match speaker labels at start of string, after newline, or after sentence punctuation (. ! ? —)
        guard let regex = dialogueTurnRegex else {
            return []
        }

        let nsText = trimmed as NSString
        let matches = regex.matches(in: trimmed, options: [], range: NSRange(location: 0, length: nsText.length))
        guard matches.count >= 2 else { return [] }

        var rawTurns: [(speaker: String, text: String)] = []
        for idx in 0..<matches.count {
            let match = matches[idx]
            let speakerRange = match.range(at: 1)
            guard speakerRange.location != NSNotFound else { continue }
            let speaker = nsText.substring(with: speakerRange).trimmingCharacters(in: .whitespacesAndNewlines)
            if nonSpeakerLabels.contains(speaker.lowercased()) { continue }
            // Avoid matching > 3 words before colon (likely a prose clause, not a speaker label)
            if speaker.split(separator: " ").count > 3 { continue }

            let textStart = match.range.location + match.range.length
            let textEnd = (idx + 1 < matches.count) ? matches[idx + 1].range.location : nsText.length
            guard textEnd > textStart else { continue }
            let spoken = nsText
                .substring(with: NSRange(location: textStart, length: textEnd - textStart))
                .trimmingCharacters(in: .whitespacesAndNewlines)
            guard !spoken.isEmpty else { continue }
            rawTurns.append((speaker: speaker, text: spoken))
        }

        var speakerIndexMap: [String: Int] = [:]
        var turns: [DialogueTurn] = []
        for item in rawTurns {
            let key = item.speaker.lowercased()
            let spIdx: Int
            if let existing = speakerIndexMap[key] {
                spIdx = existing
            } else {
                spIdx = speakerIndexMap.count
                speakerIndexMap[key] = spIdx
            }
            turns.append(DialogueTurn(speaker: item.speaker, text: item.text, speakerIndex: spIdx))
        }

        return speakerIndexMap.count >= 2 ? turns : []
    }

    private static func inferredGender(for speakerName: String) -> AVSpeechSynthesisVoiceGender {
        let tokens = speakerName
            .lowercased()
            .replacingOccurrences(of: ".", with: "")
            .split(whereSeparator: { $0.isWhitespace || $0 == "-" })
            .map(String.init)
        for token in tokens {
            if femaleNameHints.contains(token) { return .female }
            if maleNameHints.contains(token) { return .male }
        }
        return .unspecified
    }

    public static func parseSampleRate(from mimeType: String, fallback: Int = 24000) -> Int {
        let lower = mimeType.lowercased()
        guard let range = lower.range(of: #"rate=(\d{4,6})"#, options: .regularExpression) else {
            return fallback
        }
        let digits = lower[range].replacingOccurrences(of: "rate=", with: "")
        if let parsed = Int(digits), (8000...96000).contains(parsed) {
            return parsed
        }
        return fallback
    }

    /// Prepends a standard 44-byte RIFF/WAVE PCM header to raw 16-bit signed little-endian PCM bytes.
    public static func wrapPCM16AsWAV(_ pcmData: Data, sampleRate: Int = 24000, channels: Int = 1) -> Data {
        let bitsPerSample = 16
        let byteRate = UInt32(sampleRate * channels * (bitsPerSample / 8))
        let blockAlign = UInt16(channels * (bitsPerSample / 8))
        let dataSize = UInt32(pcmData.count)
        let chunkSize = UInt32(36) &+ dataSize

        var wav = Data(capacity: 44 + pcmData.count)
        wav.append(contentsOf: "RIFF".utf8)
        var leChunkSize = chunkSize.littleEndian
        wav.append(Data(bytes: &leChunkSize, count: 4))
        wav.append(contentsOf: "WAVE".utf8)
        wav.append(contentsOf: "fmt ".utf8)
        var subchunk1Size = UInt32(16).littleEndian
        wav.append(Data(bytes: &subchunk1Size, count: 4))
        var audioFormat = UInt16(1).littleEndian
        wav.append(Data(bytes: &audioFormat, count: 2))
        var leChannels = UInt16(channels).littleEndian
        wav.append(Data(bytes: &leChannels, count: 2))
        var leSampleRate = UInt32(sampleRate).littleEndian
        wav.append(Data(bytes: &leSampleRate, count: 4))
        var leByteRate = byteRate.littleEndian
        wav.append(Data(bytes: &leByteRate, count: 4))
        var leBlockAlign = blockAlign.littleEndian
        wav.append(Data(bytes: &leBlockAlign, count: 2))
        var leBitsPerSample = UInt16(bitsPerSample).littleEndian
        wav.append(Data(bytes: &leBitsPerSample, count: 2))
        wav.append(contentsOf: "data".utf8)
        var leDataSize = dataSize.littleEndian
        wav.append(Data(bytes: &leDataSize, count: 4))
        wav.append(pcmData)
        return wav
    }

    public static func resolveGeminiTTSEndpoint(_ endpoint: String, model: String) -> URL? {
        let effectiveModel = (model.isEmpty ? "gemini-2.5-flash-preview-tts" : model)
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .replacingOccurrences(of: "models/", with: "")
        var base = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        while base.hasSuffix("/") { base.removeLast() }
        if base.isEmpty {
            base = VoiceProviderType.gemini.defaultEndpoint
        }
        if base.range(of: "generateContent", options: .caseInsensitive) != nil {
            let clean = base.split(separator: "?", maxSplits: 1).first.map(String.init) ?? base
            return URL(string: clean)
        }
        if base.range(of: #"/models/[^/]+$"#, options: [.regularExpression, .caseInsensitive]) != nil {
            return URL(string: "\(base):generateContent")
        }
        if base.lowercased().hasSuffix("/models") {
            return URL(string: "\(base)/\(effectiveModel):generateContent")
        }
        return URL(string: "\(base)/models/\(effectiveModel):generateContent")
    }

    public static func buildGeminiTTSRequestBody(
        text: String,
        accentCode: String,
        style: VoiceSpeakingStyle,
        slow: Bool,
        voice: String,
        dialogueTurns: [DialogueTurn]? = nil,
        secondaryVoice: String? = nil
    ) -> [String: Any] {
        let directorCue = buildNeuralInstructions(accentCode: accentCode, style: style, slow: slow)

        var distinctSpeakers: [(speaker: String, speakerIndex: Int)] = []
        if let turns = dialogueTurns, turns.count >= 2 {
            var seen = Set<String>()
            for t in turns {
                let norm = t.speaker.lowercased()
                if !seen.contains(norm) {
                    seen.insert(norm)
                    distinctSpeakers.append((speaker: t.speaker, speakerIndex: t.speakerIndex))
                }
            }
        }

        if let turns = dialogueTurns, distinctSpeakers.count == 2 {
            let primaryVoice = voice.isEmpty ? "Aoede" : voice
            let altVoice: String
            if let sec = secondaryVoice, !sec.isEmpty, sec != primaryVoice {
                altVoice = sec
            } else {
                altVoice = (primaryVoice == "Charon") ? "Aoede" : "Charon"
            }

            let lines = turns.map { turn in
                let canonical = distinctSpeakers.first(where: { $0.speakerIndex == turn.speakerIndex })?.speaker ?? turn.speaker
                return "\(canonical): \(turn.text)"
            }
            let promptText = ([
                "Read this live human conversation naturally. \(directorCue)",
                "Maintain authentic turn-taking, subtle breathing, and spontaneous conversational warmth without reading speaker labels aloud:",
                ""
            ] + lines).joined(separator: "\n")

            return [
                "contents": [["parts": [["text": promptText]]]],
                "generationConfig": [
                    "responseModalities": ["AUDIO"],
                    "speechConfig": [
                        "multiSpeakerVoiceConfig": [
                            "speakerVoiceConfigs": [
                                [
                                    "speaker": distinctSpeakers[0].speaker,
                                    "voiceConfig": ["prebuiltVoiceConfig": ["voiceName": primaryVoice]]
                                ],
                                [
                                    "speaker": distinctSpeakers[1].speaker,
                                    "voiceConfig": ["prebuiltVoiceConfig": ["voiceName": altVoice]]
                                ]
                            ]
                        ]
                    ]
                ]
            ]
        }

        let promptText = "\(directorCue)\nSpeak only the exact text below naturally:\n\n\(text)"
        return [
            "contents": [["parts": [["text": promptText]]]],
            "generationConfig": [
                "responseModalities": ["AUDIO"],
                "speechConfig": [
                    "voiceConfig": [
                        "prebuiltVoiceConfig": [
                            "voiceName": voice.isEmpty ? "Aoede" : voice
                        ]
                    ]
                ]
            ]
        ]
    }

    public static func buildElevenLabsRequestBody(
        text: String,
        model: String,
        style: VoiceSpeakingStyle,
        speed: Double,
        accentCode: String,
        previousText: String? = nil,
        nextText: String? = nil
    ) -> [String: Any] {
        let effectiveModel = model.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty
            ? "eleven_multilingual_v2"
            : model.trimmingCharacters(in: .whitespacesAndNewlines)
        let modelLower = effectiveModel.lowercased()
        let isV3 = modelLower.contains("v3")
        let isFlash = modelLower.contains("flash")

        let stability: Double
        let styleWeight: Double
        switch style {
        case .conversational:
            stability = 0.35
            styleWeight = 0.45
        case .natural:
            stability = 0.45
            styleWeight = 0.30
        case .tutor:
            stability = 0.60
            styleWeight = 0.20
        case .broadcast:
            stability = 0.65
            styleWeight = 0.15
        }

        var voiceSettings: [String: Any] = [
            "stability": stability,
            "similarity_boost": 0.78,
            "style": styleWeight,
            "use_speaker_boost": true
        ]
        if !isV3 {
            let clamped = max(0.7, min(1.2, (speed * 100).rounded() / 100))
            voiceSettings["speed"] = clamped
        }

        var body: [String: Any] = [
            "text": text,
            "model_id": effectiveModel,
            "voice_settings": voiceSettings
        ]
        if let prev = previousText?.trimmingCharacters(in: .whitespacesAndNewlines), !prev.isEmpty {
            body["previous_text"] = prev
        }
        if let nxt = nextText?.trimmingCharacters(in: .whitespacesAndNewlines), !nxt.isEmpty {
            body["next_text"] = nxt
        }
        let langBase = String(accentCode.prefix(2)).lowercased()
        if (isFlash || isV3) && langBase.count == 2 && langBase.allSatisfy({ $0.isLetter }) {
            body["language_code"] = langBase
        }
        return body
    }

    public static func buildOpenAIDialogueInstructions(
        accentCode: String,
        style: VoiceSpeakingStyle,
        speakerName: String,
        speakerIndex: Int,
        slow: Bool,
        previousTurn: DialogueTurn? = nil
    ) -> String {
        let base = buildNeuralInstructions(accentCode: accentCode, style: style, slow: slow)
        let roleCue = speakerIndex % 2 == 0
            ? "You are \(speakerName) speaking spontaneously in a natural live two-person conversation."
            : "You are \(speakerName), responding warmly and naturally as the conversation partner."
        let contextCue: String
        if let previousTurn {
            let snippet = String(previousTurn.text.prefix(140))
            contextCue = " Respond naturally right after \(previousTurn.speaker) said: \"\(snippet)\"."
        } else {
            contextCue = ""
        }
        return "\(base) \(roleCue)\(contextCue) Never sound like you are reading a script."
    }

    public static func naturalTurnPauseSeconds(
        previousText: String,
        nextText: String,
        slow: Bool
    ) -> Double {
        let trimmed = previousText.trimmingCharacters(in: .whitespacesAndNewlines)
        let base: Double
        if !trimmed.isEmpty && (trimmed.count <= 28 || trimmed.hasSuffix("!") || trimmed.hasSuffix("—")) {
            base = 0.12
        } else if trimmed.hasSuffix("?") {
            base = 0.20
        } else if trimmed.count >= 95 {
            base = 0.30
        } else {
            base = 0.22
        }
        return slow ? base * 1.25 : base
    }

    public static func checkLocalTTSServer(endpoint: String) async -> (ok: Bool, message: String) {
        let trimmed = endpoint.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else {
            return (false, "Enter a local TTS endpoint URL first.")
        }
        var origin = trimmed
        while origin.hasSuffix("/") { origin.removeLast() }
        if let v1Range = origin.range(of: "/v1/", options: .caseInsensitive) {
            origin = String(origin[..<v1Range.lowerBound])
        }

        let candidates = ["\(origin)/v1/models", "\(origin)/health"]
        for rawUrl in candidates {
            guard let url = URL(string: rawUrl) else { continue }
            var req = URLRequest(url: url)
            req.httpMethod = "GET"
            req.timeoutInterval = 3
            if let (data, resp) = try? await URLSession.shared.data(for: req),
               let http = resp as? HTTPURLResponse,
               (200...299).contains(http.statusCode) {
                var modelIds: [String] = []
                if let json = try? JSONSerialization.jsonObject(with: data) as? [String: Any] {
                    if let arr = json["data"] as? [[String: Any]] {
                        modelIds = arr.compactMap { $0["id"] as? String }
                    } else if let arr = json["models"] as? [String] {
                        modelIds = arr
                    }
                }
                let suffix = modelIds.isEmpty ? "" : " (\(modelIds.prefix(3).joined(separator: ", ")))"
                return (true, "Local TTS server reachable at \(origin)\(suffix).")
            }
        }
        return (false, "Could not reach \(origin). Start mlx-audio (port 8000) or Kokoro-FastAPI (port 8880) and retry.")
    }

    private static func buildNeuralConversationInstructions(
        accentCode: String,
        speakerName: String,
        speakerIndex: Int,
        slow: Bool
    ) -> String {
        let accentCue = accentOption(for: accentCode)?.neuralHint
            ?? "Speak in natural, idiomatic \(accentCode)."
        let personaTone = speakerIndex % 2 == 0
            ? "Speak spontaneously like a real person in a live face-to-face conversation with warm inflection, natural rhythm, and authentic reactions."
            : "Speak as the conversation partner with a distinct, relaxed, responsive tone, natural everyday cadence, and genuine human warmth."
        let paceCue = slow
            ? "Keep a clear, unhurried learner pace (~0.82x)."
            : "Use natural everyday conversational speed."
        return "\(accentCue) You are \(speakerName). \(personaTone) \(paceCue) Never sound like you are reading a scripted announcement."
    }

    private static func neuralVoiceForDialogueSpeaker(
        cfg: VoiceSettings,
        bcp47: String,
        speakerName: String,
        speakerIndex: Int
    ) -> String {
        let isGerman = bcp47.lowercased().hasPrefix("de")
        let inferred = inferredGender(for: speakerName)
        let primary = cfg.neuralVoice.isEmpty ? cfg.provider.defaultVoice : cfg.neuralVoice

        switch cfg.provider {
        case .gemini:
            let femaleVoices = ["Aoede", "Kore", "Zephyr", "Leda"]
            let maleVoices = ["Charon", "Puck", "Orus", "Fenrir"]
            let primaryLower = primary.lowercased()
            if speakerIndex == 0 {
                if inferred == .male && femaleVoices.contains(where: { $0.lowercased() == primaryLower }) {
                    return "Charon"
                }
                if inferred == .female && maleVoices.contains(where: { $0.lowercased() == primaryLower }) {
                    return "Aoede"
                }
                return primary
            }
            if inferred == .male {
                return maleVoices.first(where: { $0.lowercased() != primaryLower }) ?? "Charon"
            }
            if inferred == .female {
                return femaleVoices.first(where: { $0.lowercased() != primaryLower }) ?? "Kore"
            }
            return femaleVoices.contains(where: { $0.lowercased() == primaryLower }) ? "Charon" : "Aoede"

        case .openai:
            let femaleVoices = ["coral", "sage", "nova", "shimmer"]
            let maleVoices = ["ash", "echo", "onyx", "fable"]
            if speakerIndex == 0 {
                if inferred == .male && femaleVoices.contains(primary.lowercased()) {
                    return "ash"
                }
                return primary
            }
            if inferred == .male {
                return maleVoices.first(where: { $0 != primary.lowercased() }) ?? "ash"
            }
            if inferred == .female {
                return femaleVoices.first(where: { $0 != primary.lowercased() }) ?? "sage"
            }
            return femaleVoices.contains(primary.lowercased()) ? "ash" : "coral"

        case .elevenlabs:
            let femaleId = "XB0fDUnXU5powFXDhCwa" // Charlotte
            let maleId = "JBFqnCBsd6RMkjVDRZzb"   // George
            if speakerIndex == 0 { return primary }
            if inferred == .male { return primary == maleId ? "onwK4e9ZLuTAKqWW03F9" : maleId }
            if inferred == .female { return primary == femaleId ? "EXAVITQu4vr4xnSDxMaL" : femaleId }
            return primary == maleId ? femaleId : maleId

        case .localOpenAI:
            let lowerBcp = bcp47.lowercased()
            if isGerman {
                let male = "de_DE-thorsten-high"
                let female = "de_DE-eva_k-x_low"
                if speakerIndex == 0 {
                    return inferred == .female ? female : (inferred == .male ? male : primary)
                }
                return primary == male ? female : male
            } else if lowerBcp.hasPrefix("ja") {
                let female = "jf_alpha"
                let male = "jm_kumo"
                if speakerIndex == 0 { return inferred == .male ? male : female }
                return primary == male ? female : male
            } else if lowerBcp.hasPrefix("fr") {
                return "ff_siwis"
            } else {
                let female = "bf_emma"
                let male = "bm_george"
                if speakerIndex == 0 { return primary }
                return primary == male ? female : male
            }

        case .system:
            return primary
        }
    }

    public static func splitIntoNaturalPhrases(_ text: String) -> [String] {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard cleaned.count > 95 else { return [cleaned] }
        var chunks: [String] = []
        var current = ""
        for ch in cleaned {
            current.append(ch)
            if ".!?。！？".contains(ch) && current.trimmingCharacters(in: .whitespaces).count >= 16 {
                chunks.append(current.trimmingCharacters(in: .whitespaces))
                current = ""
            }
        }
        let tail = current.trimmingCharacters(in: .whitespaces)
        if !tail.isEmpty {
            chunks.append(tail)
        }
        return chunks.isEmpty ? [cleaned] : chunks
    }

    // MARK: - Private Synthesis Implementations

    @discardableResult
    private func speakWithSystemVoice(
        text: String,
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings,
        generation: UInt64
    ) -> AVSpeechSynthesisVoice? {
        guard currentSpeechGeneration() == generation else { return nil }
        #if os(iOS)
        let session = AVAudioSession.sharedInstance()
        try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
        try? session.setActive(true)
        #endif

        // Re-instantiate AVSpeechSynthesizer cleanly if previously speaking to avoid
        // macOS neural voice rate/prosody glitches after stopSpeaking(at: .immediate).
        if synthesizer.isSpeaking {
            synthesizer.stopSpeaking(at: .immediate)
            synthesizer = AVSpeechSynthesizer()
            synthesizer.delegate = speechDelegate
        }
        speechDelegate.clearAll()

        let catalog = Self.systemVoiceCatalog()
        let voices = catalog.voices
        let descriptors = catalog.descriptors
        let prefId = cfg.preferredSystemVoices[bcp47]
        let chosenDesc = Self.pickBestCandidate(from: descriptors, targetBcp47: bcp47, preferredIdentifier: prefId)
        let chosenVoice = chosenDesc.flatMap { d in voices.first { $0.identifier == d.identifier } }
            ?? AVSpeechSynthesisVoice(language: bcp47)

        let isNeuralOrHQ = chosenDesc.map { Self.isHighQualityVoice($0) } ?? false

        // Multi-speaker conversational dialogue playback: strip speaker names and cast distinct voices/personas!
        let dialogueTurns = Self.parseDialogueTurns(text)
        if !dialogueTurns.isEmpty {
            let rankedHumanVoices = Self.humanSystemVoices(for: bcp47)
            let highQualityPool = rankedHumanVoices.filter { v in
                let d = VoiceCandidateDescriptor(identifier: v.identifier, name: v.name, language: v.language, qualityRaw: v.quality.rawValue)
                return Self.isHighQualityVoice(d)
            }
            let castingPool = highQualityPool.count >= 2 ? highQualityPool : (chosenVoice.map { [$0] } ?? rankedHumanVoices)

            var voiceBySpeakerIndex: [Int: AVSpeechSynthesisVoice] = [:]
            var usedVoiceIds = Set<String>()

            for turn in dialogueTurns {
                if voiceBySpeakerIndex[turn.speakerIndex] == nil {
                    let targetGender = Self.inferredGender(for: turn.speaker)
                    let picked: AVSpeechSynthesisVoice? =
                        castingPool.first(where: { !usedVoiceIds.contains($0.identifier) && targetGender != .unspecified && $0.gender == targetGender })
                        ?? castingPool.first(where: { !usedVoiceIds.contains($0.identifier) })
                        ?? chosenVoice
                    if let picked {
                        voiceBySpeakerIndex[turn.speakerIndex] = picked
                        usedVoiceIds.insert(picked.identifier)
                    }
                }
            }

            let distinctVoicesAvailable = Set(voiceBySpeakerIndex.values.map(\.identifier)).count >= 2
            let baseRate: Float = slow ? 0.45 : AVSpeechUtteranceDefaultSpeechRate

            for (idx, turn) in dialogueTurns.enumerated() {
                let speakerVoice = voiceBySpeakerIndex[turn.speakerIndex] ?? chosenVoice
                let utterance = AVSpeechUtterance(string: turn.text)
                utterance.voice = speakerVoice

                if distinctVoicesAvailable {
                    // Two distinct neural/enhanced human voices: keep pure 1.0 pitch & natural cadence!
                    let speakerRateAdj: Float = (turn.speakerIndex % 2 == 0) ? 1.0 : 0.98
                    utterance.rate = (!slow && abs(cfg.rateMultiplier - 1.0) < 0.01 && speakerRateAdj == 1.0)
                        ? AVSpeechUtteranceDefaultSpeechRate
                        : max(AVSpeechUtteranceMinimumSpeechRate, min(AVSpeechUtteranceMaximumSpeechRate, baseRate * Float(cfg.rateMultiplier) * speakerRateAdj))
                    utterance.pitchMultiplier = 1.0
                } else {
                    // Single high-quality voice installed: preserve pure neural timbre (1.0 pitch)
                    // and differentiate speakers cleanly via subtle cadence & turn pauses.
                    let gender = Self.inferredGender(for: turn.speaker)
                    let isLowerVoice = (gender == .male) || (gender == .unspecified && turn.speakerIndex % 2 == 1)
                    let pitch: Float = isNeuralOrHQ ? 1.0 : (isLowerVoice ? 0.97 : 1.02)
                    let paceFactor: Float = isLowerVoice ? 0.97 : 1.01
                    utterance.rate = max(
                        AVSpeechUtteranceMinimumSpeechRate,
                        min(AVSpeechUtteranceMaximumSpeechRate, baseRate * Float(cfg.rateMultiplier) * paceFactor)
                    )
                    utterance.pitchMultiplier = pitch
                }

                utterance.prefersAssistiveTechnologySettings = false
                utterance.preUtteranceDelay = idx == 0 ? 0.03 : 0.08
                if idx < dialogueTurns.count - 1 {
                    utterance.postUtteranceDelay = Self.naturalTurnPauseSeconds(
                        previousText: turn.text,
                        nextText: dialogueTurns[idx + 1].text,
                        slow: slow
                    )
                } else {
                    utterance.postUtteranceDelay = 0.04
                }
                speechDelegate.register(utterance: utterance, speaker: turn.speaker, generation: generation)
                synthesizer.speak(utterance)
            }

            return chosenVoice
        }

        if isNeuralOrHQ {
            // Neural/Siri/Premium voices produce far more natural human intonation when given
            // the full text in ONE utterance with untouched pitchMultiplier (1.0) and natural rate.
            let utterance = AVSpeechUtterance(string: text)
            utterance.voice = chosenVoice
            let baseRate: Float = slow ? 0.45 : AVSpeechUtteranceDefaultSpeechRate
            if !slow && abs(cfg.rateMultiplier - 1.0) < 0.01 {
                utterance.rate = AVSpeechUtteranceDefaultSpeechRate
            } else {
                utterance.rate = max(
                    AVSpeechUtteranceMinimumSpeechRate,
                    min(AVSpeechUtteranceMaximumSpeechRate, baseRate * Float(cfg.rateMultiplier))
                )
            }
            utterance.pitchMultiplier = 1.0
            utterance.prefersAssistiveTechnologySettings = false
            speechDelegate.register(utterance: utterance, speaker: "", generation: generation)
            synthesizer.speak(utterance)
        } else {
            // Compact fallback voices benefit from gentle phrase pacing
            let baseRate: Float = slow ? 0.41 : 0.49
            let scaledRate = max(
                AVSpeechUtteranceMinimumSpeechRate,
                min(AVSpeechUtteranceMaximumSpeechRate, baseRate * Float(cfg.rateMultiplier))
            )
            let phrases = Self.splitIntoNaturalPhrases(text)
            for (idx, phrase) in phrases.enumerated() {
                let utterance = AVSpeechUtterance(string: phrase)
                utterance.voice = chosenVoice
                utterance.rate = scaledRate
                utterance.pitchMultiplier = 1.0
                utterance.prefersAssistiveTechnologySettings = false
                utterance.preUtteranceDelay = idx == 0 ? 0.02 : 0.04
                utterance.postUtteranceDelay = idx < phrases.count - 1 ? 0.12 : 0.04
                speechDelegate.register(utterance: utterance, speaker: "", generation: generation)
                synthesizer.speak(utterance)
            }
        }

        return chosenVoice
    }

    @discardableResult
    private func speakWithNeuralProvider(
        text: String,
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings
    ) async -> (ok: Bool, summary: String) {
        let dialogueTurns = Self.parseDialogueTurns(text)
        if !dialogueTurns.isEmpty {
            return await speakDialogueWithNeuralProvider(turns: dialogueTurns, bcp47: bcp47, slow: slow, cfg: cfg)
        }
        let singleVoice = Self.resolveSingleSpeakerVoice(cfg: cfg, bcp47: bcp47)
        return await fetchAndPlaySingleNeuralSegment(
            text: text,
            bcp47: bcp47,
            slow: slow,
            cfg: cfg,
            voiceOverride: singleVoice,
            instructionsOverride: nil,
            speakerLabel: nil,
            fallbackFullText: text
        )
    }

    private func resolvePlaybackRate(for cfg: VoiceSettings, slow: Bool) -> Float {
        let isV3 = cfg.provider == .elevenlabs && cfg.model.lowercased().contains("v3")
        if cfg.provider == .gemini || isV3 {
            let base: Double = slow ? 0.84 : 1.0
            return Float(max(0.80, min(1.20, base * cfg.rateMultiplier)))
        }
        return 1.0
    }

    private func speakDialogueWithNeuralProvider(
        turns: [DialogueTurn],
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings
    ) async -> (ok: Bool, summary: String) {
        await MainActor.run {
            self.isLoadingNeuralAudio = true
            self.lastVoiceNotice = nil
        }

        defer {
            Task { @MainActor in
                self.isLoadingNeuralAudio = false
                self.activeSpeakerName = nil
                self.currentlySpeakingText = nil
            }
        }

        do {
            let playbackRate = resolvePlaybackRate(for: cfg, slow: slow)
            let distinctSpeakerIndices = Array(Set(turns.map(\.speakerIndex))).sorted()

            // Google Gemini 2.5 TTS synthesizes an entire 2-speaker conversation in ONE call!
            if cfg.provider == .gemini && distinctSpeakerIndices.count == 2,
               let first0 = turns.first(where: { $0.speakerIndex == distinctSpeakerIndices[0] }),
               let first1 = turns.first(where: { $0.speakerIndex == distinctSpeakerIndices[1] }) {
                let voice0 = Self.neuralVoiceForDialogueSpeaker(
                    cfg: cfg,
                    bcp47: bcp47,
                    speakerName: first0.speaker,
                    speakerIndex: 0
                )
                let voice1 = Self.neuralVoiceForDialogueSpeaker(
                    cfg: cfg,
                    bcp47: bcp47,
                    speakerName: first1.speaker,
                    speakerIndex: 1
                )
                let combinedText = turns.map { "\($0.speaker): \($0.text)" }.joined(separator: "\n")
                let data = try await fetchNeuralAudioData(
                    text: combinedText,
                    bcp47: bcp47,
                    slow: slow,
                    cfg: cfg,
                    voiceOverride: voice0,
                    instructionsOverride: nil,
                    geminiDialogue: (turns: turns, secondaryVoice: voice1)
                )
                if Task.isCancelled { return (false, "Cancelled") }
                await MainActor.run {
                    self.isLoadingNeuralAudio = false
                    self.activeSpeakerName = "\(first0.speaker) & \(first1.speaker)"
                }
                try await playAudioDataAndWait(data, playbackRate: playbackRate)
                return (true, "Gemini TTS · Multi-Speaker Dialogue (\(bcp47))")
            }

            // Fetch all turns concurrently while preserving turn order so playback has zero mid-dialogue delay
            let indexedResults = try await withThrowingTaskGroup(of: (Int, Data).self) { group in
                for (idx, turn) in turns.enumerated() {
                    group.addTask {
                        if Task.isCancelled { throw CancellationError() }
                        let voiceId = Self.neuralVoiceForDialogueSpeaker(
                            cfg: cfg,
                            bcp47: bcp47,
                            speakerName: turn.speaker,
                            speakerIndex: turn.speakerIndex
                        )
                        let instructions: String? = cfg.provider == .openai
                            ? Self.buildOpenAIDialogueInstructions(
                                accentCode: bcp47,
                                style: cfg.speakingStyle,
                                speakerName: turn.speaker,
                                speakerIndex: turn.speakerIndex,
                                slow: slow,
                                previousTurn: idx > 0 ? turns[idx - 1] : nil
                            )
                            : nil
                        let prevText = idx > 0 ? turns[idx - 1].text : nil
                        let nextText = idx < turns.count - 1 ? turns[idx + 1].text : nil
                        let data = try await self.fetchNeuralAudioData(
                            text: turn.text,
                            bcp47: bcp47,
                            slow: slow,
                            cfg: cfg,
                            voiceOverride: voiceId,
                            instructionsOverride: instructions,
                            previousText: prevText,
                            nextText: nextText
                        )
                        return (idx, data)
                    }
                }

                var collected: [(Int, Data)] = []
                for try await pair in group {
                    collected.append(pair)
                }
                return collected.sorted { $0.0 < $1.0 }
            }

            await MainActor.run { self.isLoadingNeuralAudio = false }

            for (idx, data) in indexedResults {
                if Task.isCancelled { return (false, "Cancelled") }
                let turn = turns[idx]
                await MainActor.run { self.activeSpeakerName = turn.speaker }
                try await playAudioDataAndWait(data, playbackRate: playbackRate)
                if idx < turns.count - 1 && !Task.isCancelled {
                    let pauseSec = Self.naturalTurnPauseSeconds(
                        previousText: turn.text,
                        nextText: turns[idx + 1].text,
                        slow: slow
                    )
                    try await Task.sleep(nanoseconds: UInt64(pauseSec * 1_000_000_000))
                }
            }
            return (true, "\(cfg.provider.shortLabel) · Multi-Speaker Dialogue (\(bcp47))")
        } catch {
            if Task.isCancelled { return (false, "Cancelled") }
            let notice = "Neural dialogue unavailable (\(error.localizedDescription)) — fell back to on-device multi-speaker voice."
            let fullReconstructed = turns.map { "\($0.speaker): \($0.text)" }.joined(separator: "\n")
            let gen = currentSpeechGeneration()
            await MainActor.run {
                self.lastVoiceNotice = notice
                self.dispatchSystemSpeech(text: fullReconstructed, bcp47: bcp47, slow: slow, cfg: cfg, generation: gen)
            }
            return (false, notice)
        }
    }

    private func fetchNeuralAudioData(
        text: String,
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings,
        voiceOverride: String?,
        instructionsOverride: String?,
        previousText: String? = nil,
        nextText: String? = nil,
        geminiDialogue: (turns: [DialogueTurn], secondaryVoice: String)? = nil
    ) async throws -> Data {
        let effectiveVoice = voiceOverride ?? (cfg.neuralVoice.isEmpty ? cfg.provider.defaultVoice : cfg.neuralVoice)
        let secKey = geminiDialogue?.secondaryVoice ?? ""
        let cacheKey = "\(cfg.provider.rawValue)|\(cfg.model)|\(effectiveVoice)|\(secKey)|\(bcp47)|\(cfg.speakingStyle.rawValue)|\(cfg.rateMultiplier)|\(slow)|\(instructionsOverride ?? "")|\(previousText ?? "")|\(nextText ?? "")|\(text)"
        if let cached = neuralCache[cacheKey] {
            return cached
        }
        if let diskHit = readDiskCache(forKey: cacheKey) {
            storeInMemoryCache(key: cacheKey, data: diskHit)
            return diskHit
        }

        let apiKey = effectiveAPIKey(for: cfg)
        let speed = max(0.65, min(1.3, (slow ? 0.80 : 0.98) * cfg.rateMultiplier))
        var request: URLRequest

        switch cfg.provider {
        case .gemini:
            guard let url = Self.resolveGeminiTTSEndpoint(cfg.endpoint, model: cfg.model) else {
                throw URLError(.badURL)
            }
            request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue(apiKey, forHTTPHeaderField: "x-goog-api-key")
            let body = Self.buildGeminiTTSRequestBody(
                text: text,
                accentCode: bcp47,
                style: cfg.speakingStyle,
                slow: slow,
                voice: effectiveVoice,
                dialogueTurns: geminiDialogue?.turns,
                secondaryVoice: geminiDialogue?.secondaryVoice
            )
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

        case .elevenlabs:
            let base = cfg.endpoint.trimmingCharacters(in: CharacterSet(charactersIn: "/"))
            let voiceId = effectiveVoice.isEmpty ? Self.elevenLabsNeuralVoices[0].id : effectiveVoice
            let urlStr = base.contains("/text-to-speech/") ? base : "\(base)/\(voiceId)"
            guard let url = URL(string: urlStr) else { throw URLError(.badURL) }
            request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            request.setValue("audio/mpeg", forHTTPHeaderField: "Accept")
            request.setValue(apiKey, forHTTPHeaderField: "xi-api-key")
            let body = Self.buildElevenLabsRequestBody(
                text: text,
                model: cfg.model.isEmpty ? "eleven_multilingual_v2" : cfg.model,
                style: cfg.speakingStyle,
                speed: speed,
                accentCode: bcp47,
                previousText: previousText,
                nextText: nextText
            )
            request.httpBody = try JSONSerialization.data(withJSONObject: body)

        case .openai, .localOpenAI, .system:
            guard let url = URL(string: cfg.endpoint) else { throw URLError(.badURL) }
            request = URLRequest(url: url)
            request.httpMethod = "POST"
            request.setValue("application/json", forHTTPHeaderField: "Content-Type")
            if !apiKey.isEmpty {
                request.setValue("Bearer \(apiKey)", forHTTPHeaderField: "Authorization")
            }
            let model = cfg.model.isEmpty ? cfg.provider.defaultModel : cfg.model
            var body: [String: Any] = [
                "model": model,
                "input": text,
                "voice": effectiveVoice,
                "response_format": "mp3",
                "speed": speed
            ]
            if cfg.provider == .openai && model.lowercased().contains("gpt-4o-mini-tts") {
                body["instructions"] = instructionsOverride ?? Self.buildNeuralInstructions(
                    accentCode: bcp47,
                    style: cfg.speakingStyle,
                    slow: slow
                )
            }
            request.httpBody = try JSONSerialization.data(withJSONObject: body)
        }

        request.timeoutInterval = 30
        let (rawData, response) = try await URLSession.shared.data(for: request)
        guard let http = response as? HTTPURLResponse, (200...299).contains(http.statusCode), !rawData.isEmpty else {
            let code = (response as? HTTPURLResponse)?.statusCode ?? 0
            throw NSError(domain: "LinguaVerveTTS", code: code, userInfo: [NSLocalizedDescriptionKey: "HTTP \(code)"])
        }

        let finalAudioData: Data
        if cfg.provider == .gemini {
            finalAudioData = try Self.extractGeminiAudioData(from: rawData)
        } else {
            finalAudioData = rawData
        }

        storeInCache(key: cacheKey, data: finalAudioData)
        return finalAudioData
    }

    public static func extractGeminiAudioData(from responseData: Data) throws -> Data {
        guard let json = try JSONSerialization.jsonObject(with: responseData) as? [String: Any],
              let candidates = json["candidates"] as? [[String: Any]],
              let content = candidates.first?["content"] as? [String: Any],
              let parts = content["parts"] as? [[String: Any]] else {
            throw NSError(domain: "LinguaVerveTTS", code: -1, userInfo: [NSLocalizedDescriptionKey: "Invalid Gemini TTS JSON response"])
        }
        for part in parts {
            if let inlineData = part["inlineData"] as? [String: Any],
               let b64 = inlineData["data"] as? String,
               let decoded = Data(base64Encoded: b64, options: .ignoreUnknownCharacters) {
                let mime = (inlineData["mimeType"] as? String ?? "audio/L16;codec=pcm;rate=24000").lowercased()
                if mime.contains("pcm") || mime.contains("l16") {
                    let rate = parseSampleRate(from: mime, fallback: 24000)
                    return wrapPCM16AsWAV(decoded, sampleRate: rate, channels: 1)
                }
                return decoded
            }
        }
        throw NSError(domain: "LinguaVerveTTS", code: -2, userInfo: [NSLocalizedDescriptionKey: "Missing audio payload in Gemini response"])
    }

    private func fetchAndPlaySingleNeuralSegment(
        text: String,
        bcp47: String,
        slow: Bool,
        cfg: VoiceSettings,
        voiceOverride: String?,
        instructionsOverride: String?,
        speakerLabel: String?,
        fallbackFullText: String
    ) async -> (ok: Bool, summary: String) {
        await MainActor.run {
            self.isLoadingNeuralAudio = true
            self.lastVoiceNotice = nil
            self.activeSpeakerName = speakerLabel
        }

        defer {
            Task { @MainActor in
                self.isLoadingNeuralAudio = false
            }
        }

        do {
            let data = try await fetchNeuralAudioData(
                text: text,
                bcp47: bcp47,
                slow: slow,
                cfg: cfg,
                voiceOverride: voiceOverride,
                instructionsOverride: instructionsOverride
            )
            if Task.isCancelled { return (false, "Cancelled") }
            let playbackRate = resolvePlaybackRate(for: cfg, slow: slow)
            try await playAudioDataAndWait(data, playbackRate: playbackRate)
            return (true, "\(cfg.provider.shortLabel) · \(voiceOverride ?? cfg.neuralVoice) (\(bcp47))")
        } catch {
            if Task.isCancelled { return (false, "Cancelled") }
            let notice = "Neural TTS unavailable (\(error.localizedDescription)) — fell back to on-device Siri/Neural voice."
            let gen = currentSpeechGeneration()
            await MainActor.run {
                self.lastVoiceNotice = notice
                self.dispatchSystemSpeech(text: fallbackFullText, bcp47: bcp47, slow: slow, cfg: cfg, generation: gen)
            }
            return (false, notice)
        }
    }

    // MARK: - Persistent SHA-256 Disk & Memory Audio Cache

    private static func sha256Hex(_ input: String) -> String {
        let digest = SHA256.hash(data: Data(input.utf8))
        return digest.map { String(format: "%02x", $0) }.joined()
    }

    private func diskCacheFileURL(forKey key: String) -> URL? {
        cacheDirectory?.appendingPathComponent("\(Self.sha256Hex(key)).audio")
    }

    private func readDiskCache(forKey key: String) -> Data? {
        guard let fileURL = diskCacheFileURL(forKey: key),
              let data = try? Data(contentsOf: fileURL),
              !data.isEmpty else {
            return nil
        }
        return data
    }

    private func writeDiskCache(key: String, data: Data) {
        guard let dir = cacheDirectory, let fileURL = diskCacheFileURL(forKey: key) else { return }
        try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        try? data.write(to: fileURL, options: .atomic)
        evictDiskCacheIfNeeded(in: dir)
    }

    private func evictDiskCacheIfNeeded(in dir: URL, maxFiles: Int = 150, maxBytes: Int64 = 50 * 1024 * 1024) {
        guard let urls = try? FileManager.default.contentsOfDirectory(
            at: dir,
            includingPropertiesForKeys: [.contentModificationDateKey, .fileSizeKey],
            options: [.skipsHiddenFiles]
        ) else { return }

        var entries: [(url: URL, date: Date, size: Int64)] = []
        var totalSize: Int64 = 0
        for url in urls where url.pathExtension == "audio" {
            let vals = try? url.resourceValues(forKeys: [.contentModificationDateKey, .fileSizeKey])
            let size = Int64(vals?.fileSize ?? 0)
            let date = vals?.contentModificationDate ?? .distantPast
            totalSize += size
            entries.append((url: url, date: date, size: size))
        }

        guard entries.count > maxFiles || totalSize > maxBytes else { return }
        entries.sort { $0.date < $1.date }
        var remainingCount = entries.count
        var remainingBytes = totalSize
        for entry in entries {
            if remainingCount <= maxFiles && remainingBytes <= maxBytes { break }
            try? FileManager.default.removeItem(at: entry.url)
            remainingCount -= 1
            remainingBytes -= entry.size
        }
    }

    private func storeInMemoryCache(key: String, data: Data) {
        if neuralCache[key] == nil {
            neuralCacheOrder.append(key)
            if neuralCacheOrder.count > 40 {
                let oldest = neuralCacheOrder.removeFirst()
                neuralCache.removeValue(forKey: oldest)
            }
        }
        neuralCache[key] = data
    }

    public func storeInCache(key: String, data: Data) {
        storeInMemoryCache(key: key, data: data)
        writeDiskCache(key: key, data: data)
    }

    public func loadFromCache(key: String) -> Data? {
        if let mem = neuralCache[key] { return mem }
        if let disk = readDiskCache(forKey: key) {
            storeInMemoryCache(key: key, data: disk)
            return disk
        }
        return nil
    }

    public func clearAudioCache() {
        neuralCache.removeAll()
        neuralCacheOrder.removeAll()
        if let dir = cacheDirectory {
            try? FileManager.default.removeItem(at: dir)
            try? FileManager.default.createDirectory(at: dir, withIntermediateDirectories: true)
        }
    }

    public func audioCacheStats() -> (fileCount: Int, totalBytes: Int64) {
        guard let dir = cacheDirectory,
              let urls = try? FileManager.default.contentsOfDirectory(
                  at: dir,
                  includingPropertiesForKeys: [.fileSizeKey],
                  options: [.skipsHiddenFiles]
              ) else {
            return (0, 0)
        }
        var count = 0
        var bytes: Int64 = 0
        for url in urls where url.pathExtension == "audio" {
            count += 1
            let vals = try? url.resourceValues(forKeys: [.fileSizeKey])
            bytes += Int64(vals?.fileSize ?? 0)
        }
        return (count, bytes)
    }

    private func playStudioFile(url: URL, playbackRate: Float, generation: UInt64) async {
        do {
            let player = try await MainActor.run { () -> AVAudioPlayer in
                #if os(iOS)
                let session = AVAudioSession.sharedInstance()
                try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
                try? session.setActive(true)
                #endif
                self.audioPlayer?.stop()
                self.playbackDelegate.resumeOnce()
                let p = try AVAudioPlayer(contentsOf: url)
                p.enableRate = true
                p.rate = max(0.75, min(1.25, playbackRate))
                p.numberOfLoops = self.isLooping ? -1 : 0
                p.delegate = self.playbackDelegate
                p.prepareToPlay()
                self.playbackDuration = p.duration
                self.playbackProgress = 0
                self.isPaused = false
                p.play()
                self.audioPlayer = p
                self.startProgressTimer(generation: generation)
                return p
            }
            await playbackDelegate.waitForFinish(player: player)
            await MainActor.run {
                guard self.currentSpeechGeneration() == generation else { return }
                self.progressTimer?.invalidate()
                self.progressTimer = nil
                self.playbackProgress = 0
                self.playbackDuration = 0
                self.isPaused = false
                self.currentlySpeakingText = nil
                self.activeSpeakerName = nil
            }
        } catch {
            await MainActor.run {
                guard self.currentSpeechGeneration() == generation else { return }
                self.lastVoiceNotice = "Studio MP3 playback failed (\(error.localizedDescription))."
                self.activePlaybackSource = .systemVoice
            }
        }
    }

    @MainActor
    private func startProgressTimer(generation: UInt64) {
        progressTimer?.invalidate()
        guard let activePlayer = audioPlayer else { return }
        nonisolated(unsafe) let trackedPlayer = activePlayer
        progressTimer = Timer.scheduledTimer(withTimeInterval: 0.1, repeats: true) { [weak self] _ in
            let duration = trackedPlayer.duration
            let current = trackedPlayer.currentTime
            guard duration > 0 else { return }
            Task { @MainActor [weak self] in
                guard let self, self.currentSpeechGeneration() == generation else { return }
                self.playbackDuration = duration
                self.playbackProgress = min(1.0, max(0.0, current / duration))
            }
        }
    }

    private func playAudioDataAndWait(_ data: Data, playbackRate: Float = 1.0) async throws {
        let gen = currentSpeechGeneration()
        let player = try await MainActor.run { () -> AVAudioPlayer in
            #if os(iOS)
            let session = AVAudioSession.sharedInstance()
            try? session.setCategory(.playback, mode: .spokenAudio, options: [.duckOthers])
            try? session.setActive(true)
            #endif

            self.audioPlayer?.stop()
            self.playbackDelegate.resumeOnce()
            let p = try AVAudioPlayer(data: data)
            if abs(playbackRate - 1.0) > 0.01 {
                p.enableRate = true
                p.rate = max(0.75, min(1.25, playbackRate))
            }
            p.numberOfLoops = self.isLooping ? -1 : 0
            p.delegate = self.playbackDelegate
            p.prepareToPlay()
            self.playbackDuration = p.duration
            self.playbackProgress = 0
            self.isPaused = false
            p.play()
            self.audioPlayer = p
            self.startProgressTimer(generation: gen)
            return p
        }
        await playbackDelegate.waitForFinish(player: player)
        await MainActor.run {
            guard self.currentSpeechGeneration() == gen else { return }
            self.progressTimer?.invalidate()
            self.progressTimer = nil
            self.playbackProgress = 0
            self.playbackDuration = 0
            self.isPaused = false
        }
    }
}
