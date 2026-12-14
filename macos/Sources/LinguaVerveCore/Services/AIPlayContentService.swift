import Foundation

public enum AIPlayContentError: LocalizedError, Sendable {
    case aiNotConfigured
    case unsupportedLessonKind
    case generationFailed(String)

    public var errorDescription: String? {
        switch self {
        case .aiNotConfigured:
            return "Connect an AI provider (Apple Intelligence, Ollama, LM Studio, OpenAI, Gemini, or OpenRouter) to generate AI Play rounds."
        case .unsupportedLessonKind:
            return "AI remix is not applicable for this node type."
        case .generationFailed(let detail):
            return detail
        }
    }
}

// MARK: - CEFR Difficulty Profiles & Quality Validation Gates

public struct CEFRDifficultyProfile: Sendable {
    public let level: CEFRLevel
    public let targetTokenRange: ClosedRange<Int>
    public let hardTokenRange: ClosedRange<Int>
    public let allowedGrammar: String
    public let forbiddenGrammar: String

    public static func profile(for level: CEFRLevel) -> CEFRDifficultyProfile {
        switch level {
        case .A1:
            return CEFRDifficultyProfile(
                level: .A1,
                targetTokenRange: 4...7,
                hardTokenRange: 3...10,
                allowedGrammar: "Simple present tense, basic pronouns, concrete everyday nouns, short statements and simple W-questions.",
                forbiddenGrammar: "Subordinate clauses (obwohl/damit/although), idioms, figurative slang, cheeky twists, passive voice, subjunctive, or abstract B2+ vocabulary."
            )
        case .A2:
            return CEFRDifficultyProfile(
                level: .A2,
                targetTokenRange: 5...9,
                hardTokenRange: 4...12,
                allowedGrammar: "Present and simple past/perfect, basic modals, simple 'weil'/'because'/'parce que' clauses, daily routines.",
                forbiddenGrammar: "Literary or academic register, complex nested clauses, obscure idioms, or C1 nominalizations."
            )
        case .B1:
            return CEFRDifficultyProfile(
                level: .B1,
                targetTokenRange: 6...11,
                hardTokenRange: 4...12,
                allowedGrammar: "Connected clauses, polite requests, modals, opinions, practical work and city-life vocabulary.",
                forbiddenGrammar: "Archaic or C2 literary syntax and dense academic nominalization."
            )
        case .B2:
            return CEFRDifficultyProfile(
                level: .B2,
                targetTokenRange: 7...13,
                hardTokenRange: 5...14,
                allowedGrammar: "Nuanced connectors, passive or subjunctive/conditional, precise collocations, workplace and social discourse.",
                forbiddenGrammar: "Overly trivial 3-word A1 greetings."
            )
        case .C1:
            return CEFRDifficultyProfile(
                level: .C1,
                targetTokenRange: 8...15,
                hardTokenRange: 5...16,
                allowedGrammar: "Professional and academic discourse, nominalization, idiomatic precision, formal register.",
                forbiddenGrammar: "Basic A1/A2 textbook filler."
            )
        case .C2:
            return CEFRDifficultyProfile(
                level: .C2,
                targetTokenRange: 9...16,
                hardTokenRange: 6...17,
                allowedGrammar: "Editorial and literary nuance, subtle pragmatic register, high-precision idioms.",
                forbiddenGrammar: "Generic beginner sentences."
            )
        }
    }

    public var promptRulesBlock: String {
        """
        STRICT CEFR \(level.rawValue) BOUNDARIES:
        - Sentence length: \(targetTokenRange.lowerBound)–\(targetTokenRange.upperBound) words/tiles (HARD ceiling: \(hardTokenRange.upperBound)).
        - Allowed: \(allowedGrammar)
        - FORBIDDEN: \(forbiddenGrammar)
        """
    }
}

public enum PlayContentQualityValidator {
    private static let metaPrefixes: [String] = [
        "write ", "create ", "make ", "translate ", "form ", "use ",
        "say ", "introduce ", "ask ", "compose ", "build ", "describe ",
        "explain ", "practice ", "rewrite ", "complete ", "fill in "
    ]

    private static let metaSubstrings: [String] = [
        "slot 2", "v2 rule", "cheeky", "twist!", "grammar rule",
        "using '", "using \"", "verb in position", "cefr ", "for the shopkeeper"
    ]

    /// Detects when an LLM accidentally wrote an exercise instruction instead of a direct English translation.
    public static func isMetaInstruction(_ text: String) -> Bool {
        let lower = text.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        guard !lower.isEmpty else { return true }
        if metaPrefixes.contains(where: { lower.hasPrefix($0) }) { return true }
        if metaSubstrings.contains(where: { lower.contains($0) }) { return true }
        return false
    }

    private static let templateEchoSubstrings: [String] = [
        "1 sentence", "english mission", "short title", "goal 1", "goal 2", "goal 3",
        "helpful phrase", "natural sentence", "short reply", "city · venue",
        "exact 1-sentence", "concise english", "wrong word", "your name here",
        "insert ", "placeholder", "example sentence"
    ]

    /// Detects unfilled bracketed placeholders (`[Name]`, `[Country]`, `<word>`, `{city}`)
    /// or verbatim echoed prompt schema descriptions (`"1 sentence English mission"`).
    public static func containsUnfilledPlaceholder(_ text: String) -> Bool {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return false }
        if trimmed.range(of: #"\[[^\]]{1,24}\]|<[^>]{1,24}>|\{[^\}]{1,24}\}"#, options: .regularExpression) != nil {
            return true
        }
        let lower = trimmed.lowercased()
        if lower == "..." || lower.contains("...") && lower.count <= 6 {
            return true
        }
        if templateEchoSubstrings.contains(where: { lower.contains($0) }) {
            return true
        }
        return false
    }

    /// Checks whether generated target text stays anchored to the active topic's vocabulary or phrases.
    public static func hasTopicOverlap(_ text: String, topic: PlayTopicUnit) -> Bool {
        let cleaned = text.lowercased()
        let isJapanese = LearningLanguage.normalize(topic.languageId) == "japanese"
        var anchors: Set<String> = []
        let sourceStrings =
            topic.guidebook.phrases.map(\.german)
            + topic.matchPairs.map(\.german)
            + topic.cloze.answers
            + topic.bossQuest.tacticChips
            + [topic.title, topic.guidebook.conceptHeading]

        for src in sourceStrings {
            let tokens = PlayTextTokenizer.tokenize(src, languageId: topic.languageId)
            for tok in tokens {
                let norm = tok.lowercased().trimmingCharacters(in: .punctuationCharacters)
                if isJapanese {
                    if norm.count >= 2 { anchors.insert(norm) }
                } else if norm.count >= 3 {
                    anchors.insert(norm)
                }
            }
        }
        guard !anchors.isEmpty else { return true }
        return anchors.contains(where: { cleaned.contains($0) })
    }

    /// Ensures Japanese generated sentences actually contain Hiragana, Katakana, or Kanji (rejecting romaji-only leaks).
    public static func hasValidScript(_ text: String, languageId: String) -> Bool {
        guard LearningLanguage.normalize(languageId) == "japanese" else { return true }
        return text.range(of: #"[\p{Hiragana}\p{Katakana}\p{Han}]"#, options: .regularExpression) != nil
    }

    /// Ensures distractors are clean single-word tiles (for Latin scripts), non-colliding with `targetTokens`, and topped up safely.
    public static func sanitizeDistractors(
        _ raw: [String],
        excluding targetTokens: [String],
        fallbackPool: [String],
        languageId: String
    ) -> [String] {
        let isJapanese = LearningLanguage.normalize(languageId) == "japanese"
        let tokenLower = Set(targetTokens.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) })
        var result: [String] = []
        var seen = Set<String>()

        func tryAppend(_ rawItem: String) {
            let cleaned = AIPlayContentService.cleanSpokenLine(rawItem)
            guard !cleaned.isEmpty, hasValidScript(cleaned, languageId: languageId) else { return }
            let candidate: String
            if isJapanese {
                candidate = cleaned
            } else {
                // Enforce single-word distractor tile on Latin scripts
                guard let firstWord = cleaned.split(whereSeparator: { $0.isWhitespace }).first.map(String.init),
                      !firstWord.isEmpty else { return }
                candidate = firstWord
            }
            let norm = candidate.lowercased().trimmingCharacters(in: .punctuationCharacters)
            guard !norm.isEmpty, !tokenLower.contains(norm), seen.insert(norm).inserted else { return }
            result.append(candidate)
        }

        for item in raw where result.count < 2 {
            tryAppend(item)
        }
        for item in fallbackPool where result.count < 2 {
            tryAppend(item)
        }
        return result
    }
}

/// Culturally authentic NPC persona injected into Boss Quest prompts so compact models
/// never output `[Name]` or `[Country]` placeholders.
public struct PlayNPCPersona: Sendable, Equatable {
    public let name: String
    public let city: String
    public let country: String
    public let greetingSample: String

    public var promptIdentity: String {
        "You are \(name) in \(city), \(country). Always use your real name (\(name)) and city (\(city)). NEVER output brackets like [Name], [Country], or [City]."
    }

