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
        vibe: PlayRemixVibe = .surprise,
        customScenario: String? = nil,
        avoidTexts: [String] = []
    ) async throws -> PlayAIRemixRound {
        let effective = resolvedCreativeConfig(config, languageId: topic.languageId)
        guard effective.isReady else {
            throw AIPlayContentError.aiNotConfigured
        }

        let lang = LearningLanguage.from(topic.languageId)
        let modelLabel = "\(effective.provider.label) · \(effective.model)"
        let vibeText = {
            let custom = customScenario?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
            return custom.isEmpty ? vibe.promptDirective : "Custom scenario requested by learner: \(custom)."
        }()
        let avoidClause = avoidTexts.isEmpty
            ? ""
            : "Do NOT repeat any of these previous examples: \(avoidTexts.prefix(5).joined(separator: " | "))."

        switch kind {
        case .audioCloze:
            guard let raw: RawAudioCloze = await requestJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) language curriculum designer.
                Return ONLY valid JSON with keys:
                {"spokenText":"natural \(lang.name) sentence (6-13 words)","translation":"clear English translation","answers":["1 or 2 exact target words/phrases appearing verbatim in spokenText"],"distractors":["3 plausible \(lang.name) wrong options matching the same part of speech"]}
                Rules:
                - Strictly practice "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
                - Every item in "answers" MUST appear verbatim inside "spokenText".
                - Keep spokenText 100% pure natural \(lang.name) (no romaji, no English glosses, no markdown).
                """,
                user: """
                Topic: \(topic.title) (\(topic.englishTitle))
                Rule: \(topic.guidebook.plainExplanation)
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh Audio Cloze exercise as raw JSON.
                """
            ),
            let cloze = Self.validateAndRepairAudioCloze(
                spokenText: raw.spokenText ?? "",
                translation: raw.translation ?? "",
                answers: raw.answers ?? [],
                distractors: raw.distractors ?? [],
                languageId: topic.languageId
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh Audio Cloze round from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                kind: .audioCloze,
                vibe: customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customScenario! : vibe.label,
                modelLabel: modelLabel,
                cloze: cloze
            )

        case .sentenceBuilder:
            guard let raw: RawSentenceBuilder = await requestJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) language curriculum designer.
                Return ONLY valid JSON with keys:
                {"promptEnglish":"natural English prompt to translate","grammarTip":"1 concise grammar hint","targetTokens":["4 to 9 ordered \(lang.name) word/phrase tiles"],"distractors":["2 plausible wrong \(lang.name) tiles NOT in targetTokens"],"focusWordIndex":1,"wordGlosses":{"token":"short English gloss"}}
                Rules:
                - Strictly practice "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
                - For Japanese, split targetTokens into 4-8 natural phrase/particle chunks (e.g. ["私は","駅で","切符を","買いました。"]).
                - Keep all tiles pure \(lang.name), no markdown.
                """,
                user: """
                Topic: \(topic.title) (\(topic.englishTitle))
                Rule: \(topic.guidebook.plainExplanation)
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh Sentence Builder round as raw JSON.
                """
            ),
            let builder = Self.validateAndRepairSentenceBuilder(
                promptEnglish: raw.promptEnglish ?? "",
                grammarTip: raw.grammarTip ?? "",
                targetTokens: raw.targetTokens ?? [],
                distractors: raw.distractors ?? [],
                focusWordIndex: raw.focusWordIndex ?? 1,
                wordGlosses: raw.wordGlosses ?? [:],
                fallbackTip: topic.builder.grammarTip,
                languageId: topic.languageId
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh Sentence Builder round from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                kind: .sentenceBuilder,
                vibe: customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customScenario! : vibe.label,
                modelLabel: modelLabel,
                builder: builder
            )

        case .vocabBlitz:
            guard let raw: RawVocabBlitz = await requestJSON(
                config: effective,
                system: """
                You are an expert \(lang.name) CEFR \(topic.level.rawValue) vocabulary coach.
                Return ONLY valid JSON with key "pairs":
                {"pairs":[{"target":"\(lang.name) word or short expression","english":"distinct concise English meaning"}]}
                Rules:
                - Provide exactly 6 unique pairs tightly aligned with "\(topic.title)" at CEFR \(topic.level.rawValue).
                - Every "target" AND every "english" meaning MUST be distinct so there are zero ambiguous matches.
                """,
                user: """
                Topic: \(topic.title) (\(topic.englishTitle))
                Rule: \(topic.guidebook.conceptHeading)
                \(vibeText)
                \(avoidClause)
                Generate 6 fresh Vocabulary Blitz pairs as raw JSON.
                """
            ),
            let pairs = Self.validateAndRepairVocabBlitz(
                rawPairs: (raw.pairs ?? []).map { ($0.target ?? "", $0.english ?? "") },
                idPrefix: "\(topic.id)-ai-\(Int(Date().timeIntervalSince1970))"
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate fresh Vocab Blitz pairs from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                kind: .vocabBlitz,
                vibe: customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customScenario! : vibe.label,
                modelLabel: modelLabel,
                matchPairs: pairs
            )

        case .storyEpisode:
            guard let raw: RawStoryEpisode = await requestJSON(
                config: effective,
                system: """
                You are a creative \(lang.name) CEFR \(topic.level.rawValue) interactive dialogue writer.
                Return ONLY valid JSON:
                {"title":"short story title","locationTag":"City · Venue","steps":[{"speaker":"Name","line":"pure \(lang.name) dialogue","gloss":"English translation"},{"choicePrompt":"English situation cue for learner","options":[{"text":"natural \(lang.name) reply","isCorrect":true,"feedback":"why this works"},{"text":"grammar or register trap reply","isCorrect":false,"feedback":"why this misses the mark"}]},{"speaker":"Name","line":"pure \(lang.name) closing reply","gloss":"English translation"}]}
                Rules:
                - Include 3 to 5 steps with at least 1 interactive choice step (2-3 options, strictly ONE isCorrect:true).
                - Dialogue "line" and option "text" must be 100% pure spoken \(lang.name) (no stage directions or markdown).
                """,
                user: """
                Topic: \(topic.title) (\(topic.englishTitle))
                Grammar focus: \(topic.guidebook.conceptHeading) — \(topic.guidebook.plainExplanation)
                \(vibeText)
                \(avoidClause)
                Generate 1 fresh interactive Story Episode as raw JSON.
                """
            ),
            let story = Self.validateAndRepairStoryEpisode(
                raw: raw,
                idPrefix: "\(topic.id)-story-\(Int(Date().timeIntervalSince1970))"
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh Story Episode from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                kind: .storyEpisode,
                vibe: customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customScenario! : vibe.label,
                modelLabel: modelLabel,
                story: story
            )

        case .bossQuest:
            guard let raw: RawBossQuest = await requestJSON(
                config: effective,
                system: """
                You are a \(lang.name) CEFR \(topic.level.rawValue) roleplay quest designer.
                Return ONLY compact raw JSON (no markdown):
                {"title":"short title","scenario":"1 sentence English mission","openingLine":"1 natural \(lang.name) NPC greeting","objectives":["goal 1 in English","goal 2 in English","goal 3 in English"],"tacticChips":["helpful \(lang.name) phrase 1","helpful \(lang.name) phrase 2"],"replies":["short \(lang.name) reply 1","short \(lang.name) reply 2"]}
                Rules:
                - Practice "\(topic.guidebook.conceptHeading)".
                - Provide 3 short objectives as plain strings.
                - Keep openingLine, tacticChips, and replies pure \(lang.name).
                """,
                user: """
                Topic: \(topic.title) (\(topic.englishTitle))
                \(vibeText)
                \(avoidClause)
                Return raw JSON only.
                """
            ),
            let quest = Self.validateAndRepairBossQuest(
                raw: raw,
                fallback: topic.bossQuest,
                idPrefix: "\(topic.id)-boss-\(Int(Date().timeIntervalSince1970))"
            ) else {
                throw AIPlayContentError.generationFailed("Could not validate a fresh Boss Quest scenario from \(modelLabel). Please retry.")
            }

            return PlayAIRemixRound(
                topicId: topic.id,
                languageId: topic.languageId,
                kind: .bossQuest,
                vibe: customScenario?.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty == false ? customScenario! : vibe.label,
                modelLabel: modelLabel,
                bossQuest: quest
            )

        case .bonusChest:
            throw AIPlayContentError.unsupportedLessonKind
        }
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
        let objectivesDescription = quest.objectives.map { obj in
            let status = alreadyMetObjectiveIds.contains(obj.id) ? "ALREADY MET" : "REMAINING"
            return "- id=\"\(obj.id)\" [\(status)]: \(obj.label)"
        }.joined(separator: "\n")

        let transcript = history.suffix(6).map { turn in
            "\(turn.isUser ? "Learner" : "NPC"): \(turn.text)"
        }.joined(separator: "\n")

        let raw: RawBossTurn? = await requestJSON(
            config: effective,
            system: """
            You are an in-character native \(lang.name) roleplay partner for a CEFR \(topic.level.rawValue) Boss Quest.
            Evaluate the learner's latest message semantically against the quest objectives and reply naturally in character.
            Return ONLY valid JSON:
            {"npcReply":"1-3 natural pure \(lang.name) sentences responding to the learner (NO role labels, NO markdown, NO English)","npcReplyGloss":"concise English translation of npcReply","satisfiedObjectiveIds":["subset of valid objective ids satisfied by the learner's message"],"microFeedback":"1 short encouraging English coaching tip (or empty string if none needed)","correctedLearnerInput":"more natural \(lang.name) phrasing ONLY if the learner made a clear grammar/word-order error, else empty string"}
            Rules:
            - Evaluate objectives by MEANING, not rigid exact keywords — reward creative valid \(lang.name).
            - Only return objective ids from the provided list.
            - If all objectives are now met, congratulate them naturally in character!
            """,
            user: """
            Quest: \(quest.title)
            Scenario: \(quest.scenario)
            Topic Grammar: \(topic.guidebook.conceptHeading)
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
        let hint = contextHint?.trimmingCharacters(in: .whitespacesAndNewlines) ?? ""
        let contextClause = hint.isEmpty
            ? "Use vivid everyday \(lang.name) situations."
            : "Context requested by learner: \(hint)."
        let avoidClause = avoidPhrases.isEmpty
            ? ""
            : "Do NOT repeat: \(avoidPhrases.prefix(6).joined(separator: " | "))."

        guard let raw: RawGuidebookPhrases = await requestJSON(
            config: effective,
            system: """
            You are an expert \(lang.name) CEFR \(topic.level.rawValue) coach.
            Return ONLY valid JSON:
            {"phrases":[{"target":"natural pure \(lang.name) sentence","english":"clear English translation","grammarNote":"short 1-line note showing how the grammar rule works here"}]}
            Rules:
            - Return exactly 3 distinct, natural sentences illustrating "\(topic.guidebook.conceptHeading)" at CEFR \(topic.level.rawValue).
            - Keep "target" pure spoken \(lang.name) suitable for native TTS (no markdown, no romaji).
            """,
            user: """
            Topic: \(topic.title) (\(topic.englishTitle))
            Core Idea: \(topic.guidebook.plainExplanation)
            \(contextClause)
            \(avoidClause)
            Generate 3 fresh Guidebook phrases as raw JSON.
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
            guard !target.isEmpty, !english.isEmpty, seen.insert(target.lowercased()).inserted else { continue }
            out.append(
                GuidebookPhrase(
                    id: "\(topic.id)-ai-phrase-\(stamp)-\(out.count)",
                    german: target,
                    english: english,
                    grammarNote: note.isEmpty ? topic.guidebook.conceptHeading : note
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
        languageId: String
    ) -> AudioClozeExercise? {
        let cleanedSpoken = cleanSpokenLine(spokenText)
        let cleanedTranslation = translation.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedSpoken.isEmpty, !cleanedTranslation.isEmpty else { return nil }

        let baseTokens = PlayTextTokenizer.tokenize(cleanedSpoken, languageId: languageId)
        guard baseTokens.count >= 2 else { return nil }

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
        promptEnglish: String,
        grammarTip: String,
        targetTokens: [String],
        distractors: [String],
        focusWordIndex: Int,
        wordGlosses: [String: String],
        fallbackTip: String,
        languageId: String
    ) -> SentenceBuilderExercise? {
        let cleanedPrompt = promptEnglish.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !cleanedPrompt.isEmpty else { return nil }

        var tokens = targetTokens
            .map { cleanSpokenLine($0) }
            .filter { !$0.isEmpty }

        // Auto-chunk if LLM returned 1–2 long unsplit chunks (especially common in Japanese)
        if tokens.count < 3 {
            let joined = PlayTextTokenizer.join(tokens, languageId: languageId)
            tokens = PlayTextTokenizer.tokenize(joined, languageId: languageId)
        }
        guard tokens.count >= 3, tokens.count <= 12 else { return nil }

        let tokenLower = Set(tokens.map { $0.lowercased() })
        var cleanDistractors: [String] = []
        var seenDist = Set<String>()
        for d in distractors where cleanDistractors.count < 3 {
            let cleanD = cleanSpokenLine(d)
            let key = cleanD.lowercased()
            guard !cleanD.isEmpty, !tokenLower.contains(key), seenDist.insert(key).inserted else { continue }
            cleanDistractors.append(cleanD)
        }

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
        idPrefix: String
    ) -> [MatchBlitzPair]? {
        var pairs: [MatchBlitzPair] = []
        var seenTargets = Set<String>()
        var seenEnglish = Set<String>()

        for (rawT, rawE) in rawPairs where pairs.count < 7 {
            let t = cleanSpokenLine(rawT)
            let e = rawE.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !e.isEmpty else { continue }
            guard seenTargets.insert(t.lowercased()).inserted,
                  seenEnglish.insert(e.lowercased()).inserted else { continue }
            pairs.append(MatchBlitzPair(id: "\(idPrefix)-p\(pairs.count)", german: t, english: e))
        }

        return pairs.count >= 5 ? pairs : nil
    }

    internal static func validateAndRepairStoryEpisode(
        raw: RawStoryEpisode,
        idPrefix: String
    ) -> StoryEpisodeExercise? {
        let title = (raw.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let loc = (raw.locationTag ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        guard let rawSteps = raw.steps, !rawSteps.isEmpty else { return nil }

        var steps: [StoryStep] = []
        var hasChoiceStep = false

        for (idx, item) in rawSteps.prefix(6).enumerated() {
            if let rawOpts = item.options, rawOpts.count >= 2 {
                var opts: [StoryChoiceOption] = []
                var seenTexts = Set<String>()
                for (oIdx, o) in rawOpts.prefix(3).enumerated() {
                    let text = cleanSpokenLine(o.text ?? "")
                    guard !text.isEmpty, seenTexts.insert(text.lowercased()).inserted else { continue }
                    let fb = (o.feedback ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
                    opts.append(
                        StoryChoiceOption(
                            id: "\(idPrefix)-s\(idx)-o\(oIdx)",
                            text: text,
                            isCorrect: o.isCorrect ?? false,
                            feedback: fb.isEmpty ? (o.isCorrect == true ? "Natural choice!" : "Try the more natural phrasing.") : fb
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
                steps.append(
                    StoryStep(
                        id: "\(idPrefix)-s\(steps.count)",
                        choicePrompt: prompt.isEmpty ? "Choose the most natural reply:" : prompt,
                        options: normalizedOpts
                    )
                )
                hasChoiceStep = true
            } else {
                let line = cleanSpokenLine(item.line ?? "")
                guard !line.isEmpty else { continue }
                let speaker = (item.speaker ?? "Partner").trimmingCharacters(in: .whitespacesAndNewlines)
                let gloss = (item.gloss ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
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
        idPrefix: String
    ) -> BossQuestExercise? {
        let title = (raw.title ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let scenario = (raw.scenario ?? "").trimmingCharacters(in: .whitespacesAndNewlines)
        let opening = cleanSpokenLine(raw.openingLine ?? raw.opening ?? "")
        guard !opening.isEmpty || !scenario.isEmpty else { return nil }

        let resolvedOpening = opening.isEmpty ? fallback.openingLine : opening
        let resolvedScenario = scenario.isEmpty ? fallback.scenario : scenario

        var objectives: [BossQuestObjective] = (raw.objectives ?? []).prefix(3).enumerated().compactMap { idx, obj in
            let label = obj.label.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !label.isEmpty else { return nil }
            let kws = obj.keywords.map { $0.trimmingCharacters(in: .whitespacesAndNewlines) }.filter { !$0.isEmpty }
            let fallbackKws = idx < fallback.objectives.count ? fallback.objectives[idx].keywords : [label]
            return BossQuestObjective(
                id: "\(idPrefix)-obj\(idx + 1)",
                label: label,
                keywords: kws.isEmpty ? fallbackKws : kws
            )
        }
        if objectives.count < 2 {
            objectives = fallback.objectives.enumerated().map { idx, fb in
                BossQuestObjective(id: "\(idPrefix)-obj\(idx + 1)", label: fb.label, keywords: fb.keywords)
            }
        }

        let chips = (raw.tacticChips ?? []).map { cleanSpokenLine($0) }.filter { !$0.isEmpty }
        let replies = (raw.replies ?? []).map { cleanSpokenLine($0) }.filter { !$0.isEmpty }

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
        fallbackTurnIndex: Int
    ) -> BossQuestAITurnEvaluation {
        let cleanReply = cleanSpokenLine(raw.npcReply ?? "")
        let validObjectiveIds = Set(quest.objectives.map(\.id))
        let aiHits = (raw.satisfiedObjectiveIds ?? []).filter { validObjectiveIds.contains($0) }
        let mergedHits = Array(Set(deterministicHits + aiHits)).sorted()

        guard !cleanReply.isEmpty else {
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

        let gloss = raw.npcReplyGloss?.trimmingCharacters(in: .whitespacesAndNewlines)
        let feedback = raw.microFeedback?.trimmingCharacters(in: .whitespacesAndNewlines)
        let rawCorrection = cleanSpokenLine(raw.correctedLearnerInput ?? "")
        let normalizedLearner = learnerMessage.trimmingCharacters(in: .whitespacesAndNewlines).lowercased()
        let meaningfulCorrection: String? = (!rawCorrection.isEmpty && rawCorrection.lowercased() != normalizedLearner)
            ? rawCorrection
            : nil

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
}