    public static func persona(for languageId: String, variantIndex: Int = 0) -> PlayNPCPersona {
        let pool: [PlayNPCPersona]
        switch LearningLanguage.normalize(languageId) {
        case "german":
            pool = [
                PlayNPCPersona(name: "Frau Weber", city: "München", country: "Deutschland", greetingSample: "Guten Tag! Ich bin Frau Weber. Wie heißen Sie?"),
                PlayNPCPersona(name: "Lukas Meyer", city: "Wien", country: "Österreich", greetingSample: "Hallo! Ich bin Lukas aus Wien. Schön, Sie kennenzulernen!"),
                PlayNPCPersona(name: "Hannah Keller", city: "Zürich", country: "Schweiz", greetingSample: "Grüezi! Ich heiße Hannah Keller. Woher kommen Sie?")
            ]
        case "french":
            pool = [
                PlayNPCPersona(name: "Camille Laurent", city: "Lyon", country: "France", greetingSample: "Bonjour ! Je m'appelle Camille. Comment vous appelez-vous ?"),
                PlayNPCPersona(name: "Lucas Moreau", city: "Montréal", country: "Canada", greetingSample: "Bonjour ! Je suis Lucas de Montréal. Enchanté !"),
                PlayNPCPersona(name: "Inès Dubois", city: "Paris", country: "France", greetingSample: "Bonjour ! Je suis Inès. D'où venez-vous ?")
            ]
        case "japanese":
            pool = [
                PlayNPCPersona(name: "佐藤健司", city: "東京", country: "日本", greetingSample: "はじめまして、佐藤健司です。お名前は何ですか。"),
                PlayNPCPersona(name: "高橋美咲", city: "京都", country: "日本", greetingSample: "こんにちは、高橋美咲です。京都から来ました。"),
                PlayNPCPersona(name: "中村陽翔", city: "大阪", country: "日本", greetingSample: "はじめまして、中村です。よろしくお願いします。")
            ]
        default:
            pool = [
                PlayNPCPersona(name: "Oliver Bennett", city: "London", country: "the UK", greetingSample: "Hello! I'm Oliver Bennett from London. What's your name?"),
                PlayNPCPersona(name: "Clara Morales", city: "Seattle", country: "the US", greetingSample: "Hi there! I'm Clara from Seattle. Nice to meet you!"),
                PlayNPCPersona(name: "Liam O'Connor", city: "Dublin", country: "Ireland", greetingSample: "Hello! I'm Liam from Dublin. Where are you from?")
            ]
        }
        let idx = abs(variantIndex) % pool.count
        return pool[idx]
    }
}

public extension AIProviderConfig {
    /// Cloud frontier models and large local models (Ollama/LM Studio) support full creative multi-turn
    /// story and exercise authoring. Compact on-device Apple Intelligence (3B) stays focused on its
    /// superpower — live 1-sentence Boss Quest replies, micro-corrections, and single-phrase coaching —
    /// while `PlayVariationBank` serves 0ms curated multi-variations.
    var supportsLongFormRemix: Bool {
        isReady && provider != .appleFoundation
    }
}

/// Generates validated, CEFR-calibrated Play Path exercises, Live Boss Quest roleplay turns,
/// and Guidebook phrases using whichever AI provider is configured in `CurriculumStore`.
/// Every LLM output passes through deterministic structural validation and auto-repair.
public struct AIPlayContentService: Sendable {
    private let aiClient: AIClientService

    public init(aiClient: AIClientService = AIClientService()) {
        self.aiClient = aiClient
    }

    // MARK: - Pillar 1: AI Remix Round Generator

    public func generateRemixRound(
        config: AIProviderConfig,
        topic: PlayTopicUnit,
        kind: PlayLessonKind,
        subStep: Int = 2,
        vibe: PlayRemixVibe? = nil,
        customScenario: String? = nil,
        avoidTexts: [String] = []
    ) async throws -> PlayAIRemixRound {
        let effective = resolvedCreativeConfig(config, languageId: topic.languageId)
        guard effective.isReady else {
            throw AIPlayContentError.aiNotConfigured
        }
        guard kind != .bonusChest else {
            throw AIPlayContentError.unsupportedLessonKind
        }

        let clampedStep = min(3, max(2, subStep))

        // Option 1 + 3 Hybrid Split: on compact Apple Intelligence (3B), serve instant 0ms verified
        // variations from `PlayVariationBank` (bundled `play-variations.json` -> deterministic 288-topic
        // synthesizer) so Story dialogues, Cloze, Builder, and Boss scenarios are 100% coherent and
        // topic-locked. Apple Intelligence 3B remains live for Boss Quest replies & micro-corrections.
        if !effective.supportsLongFormRemix {
            return PlayVariationBank.shared.variationRound(
                for: topic,
                kind: kind,
                subStep: clampedStep,
                variantOffset: avoidTexts.count
            )
        }
        let tier: PlaySubLessonTier = clampedStep >= 3 ? .masteryChallenge : .guidedPractice
        let profile = CEFRDifficultyProfile.profile(for: topic.level)
        let allowedVibes = PlayRemixVibe.allowedVibes(for: topic.level)
        let resolvedVibe: PlayRemixVibe = {
            if let v = vibe, allowedVibes.contains(v) { return v }
            return PlayRemixVibe.defaultVibe(for: topic.level, subStep: clampedStep)
        }()

        let lang = LearningLanguage.from(topic.languageId)
        let modelLabel = "\(effective.provider.label) · \(effective.model)"
        let topicLock = Self.topicLockBlock(for: topic)
        let vibeText = Self.vibeNuanceBlock(vibe: resolvedVibe, customScenario: customScenario)
        let avoidClause = avoidTexts.isEmpty
            ? ""
            : "Do NOT repeat any of these previous examples: \(avoidTexts.prefix(5).joined(separator: " | "))."
        let vibeLabel = (customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false)
            ? customScenario!
            : "\(tier.badgeTitle) · \(resolvedVibe.label)"

        switch kind {
        case .audioCloze:
            let sampleDistractors = topic.cloze.options
                .filter { !topic.cloze.answers.contains($0) }
                .prefix(3)
                .map { "\"\(Self.jsonEscaped($0))\"" }
                .joined(separator: ",")
            guard let cloze: AudioClozeExercise = await requestValidatedJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) language curriculum designer.
                \(topicLock)
                \(profile.promptRulesBlock)
                \(tier.promptInstruction)
                Return ONLY valid raw JSON matching this concrete example's structure and keys (NEVER copy placeholder text or brackets):
                {"spokenText":"\(Self.jsonEscaped(topic.cloze.spokenGerman))","translation":"\(Self.jsonEscaped(topic.cloze.translation))","answers":[\(topic.cloze.answers.prefix(2).map { "\"\(Self.jsonEscaped($0))\"" }.joined(separator: ","))],"distractors":[\(sampleDistractors)]}
                Rules:
                - Write a NEW sentence strictly practicing "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
                - "translation" MUST be the direct 1-sentence English translation (never an instruction).
                - "answers" MUST be 1 or 2 exact words appearing verbatim in "spokenText".
                - Keep spokenText 100% pure natural \(lang.name) (no romaji, no English glosses, no brackets, no markdown).
                """,
                user: """
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh CEFR \(topic.level.rawValue) Audio Cloze exercise focused strictly on "\(topic.title)" as raw JSON.
                """,
                validate: { (raw: RawAudioCloze) -> (AudioClozeExercise?, String?) in
                    let trans = (raw.translation ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if PlayContentQualityValidator.isMetaInstruction(trans) || PlayContentQualityValidator.containsUnfilledPlaceholder(trans) {
                        return (nil, "Return ONLY the direct English translation of spokenText with zero placeholders or instructions.")
                    }
                    guard let built = Self.validateAndRepairAudioCloze(
                        spokenText: raw.spokenText ?? "",
                        translation: trans,
                        answers: raw.answers ?? [],
                        distractors: raw.distractors ?? [],
                        languageId: topic.languageId,
                        cefrLevel: topic.level
                    ) else {
                        return (nil, "Keep spokenText to \(profile.targetTokenRange.lowerBound)-\(profile.targetTokenRange.upperBound) natural \(lang.name) words matching CEFR \(topic.level.rawValue) with no placeholders.")
                    }
                    return (built, nil)
                }
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a CEFR \(topic.level.rawValue) Audio Cloze round from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .audioCloze,
                vibe: vibeLabel,
                modelLabel: modelLabel,
                cloze: cloze
            )

        case .sentenceBuilder:
            let fallbackDistractors = topic.builder.distractors + topic.matchPairs.map(\.german)
            guard let builder: SentenceBuilderExercise = await requestValidatedJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) language curriculum designer.
                \(topicLock)
                \(profile.promptRulesBlock)
                \(tier.promptInstruction)
                Return ONLY valid raw JSON matching this concrete example's structure and keys (NEVER copy placeholder text or brackets):
                {"targetSentence":"\(Self.jsonEscaped(topic.builder.spokenGerman))","englishTranslation":"\(Self.jsonEscaped(topic.builder.promptEnglish))","grammarTip":"\(Self.jsonEscaped(topic.builder.grammarTip))","distractors":[\(topic.builder.distractors.prefix(2).map { "\"\(Self.jsonEscaped($0))\"" }.joined(separator: ","))]}
                Rules:
                - Write targetSentence as ONE complete, natural, grammatically valid \(lang.name) sentence strictly practicing "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
                - englishTranslation MUST be the direct English meaning of targetSentence, NEVER a prompt or command.
                - Keep distractors to 2 single \(lang.name) words NOT in targetSentence.
                """,
                user: """
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh CEFR \(topic.level.rawValue) Sentence Builder round focused strictly on "\(topic.title)" as raw JSON.
                """,
                validate: { (raw: RawSentenceBuilder) -> (SentenceBuilderExercise?, String?) in
                    let translation = (raw.englishTranslation ?? raw.promptEnglish ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    if PlayContentQualityValidator.isMetaInstruction(translation) || PlayContentQualityValidator.containsUnfilledPlaceholder(translation) {
                        return (nil, "Return ONLY the direct 1-sentence English translation of targetSentence with zero placeholders or instructions.")
                    }
                    let sentence = raw.targetSentence ?? ""
                    let rawTokens = raw.targetTokens ?? []
                    guard let built = Self.validateAndRepairSentenceBuilder(
                        targetSentence: sentence.isEmpty ? nil : sentence,
                        promptEnglish: translation,
                        grammarTip: raw.grammarTip ?? "",
                        targetTokens: rawTokens,
                        distractors: raw.distractors ?? [],
                        fallbackDistractors: fallbackDistractors,
                        focusWordIndex: raw.focusWordIndex ?? 1,
                        wordGlosses: raw.wordGlosses ?? [:],
                        fallbackTip: topic.builder.grammarTip,
                        languageId: topic.languageId,
                        cefrLevel: topic.level
                    ) else {
                        return (nil, "Return ONE grammatical \(lang.name) targetSentence of \(profile.targetTokenRange.lowerBound)-\(profile.targetTokenRange.upperBound) words strictly matching CEFR \(topic.level.rawValue) with zero placeholders.")
                    }
                    return (built, nil)
                }
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a CEFR \(topic.level.rawValue) Sentence Builder round from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .sentenceBuilder,
                vibe: vibeLabel,
                modelLabel: modelLabel,
                builder: builder
            )

        case .vocabBlitz:
            let samplePairsJSON = topic.matchPairs.prefix(2)
                .map { "{\"target\":\"\(Self.jsonEscaped($0.german))\",\"english\":\"\(Self.jsonEscaped($0.english))\"}" }
                .joined(separator: ",")
            guard let pairs: [MatchBlitzPair] = await requestValidatedJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) vocabulary coach.
                \(topicLock)
                \(profile.promptRulesBlock)
                \(tier.promptInstruction)
                Return ONLY valid raw JSON matching this concrete structure (provide 6 unique pairs, NEVER use placeholders):
                {"pairs":[\(samplePairsJSON)]}
                Rules:
                - Provide exactly 6 unique CEFR \(topic.level.rawValue) pairs tightly aligned with "\(topic.title)".
                - Every "target" AND every "english" meaning MUST be distinct so there are zero ambiguous matches.
                """,
                user: """
                \(vibeText)
                \(avoidClause)
                Generate 6 fresh CEFR \(topic.level.rawValue) Vocabulary Blitz pairs focused strictly on "\(topic.title)" as raw JSON.
                """,
                validate: { (raw: RawVocabBlitz) -> ([MatchBlitzPair]?, String?) in
                    guard let built = Self.validateAndRepairVocabBlitz(
                        rawPairs: (raw.pairs ?? []).map { ($0.target ?? "", $0.english ?? "") },
                        idPrefix: "\(topic.id)-ai-\(Int(Date().timeIntervalSince1970))",
                        languageId: topic.languageId
                    ) else {
                        return (nil, "Return 6 distinct, valid \(lang.name)-English pairs for '\(topic.title)' with zero placeholders.")
                    }
                    return (built, nil)
                }
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate fresh CEFR \(topic.level.rawValue) Vocab Blitz pairs from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .vocabBlitz,
                vibe: vibeLabel,
                modelLabel: modelLabel,
                matchPairs: pairs
            )

        case .storyEpisode:
            let persona = PlayNPCPersona.persona(for: topic.languageId, variantIndex: avoidTexts.count)
            let samplePhrase = topic.guidebook.phrases.first
            let sampleLine = samplePhrase?.german ?? persona.greetingSample
            let sampleGloss = samplePhrase?.english ?? "Hello, nice to meet you."
            guard let story: StoryEpisodeExercise = await requestValidatedJSON(
                config: effective,
                system: """
                You are a creative \(lang.name) CEFR \(topic.level.rawValue) interactive dialogue writer.
                \(topicLock)
                \(profile.promptRulesBlock)
                \(tier.promptInstruction)
                Use concrete character names like \(persona.name) in \(persona.city) (NEVER output [Name] or [City]).
                Return ONLY valid raw JSON matching this concrete example:
                {"title":"\(Self.jsonEscaped(topic.story.title))","locationTag":"\(Self.jsonEscaped(persona.city))","steps":[{"speaker":"\(Self.jsonEscaped(persona.name))","line":"\(Self.jsonEscaped(sampleLine))","gloss":"\(Self.jsonEscaped(sampleGloss))"},{"choicePrompt":"Choose the natural reply:","options":[{"text":"\(Self.jsonEscaped(topic.guidebook.trapRight))","isCorrect":true,"feedback":"Natural CEFR \(topic.level.rawValue) phrasing."},{"text":"\(Self.jsonEscaped(topic.guidebook.trapWrong))","isCorrect":false,"feedback":"\(Self.jsonEscaped(topic.guidebook.trapReason))"}]},{"speaker":"\(Self.jsonEscaped(persona.name))","line":"\(Self.jsonEscaped(persona.greetingSample))","gloss":"Nice to meet you!"}]}
                Rules:
                - Include 3 to 5 steps with at least 1 interactive choice step (2-3 options, strictly ONE isCorrect:true).
                - Keep every line strictly focused on "\(topic.title)" at CEFR \(topic.level.rawValue).
                - Dialogue "line" and option "text" must be 100% pure spoken \(lang.name) with zero brackets or placeholders.
                """,
                user: """
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh CEFR \(topic.level.rawValue) interactive Story Episode focused strictly on "\(topic.title)" as raw JSON.
                """,
                validate: { (raw: RawStoryEpisode) -> (StoryEpisodeExercise?, String?) in
                    guard let built = Self.validateAndRepairStoryEpisode(
                        raw: raw,
                        idPrefix: "\(topic.id)-story-\(Int(Date().timeIntervalSince1970))",
                        languageId: topic.languageId
                    ) else {
                        return (nil, "Return 3-5 clean \(lang.name) dialogue steps with 1 interactive choice step and zero placeholders like [Name].")
                    }
                    return (built, nil)
                }
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh CEFR \(topic.level.rawValue) Story Episode from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .storyEpisode,
                vibe: vibeLabel,
                modelLabel: modelLabel,
                story: story
            )

        case .bossQuest:
            let persona = PlayNPCPersona.persona(for: topic.languageId, variantIndex: avoidTexts.count)

            // Model-Tier Smart Split: on compact Apple Intelligence (3B), preserve the topic's rock-solid
            // curated Boss Quest scenario & 3 topic-locked objectives so 100% of 3B capacity goes into
            // live in-character dialogue & micro-corrections, rotating only the native persona & opening line.
            if effective.provider == .appleFoundation {
                let rawOpening: RawBossOpening? = await requestJSON(
                    config: effective,
                    system: """
                    You are \(persona.name) in \(persona.city), \(persona.country).
                    \(persona.promptIdentity)
                    \(topicLock)
                    \(profile.promptRulesBlock)
                    Return ONLY raw JSON with one key:
                    {"openingLine":"\(Self.jsonEscaped(persona.greetingSample))"}
                    Write 1 short, warm CEFR \(topic.level.rawValue) \(lang.name) opening line as \(persona.name) inviting the learner to start "\(topic.bossQuest.title)".
                    """,
                    user: """
                    Scenario: \(topic.bossQuest.scenario)
                    \(avoidClause)
                    Return raw JSON only.
                    """
                )
                let candidateOpening = Self.cleanSpokenLine(rawOpening?.openingLine ?? "")
                let resolvedOpening: String = (
                    !candidateOpening.isEmpty
                    && !PlayContentQualityValidator.containsUnfilledPlaceholder(candidateOpening)
                    && PlayContentQualityValidator.hasValidScript(candidateOpening, languageId: topic.languageId)
                ) ? candidateOpening : topic.bossQuest.openingLine

                let stamp = Int(Date().timeIntervalSince1970)
                let curatedLockedQuest = BossQuestExercise(
                    title: "\(topic.bossQuest.title) · \(persona.name)",
                    scenario: topic.bossQuest.scenario,
                    openingLine: resolvedOpening,
                    objectives: topic.bossQuest.objectives.enumerated().map { idx, obj in
                        BossQuestObjective(
                            id: "\(topic.id)-boss-\(stamp)-obj\(idx + 1)",
                            label: obj.label,
                            keywords: obj.keywords
                        )
                    },
                    tacticChips: topic.bossQuest.tacticChips,
                    replies: topic.bossQuest.replies
                )
                return PlayAIRemixRound(
                    topicId: topic.id,
                    languageId: topic.languageId,
                    cefrLevel: topic.level,
                    subStep: clampedStep,
                    kind: .bossQuest,
                    vibe: "\(tier.badgeTitle) · \(persona.name)",
                    modelLabel: modelLabel,
                    bossQuest: curatedLockedQuest
                )
            }

            // Cloud & Large Local models: full topic-locked creative Boss Quest with concrete 1-shot & strict validation.
            let sampleObjectivesJSON = topic.bossQuest.objectives.prefix(3)
                .map { "\"\(Self.jsonEscaped($0.label))\"" }
                .joined(separator: ",")
            let sampleChipsJSON = topic.bossQuest.tacticChips.prefix(2)
                .map { "\"\(Self.jsonEscaped($0))\"" }
                .joined(separator: ",")
            let sampleRepliesJSON = topic.bossQuest.replies.prefix(2)
                .map { "\"\(Self.jsonEscaped($0))\"" }
                .joined(separator: ",")

            guard let quest: BossQuestExercise = await requestValidatedJSON(
                config: effective,
                system: """
                You are a \(lang.name) CEFR \(topic.level.rawValue) roleplay quest designer.
                \(topicLock)
                \(persona.promptIdentity)
                \(profile.promptRulesBlock)
                \(tier.promptInstruction)
                Return ONLY compact raw JSON matching this concrete example (NEVER copy template words or brackets like [Name]):
                {"title":"\(Self.jsonEscaped(topic.bossQuest.title))","scenario":"\(Self.jsonEscaped(topic.bossQuest.scenario))","openingLine":"\(Self.jsonEscaped(persona.greetingSample))","objectives":[\(sampleObjectivesJSON)],"tacticChips":[\(sampleChipsJSON)],"replies":[\(sampleRepliesJSON)]}
                Rules:
                - Stay 100% anchored to Topic "\(topic.title)" (\(topic.guidebook.conceptHeading)) at CEFR \(topic.level.rawValue).
                - Provide 3 distinct, concrete English objectives that directly practice this topic's phrases.
                - Keep openingLine, tacticChips, and replies pure \(lang.name) spoken by \(persona.name) in \(persona.city).
                """,
                user: """
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh topic-locked CEFR \(topic.level.rawValue) Boss Quest for "\(topic.title)" as raw JSON.
                """,
                validate: { (raw: RawBossQuest) -> (BossQuestExercise?, String?) in
                    guard let built = Self.validateAndRepairBossQuest(
                        raw: raw,
                        fallback: topic.bossQuest,
                        idPrefix: "\(topic.id)-boss-\(Int(Date().timeIntervalSince1970))",
                        languageId: topic.languageId
                    ) else {
                        return (nil, "Return concrete scenario, openingLine, and 3 objectives strictly about '\(topic.title)' with ZERO placeholders like [Name] or '1 sentence English mission'.")
                    }
                    return (built, nil)
                }
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh CEFR \(topic.level.rawValue) Boss Quest scenario from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                cefrLevel: topic.level,
                subStep: clampedStep,
                kind: .bossQuest,
                vibe: vibeLabel,
                modelLabel: modelLabel,
                bossQuest: quest
            )

        case .bonusChest:
            throw AIPlayContentError.unsupportedLessonKind
        }
    }

    // MARK: - 3-Card Interleaved AI Mix Workout Pack (Listen & Catch -> Spot the Trap -> Recall Sprint)

    /// Builds an instant 0ms curated offline 3-card workout pack from the topic's Guidebook & exercises.
    public static func buildOfflineMixPack(for topic: PlayTopicUnit) -> PlayAIMixWorkoutPack {
        let langName = LearningLanguage.from(topic.languageId).name
        let trap = SpotTheTrapExercise(
            prompt: "Which \(langName) sentence is natural and grammatically accurate?",
            naturalSentence: topic.guidebook.trapRight,
            trapSentence: topic.guidebook.trapWrong,
            explanation: topic.guidebook.trapReason
        )
        let quickPairs = Array(topic.matchPairs.prefix(3))
        return PlayAIMixWorkoutPack(
            topicId: topic.id,
            languageId: topic.languageId,
            cefrLevel: topic.level,
            modelLabel: "Curated Offline Core",
            isAIGenerated: false,
            cloze: topic.cloze,
            trap: trap,
            quickPairs: quickPairs
        )
    }

    /// Generates a CEFR-calibrated 3-Card Interleaved AI Mix Workout (Listen & Catch -> Spot the Trap -> 3-Pair Recall Sprint).
    /// Always returns a complete, valid 3-card pack by falling back per-card to curated topic content if offline or if a 3B model omits a card.
    public func generateAIMixPack(
        config: AIProviderConfig,
        topic: PlayTopicUnit,
        vibe: PlayRemixVibe? = nil,
        avoidTexts: [String] = []
    ) async -> PlayAIMixWorkoutPack {
        let curatedFallback = PlayVariationBank.shared.mixWorkoutPack(
            for: topic,
            subStep: 2,
            variantOffset: avoidTexts.count
        )
        let effective = resolvedCreativeConfig(config, languageId: topic.languageId)
        guard effective.supportsLongFormRemix else { return curatedFallback }
        let offline = curatedFallback

        let lang = LearningLanguage.from(topic.languageId)
        let profile = CEFRDifficultyProfile.profile(for: topic.level)
        let allowed = PlayRemixVibe.allowedVibes(for: topic.level)
        let resolvedVibe = (vibe != nil && allowed.contains(vibe!))
            ? vibe!
            : PlayRemixVibe.defaultVibe(for: topic.level, subStep: 2)
        let modelLabel = "\(effective.provider.label) · \(effective.model)"
        let topicLock = Self.topicLockBlock(for: topic)
        let vibeNuance = Self.vibeNuanceBlock(vibe: resolvedVibe, customScenario: nil)
        let avoidClause = avoidTexts.isEmpty
            ? ""
            : "Do NOT repeat: \(avoidTexts.prefix(4).joined(separator: " | "))."
        let sampleDistractors = topic.cloze.options
            .filter { !topic.cloze.answers.contains($0) }
            .prefix(2)
            .map { "\"\(Self.jsonEscaped($0))\"" }
            .joined(separator: ",")
        let samplePairs = topic.matchPairs.prefix(3)
            .map { "{\"target\":\"\(Self.jsonEscaped($0.german))\",\"english\":\"\(Self.jsonEscaped($0.english))\"}" }
            .joined(separator: ",")

        // Card 1 (Cloze) + Card 2 (Spot the Trap) + Card 3 (3 Quick Pairs) in one compact flat JSON call with concrete 1-shot & retry!
        let validatedPack: PlayAIMixWorkoutPack? = await requestValidatedJSON(
            config: effective,
            system: """
            You are an expert \(lang.name) CEFR \(topic.level.rawValue) language coach creating a 3-card interleaved workout.
            \(topicLock)
            \(profile.promptRulesBlock)
            Return ONLY compact raw JSON matching this concrete example (NEVER copy template descriptions or brackets like [Name]):
            {"clozeSpoken":"\(Self.jsonEscaped(topic.cloze.spokenGerman))","clozeTranslation":"\(Self.jsonEscaped(topic.cloze.translation))","clozeAnswer":"\(Self.jsonEscaped(topic.cloze.answers.first ?? ""))","clozeDistractors":[\(sampleDistractors)],"naturalSentence":"\(Self.jsonEscaped(topic.guidebook.trapRight))","trapSentence":"\(Self.jsonEscaped(topic.guidebook.trapWrong))","trapWhy":"\(Self.jsonEscaped(topic.guidebook.trapReason))","pairs":[\(samplePairs)]}
            Rules:
            - Generate FRESH sentences and pairs strictly practicing "\(topic.guidebook.conceptHeading)" for Topic "\(topic.title)" at CEFR \(topic.level.rawValue).
            - Provide 3 unique items in "pairs".
            - Never write instructions in clozeTranslation; write the direct English meaning.
            """,
            user: """
            \(vibeNuance)
            \(avoidClause)
            Return raw JSON only.
            """,
            validate: { (rawPack: RawAIMixPack) -> (PlayAIMixWorkoutPack?, String?) in
                var aiCardsCount = 0

                let cloze: AudioClozeExercise
                if let builtCloze = Self.validateAndRepairAudioCloze(
                    spokenText: rawPack.clozeSpoken ?? "",
                    translation: rawPack.clozeTranslation ?? "",
                    answers: [rawPack.clozeAnswer ?? ""].filter { !$0.isEmpty },
                    distractors: rawPack.clozeDistractors ?? [],
                    languageId: topic.languageId,
                    cefrLevel: topic.level
                ) {
                    cloze = builtCloze
                    aiCardsCount += 1
                } else {
                    cloze = offline.cloze
                }

                let trap: SpotTheTrapExercise
                if let builtTrap = Self.validateSpotTheTrap(
                    naturalSentence: rawPack.naturalSentence ?? "",
                    trapSentence: rawPack.trapSentence ?? "",
                    explanation: rawPack.trapWhy ?? "",
                    languageId: topic.languageId,
                    cefrLevel: topic.level
                ) {
                    trap = builtTrap
                    aiCardsCount += 1
                } else {
                    trap = offline.trap
                }

                let quickPairs: [MatchBlitzPair]
                if let builtPairs = Self.validateQuickRecallPairs(
                    rawPairs: (rawPack.pairs ?? []).map { ($0.target ?? "", $0.english ?? "") },
                    idPrefix: "\(topic.id)-mix-\(Int(Date().timeIntervalSince1970))",
                    languageId: topic.languageId
                ) {
                    quickPairs = builtPairs
                    aiCardsCount += 1
                } else {
                    quickPairs = offline.quickPairs
                }

                guard aiCardsCount > 0 else {
                    return (nil, "Return concrete CEFR \(topic.level.rawValue) \(lang.name) exercises focused on '\(topic.title)' with zero placeholders.")
                }

                let pack = PlayAIMixWorkoutPack(
                    topicId: topic.id,
                    languageId: topic.languageId,
                    cefrLevel: topic.level,
                    modelLabel: modelLabel,
                    isAIGenerated: true,
                    cloze: cloze,
                    trap: trap,
                    quickPairs: quickPairs
                )
                return (pack, nil)
            }
        )

        return validatedPack ?? offline
    }

    public static func validateSpotTheTrap(
        naturalSentence: String,
        trapSentence: String,
        explanation: String,
        languageId: String,
        cefrLevel: CEFRLevel? = nil
    ) -> SpotTheTrapExercise? {
        let natural = cleanSpokenLine(naturalSentence)
        let trap = cleanSpokenLine(trapSentence)
        let why = explanation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !natural.isEmpty,
              !trap.isEmpty,
              natural.lowercased() != trap.lowercased(),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(natural),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(trap),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(why),
              PlayContentQualityValidator.hasValidScript(natural, languageId: languageId),
              PlayContentQualityValidator.hasValidScript(trap, languageId: languageId) else {
            return nil
        }
        if let level = cefrLevel {
            let bounds = CEFRDifficultyProfile.profile(for: level).hardTokenRange
            let natCount = PlayTextTokenizer.tokenize(natural, languageId: languageId).count
            guard bounds.contains(natCount) else { return nil }
        }
        let langName = LearningLanguage.from(languageId).name
        return SpotTheTrapExercise(
            prompt: "Spot the natural \(langName) phrasing:",
            naturalSentence: natural,
            trapSentence: trap,
            explanation: why.isEmpty ? "Choose the sentence that follows natural \(langName) word order and grammar." : why
        )
    }

    public static func validateQuickRecallPairs(
        rawPairs: [(String, String)],
        idPrefix: String,
        languageId: String
    ) -> [MatchBlitzPair]? {
        var pairs: [MatchBlitzPair] = []
        var seenT = Set<String>()
        var seenE = Set<String>()
        for (rawT, rawE) in rawPairs where pairs.count < 3 {
            let t = cleanSpokenLine(rawT)
            let e = rawE.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !e.isEmpty,
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(t),
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(e),
                  PlayContentQualityValidator.hasValidScript(t, languageId: languageId),
                  seenT.insert(t.lowercased()).inserted,
                  seenE.insert(e.lowercased()).inserted else { continue }
            pairs.append(MatchBlitzPair(id: "\(idPrefix)-q\(pairs.count)", german: t, english: e))
        }
        return pairs.count == 3 ? pairs : nil
    }

    // MARK: - Pillar 2: Live AI Boss Quest Roleplay Turn Evaluator

    public func evaluateBossQuestTurn(
        config: AIProviderConfig,
        topic: PlayTopicUnit,
        quest: BossQuestExercise,
        history: [(isUser: Bool, text: String)],
        learnerMessage: String,
        alreadyMetObjectiveIds: Set<String>,
        fallbackTurnIndex: Int
    ) async -> BossQuestAITurnEvaluation {
        let deterministicHits = quest.objectives
            .filter { $0.isSatisfied(by: learnerMessage) }
            .map(\.id)

        let effective = config.resolved(for: topic.languageId)
        guard effective.isReady else {
            return makeFallbackBossTurn(
                quest: quest,
                fallbackTurnIndex: fallbackTurnIndex,
                deterministicHits: deterministicHits
            )
        }

        let lang = LearningLanguage.from(topic.languageId)
        let persona = PlayNPCPersona.persona(for: topic.languageId, variantIndex: abs(quest.title.hashValue))
        let nextRemaining = quest.objectives.first { !alreadyMetObjectiveIds.contains($0.id) }
        let objectivesDescription = quest.objectives.map { obj in
            let status = alreadyMetObjectiveIds.contains(obj.id) ? "ALREADY MET" : "REMAINING"
            return "- id=\"\(obj.id)\" [\(status)]: \(obj.label)"
        }.joined(separator: "\n")

        let steeringRule: String = {
            if let next = nextRemaining {
                return "In your 1–2 sentence reply, answer the learner naturally in character and gently invite them toward the NEXT remaining objective: \"\(next.label)\"."
            }
            return "All objectives are satisfied! Congratulate the learner warmly in character."
        }()

        let transcript = history.suffix(6).map { turn in
            "\(turn.isUser ? "Learner" : persona.name): \(turn.text)"
        }.joined(separator: "\n")

        let raw: RawBossTurn? = await requestJSON(
            config: effective,
            system: """
            You are \(persona.name) in \(persona.city), \(persona.country), an in-character native \(lang.name) roleplay partner for a CEFR \(topic.level.rawValue) Boss Quest.
            \(persona.promptIdentity)
            Evaluate the learner's latest message strictly against the REMAINING quest objectives and reply naturally in character.
            Return ONLY valid raw JSON matching this concrete example (NEVER output [Name], [Country], or placeholders):
            {"npcReply":"\(Self.jsonEscaped(persona.greetingSample))","npcReplyGloss":"Hello, I am \(Self.jsonEscaped(persona.name)). Nice to meet you!","satisfiedObjectiveIds":["\(quest.objectives.first?.id ?? "obj1")"],"microFeedback":"Clear polite phrasing!","correctedLearnerInput":""}
            Rules:
            - Mark an objective id satisfied ONLY if the learner's latest message genuinely fulfilled that specific goal. Do NOT mark unmet objectives as satisfied.
            - Only return objective ids from the provided list.
            - \(steeringRule)
            - Keep npcReply to 1–2 short, natural CEFR \(topic.level.rawValue) \(lang.name) sentences (NO role labels, NO brackets, NO markdown, NO English).
            """,
            user: """
            Topic: \(topic.title) (\(topic.guidebook.conceptHeading))
            Quest: \(quest.title)
            Scenario: \(quest.scenario)
            Objectives:
            \(objectivesDescription)

            Conversation so far:
            \(transcript)

            Learner's latest message:
            \(learnerMessage)
            """
        )

        guard let raw else {
            return makeFallbackBossTurn(
                quest: quest,
                fallbackTurnIndex: fallbackTurnIndex,
                deterministicHits: deterministicHits
            )
        }

        return Self.validateAndRepairBossTurn(
            raw: raw,
            quest: quest,
            learnerMessage: learnerMessage,
            deterministicHits: deterministicHits,
            alreadyMetObjectiveIds: alreadyMetObjectiveIds,
            languageId: topic.languageId,
            fallbackTurnIndex: fallbackTurnIndex
        )
    }

    // MARK: - Pillar 3: Guidebook AI Phrase Lab

    public func generateGuidebookPhrases(
        config: AIProviderConfig,
        topic: PlayTopicUnit,
        contextHint: String? = nil,
        avoidPhrases: [String] = []
    ) async throws -> [GuidebookPhrase] {
        let effective = resolvedCreativeConfig(config, languageId: topic.languageId)
        guard effective.isReady else {
            throw AIPlayContentError.aiNotConfigured
        }

        let lang = LearningLanguage.from(topic.languageId)
        let modelLabel = "\(effective.provider.label) · \(effective.model)"
        let topicLock = Self.topicLockBlock(for: topic)
        let hint = contextHint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let contextClause = hint.isEmpty
            ? "Use vivid everyday \(lang.name) situations that stay strictly within this topic."
            : "Light setting nuance requested by learner: \(hint) (keep strictly aligned with the topic)."
        let avoidClause = avoidPhrases.isEmpty
            ? ""
            : "Do NOT repeat: \(avoidPhrases.prefix(6).joined(separator: " | "))."
        let samplePhrase = topic.guidebook.phrases.first

        guard let raw: RawGuidebookPhrases = await requestJSON(
            config: effective,
            system: """
            You are an expert \(lang.name) CEFR \(topic.level.rawValue) coach.
            \(topicLock)
            Return ONLY valid raw JSON matching this concrete example (provide 3 distinct sentences, NEVER output placeholders or brackets):
            {"phrases":[{"target":"\(Self.jsonEscaped(samplePhrase?.german ?? topic.cloze.spokenGerman))","english":"\(Self.jsonEscaped(samplePhrase?.english ?? topic.cloze.translation))","grammarNote":"\(Self.jsonEscaped(samplePhrase?.grammarNote ?? topic.guidebook.conceptHeading))"}]}
            Rules:
            - Return exactly 3 distinct, natural sentences illustrating "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
            - Keep "target" pure spoken \(lang.name) suitable for native TTS (no markdown, no romaji, no brackets).
            """,
            user: """
            \(contextClause)
            \(avoidClause)
            Generate 3 fresh Guidebook phrases focused strictly on "\(topic.title)" as raw JSON.
            """
        ) else {
            throw AIPlayContentError.generationFailed("Could not generate fresh phrases from \(modelLabel). Please retry.")
        }

        let avoidSet = Set(avoidPhrases.map { $0.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) })
        var seen = avoidSet
        var out: [GuidebookPhrase] = []
        let stamp = Int(Date().timeIntervalSince1970)
        for item in (raw.phrases ?? []) {
            let target = Self.cleanSpokenLine(item.target ?? "")
            let english = (item.english ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            let note = (item.grammarNote ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
            guard !target.isEmpty,
                  !english.isEmpty,
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(target),
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(english),
                  !PlayContentQualityValidator.isMetaInstruction(english),
                  PlayContentQualityValidator.hasValidScript(target, languageId: topic.languageId),
                  seen.insert(target.lowercased()).inserted else { continue }
            out.append(
                GuidebookPhrase(
                    id: "\(topic.id)-ai-phrase-\(stamp)-\(out.count)",
                    german: target,
                    english: english,
                    grammarNote: (note.isEmpty || PlayContentQualityValidator.containsUnfilledPlaceholder(note))
                        ? topic.guidebook.conceptHeading
                        : note
                )
            )
            if out.count == 3 { break }
        }

        guard !out.isEmpty else {
            throw AIPlayContentError.generationFailed("AI returned no usable new phrases. Please retry.")
        }
        return out
    }

    // MARK: - Deterministic Validators & Auto-Repair (Public for TDD)

    public static func validateAndRepairAudioCloze(
        spokenText: String,
        translation: String,
        answers: [String],
        distractors: [String],
        languageId: String,
        cefrLevel: CEFRLevel? = nil
    ) -> AudioClozeExercise? {
        let cleanedSpoken = cleanSpokenLine(spokenText)
        let cleanedTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedSpoken.isEmpty,
              !cleanedTranslation.isEmpty,
              !PlayContentQualityValidator.isMetaInstruction(cleanedTranslation),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(cleanedSpoken),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(cleanedTranslation),
              PlayContentQualityValidator.hasValidScript(cleanedSpoken, languageId: languageId) else {
            return nil
        }

        let baseTokens = PlayTextTokenizer.tokenize(cleanedSpoken, languageId: languageId)
        if let level = cefrLevel {
            let bounds = CEFRDifficultyProfile.profile(for: level).hardTokenRange
            guard bounds.contains(baseTokens.count) else { return nil }
        } else {
            guard baseTokens.count >= 2 else { return nil }
        }

        // Locate answers in reading order inside baseTokens
        let cleanedAnswers = answers
            .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
            .filter { !$0.isEmpty }

        var blankIndices: [Int] = []
        var searchStart = 0
        for ans in cleanedAnswers where blankIndices.count < 3 {
            let ansNorm = ans.lowercased().trimmingCharacters(in: .punctuationCharacters)
            guard !ansNorm.isEmpty else { continue }
            if let foundIdx = (searchStart..<baseTokens.count).first(where: { idx in
                let tokNorm = baseTokens[idx].lowercased().trimmingCharacters(in: .punctuationCharacters)
                return tokNorm == ansNorm || (LearningLanguage.normalize(languageId) == "japanese" && baseTokens[idx].contains(ans))
            }) {
                blankIndices.append(foundIdx)
                searchStart = foundIdx + 1
            } else if let anyIdx = baseTokens.indices.first(where: { idx in
                !blankIndices.contains(idx) &&
                baseTokens[idx].lowercased().trimmingCharacters(in: .punctuationCharacters) == ansNorm
            }) {
                blankIndices.append(anyIdx)
            }
        }

        // Fallback repair: if LLM gave answers not matching verbatim, pick 1–2 content tokens deterministically
        if blankIndices.isEmpty {
            let content = baseTokens.indices.filter { baseTokens[$0].trimmingCharacters(in: .punctuationCharacters).count >= 2 }
            guard let first = content.first ?? baseTokens.indices.first else { return nil }
            blankIndices.append(first)
            if content.count >= 4 {
                let second = content[content.count - 2]
                if second != first { blankIndices.append(second) }
            }
        }

        blankIndices = Array(Set(blankIndices)).sorted()
        let blankSet = Set(blankIndices)
        let tokens: [String?] = baseTokens.enumerated().map { idx, tok in blankSet.contains(idx) ? nil : tok }
        let resolvedAnswers = blankIndices.map { baseTokens[$0] }

        var options = resolvedAnswers
        var seen = Set(resolvedAnswers.map { $0.lowercased() })
        for d in distractors where options.count < resolvedAnswers.count + 3 {
            let cleanD = d.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !cleanD.isEmpty, seen.insert(cleanD.lowercased()).inserted else { continue }
            options.append(cleanD)
        }
        guard options.count >= resolvedAnswers.count + 1 else { return nil }

        // Deterministic shuffle so answers are not trivially ordered
        var shuffled = options
        let seed = cleanedSpoken.count + resolvedAnswers.count * 7
        for i in stride(from: shuffled.count - 1, through: 1, by: -1) {
            let j = abs(seed * 31 + i * 13) % (i + 1)
            shuffled.swapAt(i, j)
        }

        return AudioClozeExercise(
            spokenGerman: cleanedSpoken,
            translation: cleanedTranslation,
            tokens: tokens,
            answers: resolvedAnswers,
            options: shuffled
        )
    }

    public static func validateAndRepairSentenceBuilder(
        targetSentence: String? = nil,
        promptEnglish: String,
        grammarTip: String,
        targetTokens: [String],
        distractors: [String],
        fallbackDistractors: [String] = [],
        focusWordIndex: Int,
        wordGlosses: [String: String],
        fallbackTip: String,
        languageId: String,
        cefrLevel: CEFRLevel? = nil
    ) -> SentenceBuilderExercise? {
        let cleanedPrompt = promptEnglish.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedPrompt.isEmpty,
              !PlayContentQualityValidator.isMetaInstruction(cleanedPrompt),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(cleanedPrompt) else { return nil }

        // Sentence-First deterministic tokenization guarantees single-word grammatical tiles (zero multi-word clumps)
        var tokens: [String]
        if let rawSentence = targetSentence, !cleanSpokenLine(rawSentence).isEmpty {
            let cleanedSentence = cleanSpokenLine(rawSentence)
            guard !PlayContentQualityValidator.containsUnfilledPlaceholder(cleanedSentence),
                  PlayContentQualityValidator.hasValidScript(cleanedSentence, languageId: languageId) else { return nil }
            tokens = PlayTextTokenizer.tokenize(cleanedSentence, languageId: languageId)
        } else {
            let cleanedRaw = targetTokens.map { cleanSpokenLine($0) }.filter { !$0.isEmpty }
            let joined = PlayTextTokenizer.join(cleanedRaw, languageId: languageId)
            guard !PlayContentQualityValidator.containsUnfilledPlaceholder(joined),
                  PlayContentQualityValidator.hasValidScript(joined, languageId: languageId) else { return nil }
            tokens = PlayTextTokenizer.tokenize(joined, languageId: languageId)
        }

        if let level = cefrLevel {
            let bounds = CEFRDifficultyProfile.profile(for: level).hardTokenRange
            guard bounds.contains(tokens.count) else { return nil }
        } else {
            guard tokens.count >= 3, tokens.count <= 12 else { return nil }
        }

        let cleanDistractors = PlayContentQualityValidator.sanitizeDistractors(
            distractors,
            excluding: tokens,
            fallbackPool: fallbackDistractors,
            languageId: languageId
        )

        let cleanTip = grammarTip.trimmingCharacters(in: .whitespacesAndNewlines)
        let spoken = PlayTextTokenizer.join(tokens, languageId: languageId)
        let clampedFocus = max(0, min(tokens.count - 1, focusWordIndex))

        var cleanGlosses: [String: String] = [:]
        for (k, v) in wordGlosses {
            let ck = k.trimmingCharacters(in: .whitespacesAndNewlines)
            let cv = v.trimmingCharacters(in: .whitespacesAndNewlines)
            if !ck.isEmpty && !cv.isEmpty {
                cleanGlosses[ck] = cv
            }
        }

        return SentenceBuilderExercise(
            promptEnglish: cleanedPrompt,
            grammarTip: cleanTip.isEmpty ? fallbackTip : cleanTip,
            targetTokens: tokens,
            distractors: cleanDistractors,
            spokenGerman: spoken,
            focusWordIndex: clampedFocus,
            wordGlosses: cleanGlosses
        )
    }

    public static func validateAndRepairVocabBlitz(
        rawPairs: [(String, String)],
        idPrefix: String,
        languageId: String = "german"
    ) -> [MatchBlitzPair]? {
        var pairs: [MatchBlitzPair] = []
        var seenTargets = Set<String>()
        var seenEnglish = Set<String>()

        for (rawT, rawE) in rawPairs where pairs.count < 7 {
            let t = cleanSpokenLine(rawT)
            let e = rawE.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !e.isEmpty,
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(t),
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(e),
                  PlayContentQualityValidator.hasValidScript(t, languageId: languageId) else { continue }
            guard seenTargets.insert(t.lowercased()).inserted,
                  seenEnglish.insert(e.lowercased()).inserted else { continue }
            pairs.append(MatchBlitzPair(id: "\(idPrefix)-p\(pairs.count)", german: t, english: e))
        }

        return pairs.count >= 5 ? pairs : nil
    }

    internal static func validateAndRepairStoryEpisode(
        raw: RawStoryEpisode,
        idPrefix: String,
        languageId: String = "german"
    ) -> StoryEpisodeExercise? {
        let title = (raw.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let loc = (raw.locationTag ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard !PlayContentQualityValidator.containsUnfilledPlaceholder(title),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(loc),
              let rawSteps = raw.steps, !rawSteps.isEmpty else { return nil }

        var steps: [StoryStep] = []
        var hasChoiceStep = false

        for (idx, item) in rawSteps.prefix(6).enumerated() {
            if let rawOpts = item.options, rawOpts.count >= 2 {
                var opts: [StoryChoiceOption] = []
                var seenTexts = Set<String>()
                for (oIdx, o) in rawOpts.prefix(3).enumerated() {
                    let text = cleanSpokenLine(o.text ?? "")
                    guard !text.isEmpty,
                          !PlayContentQualityValidator.containsUnfilledPlaceholder(text),
                          PlayContentQualityValidator.hasValidScript(text, languageId: languageId),
                          seenTexts.insert(text.lowercased()).inserted else { continue }
                    let fb = (o.feedback ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    let cleanFb = PlayContentQualityValidator.containsUnfilledPlaceholder(fb) ? "" : fb
                    opts.append(
                        StoryChoiceOption(
                            id: "\(idPrefix)-s\(idx)-o\(oIdx)",
                            text: text,
                            isCorrect: o.isCorrect ?? false,
                            feedback: cleanFb.isEmpty ? (o.isCorrect == true ? "Natural choice!" : "Try the more natural phrasing.") : cleanFb
                        )
                    )
                }
                guard opts.count >= 2 else { continue }
                // Enforce strictly ONE correct option
                let correctIndices = opts.indices.filter { opts[$0].isCorrect }
                let chosenCorrectIdx = correctIndices.first ?? 0
                let normalizedOpts = opts.enumerated().map { oIdx, opt in
                    StoryChoiceOption(
                        id: opt.id,
                        text: opt.text,
                        isCorrect: oIdx == chosenCorrectIdx,
                        feedback: opt.feedback
                    )
                }
                let prompt = (item.choicePrompt ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let cleanPrompt = PlayContentQualityValidator.containsUnfilledPlaceholder(prompt) ? "" : prompt
                steps.append(
                    StoryStep(
                        id: "\(idPrefix)-s\(steps.count)",
                        choicePrompt: cleanPrompt.isEmpty ? "Choose the most natural reply:" : cleanPrompt,
                        options: normalizedOpts
                    )
                )
                hasChoiceStep = true
            } else {
                let line = cleanSpokenLine(item.line ?? "")
                guard !line.isEmpty,
                      !PlayContentQualityValidator.containsUnfilledPlaceholder(line),
                      PlayContentQualityValidator.hasValidScript(line, languageId: languageId) else { continue }
                let rawSpeaker = (item.speaker ?? "Partner").trimmingCharacters(in: .whitespacesAndNewlines)
                let speaker = PlayContentQualityValidator.containsUnfilledPlaceholder(rawSpeaker) ? "Partner" : rawSpeaker
                let rawGloss = (item.gloss ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                let gloss = PlayContentQualityValidator.containsUnfilledPlaceholder(rawGloss) ? "" : rawGloss
                steps.append(
                    StoryStep(
                        id: "\(idPrefix)-s\(steps.count)",
                        speaker: speaker.isEmpty ? "Partner" : speaker,
                        isLearner: item.isLearner ?? false,
                        line: line,
                        gloss: gloss.isEmpty ? nil : gloss
                    )
                )
            }
        }

        guard steps.count >= 2, hasChoiceStep else { return nil }
        return StoryEpisodeExercise(
            title: title.isEmpty ? "AI Interactive Story" : title,
            locationTag: loc.isEmpty ? "Live Scene" : loc,
            steps: steps
        )
    }

    internal static func validateAndRepairBossQuest(
        raw: RawBossQuest,
        fallback: BossQuestExercise,
        idPrefix: String,
        languageId: String = "german"
    ) -> BossQuestExercise? {
        let title = (raw.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let scenario = (raw.scenario ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let opening = cleanSpokenLine(raw.openingLine ?? raw.opening ?? "")

        // Reject outputs that echo prompt template strings or bracketed placeholders (`[Name]`, `"1 sentence English mission"`)
        guard !PlayContentQualityValidator.containsUnfilledPlaceholder(title),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(scenario),
              !PlayContentQualityValidator.containsUnfilledPlaceholder(opening) else {
            return nil
        }
        guard !opening.isEmpty || !scenario.isEmpty else { return nil }
        if !opening.isEmpty && !PlayContentQualityValidator.hasValidScript(opening, languageId: languageId) {
            return nil
        }

        let resolvedOpening = opening.isEmpty ? fallback.openingLine : opening
        let resolvedScenario = scenario.isEmpty ? fallback.scenario : scenario

        var objectives: [BossQuestObjective] = (raw.objectives ?? []).prefix(3).enumerated().compactMap { idx, obj in
            let label = obj.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty,
                  !PlayContentQualityValidator.containsUnfilledPlaceholder(label) else { return nil }
            let kws = obj.keywords
                .map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }
                .filter { !$0.isEmpty && !PlayContentQualityValidator.containsUnfilledPlaceholder($0) }
            // Never copy unrelated fallback keywords onto AI-generated objectives (prevents false-positive keyword hits).
            return BossQuestObjective(
                id: "\(idPrefix)-obj\(idx + 1)",
                label: label,
                keywords: kws
            )
        }
        if objectives.count < 2 {
            objectives = fallback.objectives.enumerated().map { idx, fb in
                BossQuestObjective(id: "\(idPrefix)-obj\(idx + 1)", label: fb.label, keywords: fb.keywords)
            }
        }

        let chips = (raw.tacticChips ?? [])
            .map { cleanSpokenLine($0) }
            .filter {
                !$0.isEmpty
                && !PlayContentQualityValidator.containsUnfilledPlaceholder($0)
                && PlayContentQualityValidator.hasValidScript($0, languageId: languageId)
            }
        let replies = (raw.replies ?? [])
            .map { cleanSpokenLine($0) }
            .filter {
                !$0.isEmpty
                && !PlayContentQualityValidator.containsUnfilledPlaceholder($0)
                && PlayContentQualityValidator.hasValidScript($0, languageId: languageId)
            }

        return BossQuestExercise(
            title: title.isEmpty ? fallback.title : title,
            scenario: resolvedScenario,
            openingLine: resolvedOpening,
            objectives: objectives,
            tacticChips: chips.isEmpty ? fallback.tacticChips : Array(chips.prefix(4)),
            replies: replies.isEmpty ? fallback.replies : Array(replies.prefix(4))
        )
    }

    internal static func validateAndRepairBossTurn(
        raw: RawBossTurn,
        quest: BossQuestExercise,
        learnerMessage: String,
        deterministicHits: [String],
        alreadyMetObjectiveIds: Set<String> = [],
        languageId: String = "german",
        fallbackTurnIndex: Int
    ) -> BossQuestAITurnEvaluation {
        let cleanReply = cleanSpokenLine(raw.npcReply ?? "")
        let validObjectiveIds = Set(quest.objectives.map(\.id))
        let aiHits = (raw.satisfiedObjectiveIds ?? []).filter { validObjectiveIds.contains($0) }

        // Deterministic anti-sycophancy cap: prevent a short 3-4 word turn (e.g. "Bitte, wie heißen Sie?")
        // from instantaneously awarding all 3 objectives in 1 turn.
        let learnerTokens = PlayTextTokenizer.tokenize(learnerMessage, languageId: languageId)
        let maxNewObjectivesPerTurn: Int = {
            if learnerTokens.count < 5 { return 1 }
            if learnerTokens.count < 9 { return 2 }
            return 3
        }()

        let orderedQuestIds = quest.objectives.map(\.id)
        let deterministicSet = Set(deterministicHits.filter { validObjectiveIds.contains($0) })
        let aiSet = Set(aiHits)

        var newHits: [String] = []
        // 1. Prioritize deterministic keyword matches first
        for id in orderedQuestIds where !alreadyMetObjectiveIds.contains(id) && deterministicSet.contains(id) {
            if newHits.count < maxNewObjectivesPerTurn {
                newHits.append(id)
            }
        }
        // 2. Fill remaining budget with AI semantic hits
        for id in orderedQuestIds where !alreadyMetObjectiveIds.contains(id) && aiSet.contains(id) && !newHits.contains(id) {
            if newHits.count < maxNewObjectivesPerTurn {
                newHits.append(id)
            }
        }
        let retainedAlreadyMet = orderedQuestIds.filter { alreadyMetObjectiveIds.contains($0) && (deterministicSet.contains($0) || aiSet.contains($0)) }
        let mergedHits = Array(Set(newHits + retainedAlreadyMet)).sorted()

        let replyHasPlaceholder = PlayContentQualityValidator.containsUnfilledPlaceholder(cleanReply)
        let replyHasValidScript = PlayContentQualityValidator.hasValidScript(cleanReply, languageId: languageId)

        guard !cleanReply.isEmpty, !replyHasPlaceholder, replyHasValidScript else {
            return BossQuestAITurnEvaluation(
                npcReply: quest.replies.isEmpty
                    ? "OK!"
                    : quest.replies[min(fallbackTurnIndex, quest.replies.count - 1)],
                npcReplyGloss: nil,
                satisfiedObjectiveIds: mergedHits,
                microFeedback: nil,
                correctedLearnerInput: nil,
                usedFallback: true
            )
        }

        let rawGloss = raw.npcReplyGloss?.trimmingCharacters(in: .whitespacesAndNewlines)
        let gloss = (rawGloss.map { !PlayContentQualityValidator.containsUnfilledPlaceholder($0) } == true) ? rawGloss : nil
        let rawFeedback = raw.microFeedback?.trimmingCharacters(in: .whitespacesAndNewlines)
        let feedback = (rawFeedback.map { !PlayContentQualityValidator.containsUnfilledPlaceholder($0) } == true) ? rawFeedback : nil
        let rawCorrection = cleanSpokenLine(raw.correctedLearnerInput ?? "")
        let normalizedLearner = learnerMessage.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let meaningfulCorrection: String? = (
            !rawCorrection.isEmpty
            && rawCorrection.lowercased() != normalizedLearner
            && !PlayContentQualityValidator.containsUnfilledPlaceholder(rawCorrection)
            && PlayContentQualityValidator.hasValidScript(rawCorrection, languageId: languageId)
        ) ? rawCorrection : nil

        return BossQuestAITurnEvaluation(
            npcReply: cleanReply,
            npcReplyGloss: (gloss?.isEmpty == false) ? gloss : nil,
            satisfiedObjectiveIds: mergedHits,
            microFeedback: (feedback?.isEmpty == false) ? feedback : nil,
            correctedLearnerInput: meaningfulCorrection,
            usedFallback: false
        )
    }

    public static func cleanSpokenLine(_ text: String) -> String {
        var s = text.trimmingCharacters(in: .whitespacesAndNewlines)
        // Strip leading role prefixes like "NPC:", "Partner:", "**Speaker:**"
        s = s.replacingOccurrences(
            of: #"^\*{0,2}(?:NPC|Partner|Speaker|Examiner|Coach|Assistant)\s*[:：]\*{0,2}\s*"#,
            with: "",
            options: [.regularExpression, .caseInsensitive]
        )
        // Strip markdown emphasis and stage directions
        s = s.replacingOccurrences(of: #"\*{1,2}\([^)\n]{1,60}\)\*{1,2}"#, with: "", options: .regularExpression)
        s = s.replacingOccurrences(of: "**", with: "")
        s = s.replacingOccurrences(of: "__", with: "")
        s = s.replacingOccurrences(of: "`", with: "")
        return s.trimmingCharacters(in: .whitespacesAndNewlines)
    }

    // MARK: - Private Helpers & Wire Schemas

    private static func topicLockBlock(for topic: PlayTopicUnit) -> String {
        let keyPhrases = topic.guidebook.phrases.prefix(4)
            .map { "\($0.german) (\($0.english))" }
            .joined(separator: " | ")
        let vocab = topic.matchPairs.prefix(5).map(\.german).joined(separator: ", ")
        return """
        TOPIC LOCK (MANDATORY — NEVER DRIFT OFF THIS TOPIC):
        - Active Topic: "\(topic.title)" (\(topic.englishTitle))
        - Core Grammar/Skill: \(topic.guidebook.conceptHeading) — \(topic.guidebook.plainExplanation)
        - Target Phrases to Reuse/Vary: \(keyPhrases)
        - Core Topic Vocabulary: \(vocab)
        """
    }

    private static func vibeNuanceBlock(vibe: PlayRemixVibe, customScenario: String?) -> String {
        let custom = customScenario?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        if !custom.isEmpty {
            return "Light learner setting nuance: \(custom). Stay 100% focused on the Active Topic above."
        }
        return "Light tone/setting nuance (NEVER override the Active Topic): \(vibe.promptDirective)"
    }

    private static func jsonEscaped(_ text: String) -> String {
        text
            .replacingOccurrences(of: "\\", with: "\\\\")
            .replacingOccurrences(of: "\"", with: "\\\"")
            .replacingOccurrences(of: "\n", with: " ")
    }

    private func makeFallbackBossTurn(
        quest: BossQuestExercise,
        fallbackTurnIndex: Int,
        deterministicHits: [String]
    ) -> BossQuestAITurnEvaluation {
        let reply = quest.replies.isEmpty
            ? "Sehr gut!"
            : quest.replies[min(fallbackTurnIndex, quest.replies.count - 1)]
        return BossQuestAITurnEvaluation(
            npcReply: reply,
            npcReplyGloss: nil,
            satisfiedObjectiveIds: deterministicHits,
            microFeedback: nil,
            correctedLearnerInput: nil,
            usedFallback: true
        )
    }

    private func resolvedCreativeConfig(_ config: AIProviderConfig, languageId: String) -> AIProviderConfig {
        var effective = config.resolved(for: languageId)
        if effective.provider == .appleFoundation {
            effective.temperature = min(0.55, max(0.35, effective.temperature))
        } else {
            effective.temperature = max(0.65, min(0.92, effective.temperature))
        }
        return effective
    }

    private func requestValidatedJSON<Raw: Decodable, Validated>(
        config: AIProviderConfig,
        system: String,
        user: String,
        validate: (Raw) -> (Validated?, String?)
    ) async -> Validated? {
        var feedbackNote = ""
        for attempt in 0..<2 {
            let retryDirective = attempt == 1
                ? "\nIMPORTANT RETRY FIX: \(feedbackNote.isEmpty ? "Return ONLY raw valid JSON starting with { and ending with }. No markdown fences." : feedbackNote)"
                : ""
            do {
                let raw = try await aiClient.chat(
                    config: config,
                    messages: [
                        AIChatMessage(role: "system", content: system + retryDirective),
                        AIChatMessage(role: "user", content: user)
                    ]
                )
                if let decoded: Raw = AIExamGeneratorService.decodeJSONObject(from: raw) {
                    let (valid, reason) = validate(decoded)
                    if let valid { return valid }
                    feedbackNote = reason ?? "Output failed CEFR or schema validation."
                } else {
                    feedbackNote = "Return ONLY raw valid JSON starting with { and ending with }."
                }
            } catch {
                if attempt == 1 { return nil }
            }
        }
        return nil
    }

    private func requestJSON<T: Decodable>(
        config: AIProviderConfig,
        system: String,
        user: String
    ) async -> T? {
        for attempt in 0..<2 {
            let reminder = attempt == 1
                ? "\nIMPORTANT: Return ONLY raw valid JSON starting with { and ending with }. No markdown fences, no commentary."
                : ""
            do {
                let raw = try await aiClient.chat(
                    config: config,
                    messages: [
                        AIChatMessage(role: "system", content: system + reminder),
                        AIChatMessage(role: "user", content: user)
                    ]
                )
                if let decoded: T = AIExamGeneratorService.decodeJSONObject(from: raw) {
                    return decoded
                }
            } catch {
                if attempt == 1 { return nil }
            }
        }
        return nil
    }

    // MARK: - Raw LLM Decodables

    private struct RawAudioCloze: Decodable {
        let spokenText: String?
        let translation: String?
        let answers: [String]?
        let distractors: [String]?
    }

    private struct RawSentenceBuilder: Decodable {
        let targetSentence: String?
        let englishTranslation: String?
        let promptEnglish: String?
        let grammarTip: String?
        let targetTokens: [String]?
        let distractors: [String]?
        let focusWordIndex: Int?
        let wordGlosses: [String: String]?
    }

    private struct RawVocabPair: Decodable {
        let target: String?
        let english: String?
    }

    private struct RawVocabBlitz: Decodable {
        let pairs: [RawVocabPair]?
    }

    internal struct RawStoryOption: Decodable {
        let text: String?
        let isCorrect: Bool?
        let feedback: String?
    }

    internal struct RawStoryStep: Decodable {
        let speaker: String?
        let isLearner: Bool?
        let line: String?
        let gloss: String?
        let choicePrompt: String?
        let options: [RawStoryOption]?
    }

    internal struct RawStoryEpisode: Decodable {
        let title: String?
        let locationTag: String?
        let steps: [RawStoryStep]?
    }

    internal struct FlexibleBossObjective: Decodable {
        let label: String
        let keywords: [String]

        private enum CodingKeys: String, CodingKey {
            case label, title, text, keywords
        }

        init(from decoder: Decoder) throws {
            if let single = try? decoder.singleValueContainer(),
               let str = try? single.decode(String.self) {
                self.label = str
                self.keywords = []
                return
            }
            let c = try decoder.container(keyedBy: CodingKeys.self)
            self.label = (try? c.decodeIfPresent(String.self, forKey: .label))
                ?? (try? c.decodeIfPresent(String.self, forKey: .title))
                ?? (try? c.decodeIfPresent(String.self, forKey: .text))
                ?? ""
            self.keywords = (try? c.decodeIfPresent([String].self, forKey: .keywords)) ?? []
        }
    }

    internal struct RawBossOpening: Decodable {
        let openingLine: String?
    }

    internal struct RawBossQuest: Decodable {
        let title: String?
        let scenario: String?
        let openingLine: String?
        let opening: String?
        let objectives: [FlexibleBossObjective]?
        let tacticChips: [String]?
        let replies: [String]?
    }

    internal struct RawBossTurn: Decodable {
        let npcReply: String?
        let npcReplyGloss: String?
        let satisfiedObjectiveIds: [String]?
        let microFeedback: String?
        let correctedLearnerInput: String?
    }

    private struct RawGuidebookPhraseItem: Decodable {
        let target: String?
        let english: String?
        let grammarNote: String?
    }

    private struct RawGuidebookPhrases: Decodable {
        let phrases: [RawGuidebookPhraseItem]?
    }

    private struct RawAIMixPack: Decodable {
        let clozeSpoken: String?
        let clozeTranslation: String?
        let clozeAnswer: String?
        let clozeDistractors: [String]?
        let naturalSentence: String?
        let trapSentence: String?
        let trapWhy: String?
        let pairs: [RawVocabPair]?
    }
}
