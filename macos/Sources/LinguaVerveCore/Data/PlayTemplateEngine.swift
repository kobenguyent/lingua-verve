import Foundation

// MARK: - 0ms Deterministic 9-Template Exercise Engine (All 288 Topics · 4 Languages)

public enum PlayTemplateEngine {

    // MARK: - Primary Lesson Session Deck Compiler (6 / 6 / 8 Cards)

    public static func buildDeck(
        topic: PlayTopicUnit,
        kind: PlayLessonKind,
        subStep: Int,
        aiRound: PlayAIRemixRound? = nil,
        variantOffset: Int = 0,
        isListeningMuted: Bool = false
    ) -> PlayLessonSessionDeck {
        let step = min(3, max(1, subStep))
        let bank = PlayVariationBank.shared
        let idPrefix = "\(topic.id)-\(kind.rawValue)-s\(step)-v\(variantOffset)"

        // Gather rich topic seeds (0ms offline via topic + PlayVariationBank)
        let primaryBuilder: SentenceBuilderExercise = {
            if let aiBuilder = aiRound?.builder { return aiBuilder }
            if step == 1 { return topic.builder }
            return bank.variationRound(for: topic, kind: .sentenceBuilder, subStep: step, variantOffset: variantOffset).builder ?? topic.builder
        }()
        let secondaryBuilder: SentenceBuilderExercise = {
            let altStep = step == 3 ? 2 : 3
            return bank.variationRound(for: topic, kind: .sentenceBuilder, subStep: altStep, variantOffset: variantOffset + 1).builder ?? topic.builder
        }()

        let primaryTrap: SpotTheTrapExercise = {
            if let aiTrap = aiRound?.mixPack?.trap { return aiTrap }
            if step == 1 {
                let langName = LearningLanguage.from(topic.languageId).name
                return SpotTheTrapExercise(
                    prompt: "Spot the natural \(langName) sentence",
                    naturalSentence: topic.guidebook.trapRight,
                    trapSentence: topic.guidebook.trapWrong,
                    explanation: topic.guidebook.trapReason
                )
            }
            return bank.mixWorkoutPack(for: topic, subStep: step, variantOffset: variantOffset).trap
        }()

        let primaryPairs: [MatchBlitzPair] = {
            if let aiPairs = aiRound?.matchPairs, aiPairs.count >= 4 { return Array(aiPairs.prefix(5)) }
            if step == 1 { return Array(topic.matchPairs.prefix(5)) }
            let round = bank.variationRound(for: topic, kind: .vocabBlitz, subStep: step, variantOffset: variantOffset)
            return Array((round.matchPairs ?? topic.matchPairs).prefix(5))
        }()
        let secondaryPairs: [MatchBlitzPair] = {
            let altStep = step == 3 ? 2 : 3
            let round = bank.variationRound(for: topic, kind: .vocabBlitz, subStep: altStep, variantOffset: variantOffset + 1)
            return Array((round.matchPairs ?? topic.matchPairs).prefix(5))
        }()
        let matchSlice = Array((step == 1 ? primaryPairs : secondaryPairs).prefix(4))

        let newWord = buildNewWordIntro(topic: topic, step: step, variantOffset: variantOffset)
        let chat = buildCompleteChat(topic: topic, step: step, variantOffset: variantOffset)
        let hear = buildTapWhatYouHear(topic: topic, builder: primaryBuilder, step: step, variantOffset: variantOffset)
        let blank1 = buildFillInTheBlank(topic: topic, builder: primaryBuilder, seedOffset: variantOffset)
        let blank2 = buildFillInTheBlank(topic: topic, builder: secondaryBuilder, seedOffset: variantOffset + 3)
        let translate1 = buildTranslateToTarget(topic: topic, builder: primaryBuilder, seedOffset: variantOffset)
        let translate2 = buildTranslateToTarget(topic: topic, builder: secondaryBuilder, seedOffset: variantOffset + 2)
        let storyCard = buildStoryContinuation(topic: topic, step: step, variantOffset: variantOffset)
        let activeType1 = buildActiveTypeIt(topic: topic, builder: primaryBuilder)
        let activeType2 = buildActiveTypeIt(topic: topic, builder: secondaryBuilder)

        var rawCards: [PlayActivityCard]
        switch step {
        case 1:
            // 1/3 Learn — 6 scaffolded cards
            if kind == .vocabBlitz {
                rawCards = [
                    .newWordIntro(id: "\(idPrefix)-c1", exercise: newWord),
                    .vocabMatch(id: "\(idPrefix)-c2", pairs: primaryPairs, audioOnlyLeft: false),
                    .tapWhatYouHear(id: "\(idPrefix)-c3", exercise: hear),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: blank1),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: secondaryPairs, audioOnlyLeft: false),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: translate1, preferKeyboard: false)
                ]
            } else {
                rawCards = [
                    .newWordIntro(id: "\(idPrefix)-c1", exercise: newWord),
                    .completeChat(id: "\(idPrefix)-c2", exercise: chat),
                    .tapWhatYouHear(id: "\(idPrefix)-c3", exercise: hear),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: blank1),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: matchSlice, audioOnlyLeft: false),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: translate1, preferKeyboard: false)
                ]
            }

        case 2:
            // 2/3 Practice — 6 fresh variation cards (Audio-Only Match + Spot the Trap)
            if kind == .vocabBlitz {
                rawCards = [
                    .vocabMatch(id: "\(idPrefix)-c1", pairs: primaryPairs, audioOnlyLeft: false),
                    .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: hear),
                    .spotTheTrap(id: "\(idPrefix)-c3", exercise: primaryTrap),
                    .vocabMatch(id: "\(idPrefix)-c4", pairs: matchSlice, audioOnlyLeft: true),
                    .fillInTheBlank(id: "\(idPrefix)-c5", exercise: blank1),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: translate2, preferKeyboard: false)
                ]
            } else {
                rawCards = [
                    .completeChat(id: "\(idPrefix)-c1", exercise: chat),
                    .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: hear),
                    .spotTheTrap(id: "\(idPrefix)-c3", exercise: primaryTrap),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: blank1),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: matchSlice, audioOnlyLeft: true),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: translate2, preferKeyboard: false)
                ]
            }

        default:
            // 3/3 Master (Gold) — 8 cards ending with active production
            rawCards = [
                .completeChat(id: "\(idPrefix)-c1", exercise: chat),
                .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: hear),
                .spotTheTrap(id: "\(idPrefix)-c3", exercise: primaryTrap),
                .fillInTheBlank(id: "\(idPrefix)-c4", exercise: blank1),
                .storyContinuation(id: "\(idPrefix)-c5", exercise: storyCard),
                .vocabMatch(id: "\(idPrefix)-c6", pairs: matchSlice, audioOnlyLeft: true),
                .translateToTarget(id: "\(idPrefix)-c7", exercise: translate1, preferKeyboard: true),
                .activeTypeIt(id: "\(idPrefix)-c8", exercise: activeType1.expectedTarget == translate1.expectedTarget ? activeType2 : activeType1)
            ]
        }

        // Apply "Can't listen now" (15-min mute) automatic substitution
        if isListeningMuted {
            rawCards = rawCards.enumerated().map { idx, card in
                switch card {
                case .tapWhatYouHear(let id, _):
                    return idx % 2 == 0
                        ? .fillInTheBlank(id: id, exercise: blank2)
                        : .completeChat(id: id, exercise: chat)
                case .vocabMatch(let id, let pairs, true):
                    return .vocabMatch(id: id, pairs: pairs, audioOnlyLeft: false)
                case .listenPickMeaning(let id, _), .audioCloze(let id, _):
                    return .fillInTheBlank(id: id, exercise: blank2)
                default:
                    return card
                }
            }
        }

        let sourceLabel: String = {
            if let ai = aiRound, !ai.modelLabel.isEmpty { return ai.modelLabel }
            switch step {
            case 1: return "Template Engine · Learn"
            case 2: return "Template Engine · Practice"
            default: return "Template Engine · Gold Master"
            }
        }()

        return PlayLessonSessionDeck(
            id: idPrefix,
            topicId: topic.id,
            languageId: topic.languageId,
            cefrLevel: topic.level,
            lessonKind: kind,
            subStep: step,
            sourceLabel: sourceLabel,
            cards: rawCards
        )
    }

    // MARK: - Free Practice Hub Deck Builders

    public static func buildMistakesDrillDeck(
        mistakes: [PlayMistakeRecord],
        languageId: String,
        cefrLevel: CEFRLevel
    ) -> PlayLessonSessionDeck {
        let slice = Array(mistakes.prefix(8))
        let cards: [PlayActivityCard] = slice.enumerated().map { idx, m in
            let tokens = tokenizeSentence(m.solution, languageId: languageId)
            let distractors = morphologicalDistractors(for: tokens.first ?? m.solution, languageId: languageId, fallbackPool: [])
            let bank = deterministicShuffle(tokens + Array(distractors.prefix(2)), seed: "mistake-\(m.id)-\(idx)")
            if idx % 2 == 0, tokens.count >= 2 {
                let ex = TranslateToTargetExercise(
                    promptEnglish: m.meaning.isEmpty ? m.prompt : m.meaning,
                    expectedTarget: m.solution,
                    expectedTargetTokens: tokens,
                    wordBank: bank,
                    grammarTip: m.grammarTip
                )
                return .translateToTarget(id: "mistake::\(m.id)", exercise: ex, preferKeyboard: false)
            } else {
                let ex = ActiveTypeItExercise(
                    promptEnglish: m.meaning.isEmpty ? m.prompt : m.meaning,
                    expectedTarget: m.solution,
                    hintPrefix: tokens.first,
                    grammarTip: m.grammarTip
                )
                return .activeTypeIt(id: "mistake::\(m.id)", exercise: ex)
            }
        }

        return PlayLessonSessionDeck(
            id: "practice-mistakes-\(languageId)-\(slice.count)",
            topicId: slice.first?.topicId ?? "practice-mistakes",
            languageId: languageId,
            cefrLevel: cefrLevel,
            lessonKind: .sentenceBuilder,
            subStep: 2,
            sourceLabel: "Free Practice · Mistakes Bank",
            cards: cards
        )
    }

    public static func buildListenOnlyDeck(
        topics: [PlayTopicUnit],
        languageId: String,
        cefrLevel: CEFRLevel
    ) -> PlayLessonSessionDeck {
        let usable = Array(topics.prefix(4))
        var cards: [PlayActivityCard] = []
        for (i, topic) in usable.enumerated() {
            let hear = buildTapWhatYouHear(topic: topic, builder: topic.builder, step: 2, variantOffset: i)
            cards.append(.tapWhatYouHear(id: "listen-only-\(topic.id)-h\(i)", exercise: hear))
            if i < 2 {
                let pairs = Array(topic.matchPairs.prefix(4))
                if pairs.count >= 3 {
                    cards.append(.vocabMatch(id: "listen-only-\(topic.id)-m\(i)", pairs: pairs, audioOnlyLeft: true))
                }
            }
        }
        return PlayLessonSessionDeck(
            id: "practice-listen-\(languageId)-\(cefrLevel.rawValue)",
            topicId: usable.first?.id ?? "practice-listen",
            languageId: languageId,
            cefrLevel: cefrLevel,
            lessonKind: .audioCloze,
            subStep: 2,
            sourceLabel: "Free Practice · Listen-Only",
            cards: Array(cards.prefix(6))
        )
    }

    // MARK: - Individual Template Compilers (0ms)

    public static func buildNewWordIntro(
        topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int
    ) -> NewWordIntroExercise {
        let phrases = topic.guidebook.phrases
        let chosen: GuidebookPhrase = {
            if !phrases.isEmpty {
                return phrases[(step + variantOffset) % phrases.count]
            }
            return GuidebookPhrase(
                german: topic.builder.spokenGerman,
                english: topic.builder.promptEnglish,
                grammarNote: topic.guidebook.trapReason
            )
        }()

        let glossMap = buildTopicGlossMap(for: topic)
        let tokens = buildAnnotatedTokens(sentence: chosen.german, languageId: topic.languageId, glossMap: glossMap)
        let expectedEnglish = tokenizeEnglish(chosen.english)
        let englishDistractors = buildEnglishDistractors(for: topic, excluding: expectedEnglish, seed: "\(topic.id)-nw-\(variantOffset)")
        let bank = deterministicShuffle(expectedEnglish + englishDistractors, seed: "\(topic.id)-nwb-\(step)-\(variantOffset)")

        return NewWordIntroExercise(
            tokens: tokens,
            spokenTarget: chosen.german,
            expectedEnglishTokens: expectedEnglish,
            wordBank: bank,
            meaning: chosen.english,
            grammarTip: chosen.grammarNote.isEmpty ? topic.guidebook.trapReason : chosen.grammarNote
        )
    }

    public static func buildCompleteChat(
        topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int
    ) -> CompleteChatExercise {
        let story = PlayVariationBank.shared.variationRound(
            for: topic,
            kind: .storyEpisode,
            subStep: max(2, step),
            variantOffset: variantOffset
        ).story ?? topic.story

        let speakerLine = story.steps.first(where: { !($0.line ?? "").isEmpty })
        let choiceStep = story.steps.first(where: { !$0.options.isEmpty })

        if let choiceStep,
           let correctOpt = choiceStep.options.first(where: { $0.isCorrect }) {
            let incoming = speakerLine?.line ?? topic.guidebook.phrases.first?.german ?? topic.builder.spokenGerman
            let speaker = speakerLine?.speaker ?? "Tutor"
            var rawChoices = choiceStep.options.map(\.text)
            if rawChoices.count < 3 {
                let extra = topic.guidebook.trapWrong
                if !extra.isEmpty && !rawChoices.contains(extra) {
                    rawChoices.append(extra)
                }
            }
            let shuffled = deterministicShuffle(Array(rawChoices.prefix(3)), seed: "\(topic.id)-chat-\(step)-\(variantOffset)")
            let correctIdx = shuffled.firstIndex(of: correctOpt.text) ?? 0
            return CompleteChatExercise(
                speakerName: speaker,
                incomingLine: incoming,
                choices: shuffled,
                correctIndex: correctIdx,
                meaning: correctOpt.feedback.isEmpty ? topic.builder.promptEnglish : correctOpt.feedback,
                grammarTip: topic.guidebook.trapReason
            )
        }

        // Fallback from guidebook phrases
        let p0 = topic.guidebook.phrases.first
        let p1 = topic.guidebook.phrases.dropFirst().first
        let incoming = p0?.german ?? topic.builder.spokenGerman
        let rightReply = p1?.german ?? topic.guidebook.trapRight
        let distractors = [topic.guidebook.trapWrong, topic.matchPairs.last?.german ?? ""]
            .filter { !$0.isEmpty && $0 != rightReply }
        let choices = deterministicShuffle([rightReply] + Array(distractors.prefix(2)), seed: "\(topic.id)-chatf-\(variantOffset)")
        return CompleteChatExercise(
            speakerName: "Tutor",
            incomingLine: incoming,
            choices: choices,
            correctIndex: choices.firstIndex(of: rightReply) ?? 0,
            meaning: p1?.english ?? topic.builder.promptEnglish,
            grammarTip: topic.guidebook.trapReason
        )
    }

    public static func buildTapWhatYouHear(
        topic: PlayTopicUnit,
        builder: SentenceBuilderExercise,
        step: Int,
        variantOffset: Int
    ) -> TapWhatYouHearExercise {
        let expected = builder.targetTokens.isEmpty
            ? tokenizeSentence(builder.spokenGerman, languageId: topic.languageId)
            : builder.targetTokens
        let extra = builder.distractors.isEmpty
            ? morphologicalDistractors(for: expected.first ?? "", languageId: topic.languageId, fallbackPool: topic.matchPairs.map(\.german))
            : builder.distractors
        let bank = deterministicShuffle(expected + Array(extra.prefix(2)), seed: "\(topic.id)-hear-\(step)-\(variantOffset)")
        return TapWhatYouHearExercise(
            spokenTarget: builder.spokenGerman,
            expectedTargetTokens: expected,
            wordBank: bank,
            meaning: builder.promptEnglish,
            grammarTip: builder.grammarTip.isEmpty ? topic.guidebook.trapReason : builder.grammarTip
        )
    }

    public static func buildFillInTheBlank(
        topic: PlayTopicUnit,
        builder: SentenceBuilderExercise,
        seedOffset: Int
    ) -> FillInTheBlankExercise {
        let tokens = tokenizeSentence(builder.spokenGerman, languageId: topic.languageId)
        guard !tokens.isEmpty else {
            return FillInTheBlankExercise(
                beforeBlank: "",
                afterBlank: "",
                choices: [topic.guidebook.trapRight, topic.guidebook.trapWrong],
                correctIndex: 0,
                meaning: builder.promptEnglish,
                grammarTip: topic.guidebook.trapReason
            )
        }

        // Prefer blanking a grammatical slot (index 1 for V2 verb, or a known morphological token)
        let targetIndex: Int = {
            if let morphIdx = tokens.firstIndex(where: { hasMorphologicalGroup(for: $0, languageId: topic.languageId) }) {
                return morphIdx
            }
            return tokens.count > 1 ? 1 : 0
        }()

        let answer = tokens[targetIndex]
        let sep = LearningLanguage.normalize(topic.languageId) == "japanese" ? "" : " "
        let before = tokens[0..<targetIndex].joined(separator: sep)
        let after = targetIndex + 1 < tokens.count ? tokens[(targetIndex + 1)...].joined(separator: sep) : ""

        let pool = topic.matchPairs.map(\.german) + topic.guidebook.phrases.map(\.german)
        let distractors = morphologicalDistractors(for: answer, languageId: topic.languageId, fallbackPool: pool)
        var uniqueChoices = [answer]
        for d in distractors where uniqueChoices.count < 4 {
            if !uniqueChoices.contains(where: { $0.caseInsensitiveCompare(d) == .orderedSame }) {
                uniqueChoices.append(d)
            }
        }
        let shuffled = deterministicShuffle(uniqueChoices, seed: "\(topic.id)-blank-\(seedOffset)-\(answer)")
        let correctIdx = shuffled.firstIndex(of: answer) ?? 0

        return FillInTheBlankExercise(
            beforeBlank: before,
            afterBlank: after,
            choices: shuffled,
            correctIndex: correctIdx,
            meaning: builder.promptEnglish,
            grammarTip: builder.grammarTip.isEmpty ? topic.guidebook.trapReason : builder.grammarTip
        )
    }

    public static func buildTranslateToTarget(
        topic: PlayTopicUnit,
        builder: SentenceBuilderExercise,
        seedOffset: Int
    ) -> TranslateToTargetExercise {
        let expected = builder.targetTokens.isEmpty
            ? tokenizeSentence(builder.spokenGerman, languageId: topic.languageId)
            : builder.targetTokens
        let extra = builder.distractors.isEmpty
            ? morphologicalDistractors(for: expected.first ?? "", languageId: topic.languageId, fallbackPool: topic.matchPairs.map(\.german))
            : builder.distractors
        let bank = deterministicShuffle(expected + Array(extra.prefix(2)), seed: "\(topic.id)-tr-\(seedOffset)")
        return TranslateToTargetExercise(
            promptEnglish: builder.promptEnglish,
            expectedTarget: builder.spokenGerman,
            expectedTargetTokens: expected,
            wordBank: bank,
            grammarTip: builder.grammarTip.isEmpty ? topic.guidebook.trapReason : builder.grammarTip
        )
    }

    public static func buildStoryContinuation(
        topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int
    ) -> StoryContinuationExercise {
        let story = PlayVariationBank.shared.variationRound(
            for: topic,
            kind: .storyEpisode,
            subStep: max(2, step),
            variantOffset: variantOffset
        ).story ?? topic.story

        var opening: [StoryDialogueLine] = []
        var choiceStep: StoryStep? = nil
        var closing: StoryDialogueLine? = nil

        for s in story.steps {
            if !s.options.isEmpty && choiceStep == nil {
                choiceStep = s
            } else if let line = s.line, !line.isEmpty {
                let item = StoryDialogueLine(
                    id: s.id,
                    speaker: s.speaker ?? (s.isLearner ? "You" : "Tutor"),
                    isRightSide: s.isLearner,
                    targetText: line,
                    englishGloss: s.gloss ?? ""
                )
                if choiceStep == nil {
                    if opening.count < 2 { opening.append(item) }
                } else if closing == nil {
                    closing = item
                }
            }
        }

        if opening.isEmpty {
            let p = topic.guidebook.phrases.first
            opening.append(
                StoryDialogueLine(
                    speaker: "Tutor",
                    isRightSide: false,
                    targetText: p?.german ?? topic.builder.spokenGerman,
                    englishGloss: p?.english ?? topic.builder.promptEnglish
                )
            )
        }

        let choices: [String]
        let correctIdx: Int
        let meaning: String
        if let cs = choiceStep, let correct = cs.options.first(where: { $0.isCorrect }) {
            let shuffled = deterministicShuffle(Array(cs.options.map(\.text).prefix(3)), seed: "\(topic.id)-st-\(variantOffset)")
            choices = shuffled
            correctIdx = shuffled.firstIndex(of: correct.text) ?? 0
            meaning = correct.feedback.isEmpty ? topic.builder.promptEnglish : correct.feedback
        } else {
            let shuffled = deterministicShuffle([topic.guidebook.trapRight, topic.guidebook.trapWrong], seed: "\(topic.id)-stf-\(variantOffset)")
            choices = shuffled
            correctIdx = shuffled.firstIndex(of: topic.guidebook.trapRight) ?? 0
            meaning = topic.guidebook.trapReason
        }

        return StoryContinuationExercise(
            episodeTitle: story.title,
            cityLabel: "\(story.locationTag) · \(topic.subStage)",
            openingTurns: opening,
            question: choiceStep?.choicePrompt ?? "How does the conversation continue naturally?",
            choices: choices,
            correctIndex: correctIdx,
            closingTurn: closing,
            meaning: meaning,
            grammarTip: topic.guidebook.trapReason
        )
    }

    public static func buildActiveTypeIt(
        topic: PlayTopicUnit,
        builder: SentenceBuilderExercise
    ) -> ActiveTypeItExercise {
        let firstWord = tokenizeSentence(builder.spokenGerman, languageId: topic.languageId).first
        return ActiveTypeItExercise(
            promptEnglish: builder.promptEnglish,
            expectedTarget: builder.spokenGerman,
            hintPrefix: firstWord,
            grammarTip: builder.grammarTip.isEmpty ? topic.guidebook.trapReason : builder.grammarTip
        )
    }

    // MARK: - Tokenization & Morphological Helpers

    public static func tokenizeSentence(_ text: String, languageId: String) -> [String] {
        let trimmed = text.trimmingCharacters(in: .whitespacesAndNewlines)
        guard !trimmed.isEmpty else { return [] }

        if LearningLanguage.normalize(languageId) == "japanese" {
            return tokenizeJapaneseBunsetsu(trimmed)
        }

        return trimmed
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }

    public static func buildAnnotatedTokens(
        sentence: String,
        languageId: String,
        glossMap: [String: String]
    ) -> [NewWordToken] {
        let raw = tokenizeSentence(sentence, languageId: languageId)
        let trailingPunct: Set<Character> = [",", ".", "!", "?", ";", ":", "。", "、", "！", "？"]
        var out: [NewWordToken] = []

        for (idx, word) in raw.enumerated() {
            if LearningLanguage.normalize(languageId) == "japanese" {
                let gloss = glossMap[word]
                out.append(NewWordToken(id: "tk-\(idx)", text: word, gloss: gloss, attachesToPrevious: false))
                continue
            }

            if let last = word.last, trailingPunct.contains(last), word.count > 1 {
                let stem = String(word.dropLast())
                let punct = String(last)
                let gloss = glossMap[stem.lowercased()]
                out.append(NewWordToken(id: "tk-\(idx)-w", text: stem, gloss: gloss, attachesToPrevious: false))
                out.append(NewWordToken(id: "tk-\(idx)-p", text: punct, gloss: nil, attachesToPrevious: true))
            } else {
                let gloss = glossMap[word.lowercased()]
                out.append(NewWordToken(id: "tk-\(idx)", text: word, gloss: gloss, attachesToPrevious: false))
            }
        }
        return out
    }

    private static func tokenizeJapaneseBunsetsu(_ text: String) -> [String] {
        let delimiters: Set<Character> = ["は", "が", "を", "に", "で", "へ", "と", "も", "の", "。", "、", "？", "！"]
        var chunks: [String] = []
        var current = ""
        for ch in text {
            if ch.isWhitespace {
                if !current.isEmpty { chunks.append(current); current = "" }
                continue
            }
            current.append(ch)
            if delimiters.contains(ch), current.count >= 2 {
                chunks.append(current)
                current = ""
            }
        }
        if !current.isEmpty { chunks.append(current) }
        return chunks.isEmpty ? [text] : chunks
    }

    private static func tokenizeEnglish(_ text: String) -> [String] {
        let cleaned = text.trimmingCharacters(in: .whitespacesAndNewlines)
        return cleaned
            .split(whereSeparator: { $0.isWhitespace })
            .map(String.init)
    }

    private static func buildTopicGlossMap(for topic: PlayTopicUnit) -> [String: String] {
        var map = coreFunctionWordGlosses(for: topic.languageId)
        for pair in topic.matchPairs {
            let key = pair.german.trimmingCharacters(in: .punctuationCharacters).lowercased()
            if !key.isEmpty { map[key] = pair.english }
            for word in pair.german.split(whereSeparator: { $0.isWhitespace }) {
                let clean = String(word).trimmingCharacters(in: .punctuationCharacters).lowercased()
                if clean.count >= 2, map[clean] == nil {
                    map[clean] = pair.english
                }
            }
        }
        for phrase in topic.guidebook.phrases {
            let key = phrase.german.trimmingCharacters(in: .punctuationCharacters).lowercased()
            if !key.isEmpty, map[key] == nil { map[key] = phrase.english }
        }
        return map
    }

    private static func coreFunctionWordGlosses(for languageId: String) -> [String: String] {
        switch LearningLanguage.normalize(languageId) {
        case "german":
            return [
                // Pronouns & polite forms
                "ich": "I", "du": "you (informal)", "er": "he", "sie": "she / they / you (formal)",
                "es": "it", "wir": "we", "ihr": "you (plural)", "man": "one / people",
                "mich": "me", "dich": "you", "mir": "to me", "dir": "to you", "ihnen": "to you (formal)",
                "mein": "my", "meine": "my", "meinen": "my", "dein": "your", "deine": "your",
                "sein": "his / to be", "seine": "his", "unser": "our", "unsere": "our",
                // Core verbs
                "bin": "am", "bist": "are", "ist": "is", "sind": "are", "seid": "are",
                "habe": "have", "hast": "have", "hat": "has", "haben": "have",
                "heiße": "am called", "heißt": "is called", "heißen": "are called",
                "komme": "come", "kommst": "come", "kommt": "comes", "kommen": "come",
                "wohne": "live", "wohnst": "live", "wohnt": "lives", "wohnen": "live",
                "arbeite": "work", "arbeitest": "work", "arbeitet": "works", "arbeiten": "work",
                "lerne": "learn", "lernst": "learn", "lernt": "learns", "lernen": "learn",
                "spreche": "speak", "sprichst": "speak", "spricht": "speaks", "sprechen": "speak",
                "möchte": "would like", "möchten": "would like", "kann": "can", "kannst": "can",
                "können": "can", "könnten": "could", "muss": "must", "müssen": "must",
                "will": "want", "wollen": "want", "gehe": "go", "gehst": "go", "geht": "goes", "gehen": "go",
                "fahre": "travel / drive", "fährt": "travels / drives", "fahren": "travel / drive",
                "nehme": "take", "nimmt": "takes", "brauche": "need", "brauchen": "need",
                "suche": "look for", "finde": "find", "kaufe": "buy", "bezahle": "pay",
                "bestelle": "order", "trinke": "drink", "esse": "eat", "schlafe": "sleep",
                "mache": "do / make", "macht": "does / makes", "machen": "do / make",
                "gibt": "gives / there is", "weiß": "know", "verstehe": "understand",
                // Articles, prepositions & conjunctions
                "der": "the (masc.)", "die": "the (fem./pl.)", "das": "the (neut.)",
                "den": "the (acc.)", "dem": "the (dat.)", "des": "of the",
                "ein": "a / an", "eine": "a / an", "einen": "a / an", "einem": "a / an", "einer": "a / an",
                "kein": "no / not a", "keine": "no / not a", "keinen": "no / not a",
                "und": "and", "oder": "or", "aber": "but", "denn": "because", "weil": "because",
                "dass": "that", "wenn": "if / when", "ob": "whether / if", "obwohl": "although",
                "aus": "from / out of", "in": "in / into", "im": "in the", "ins": "into the",
                "auf": "on / onto", "an": "at / on", "am": "at / on the", "mit": "with",
                "nach": "to / after", "von": "from / of", "vom": "from the", "zu": "to / too",
                "zum": "to the", "zur": "to the", "für": "for", "bei": "at / near", "beim": "at the",
                "über": "about / over", "unter": "under", "vor": "before / in front of", "seit": "since",
                "bis": "until", "um": "at / around", "durch": "through", "ohne": "without",
                // Question words, adverbs & essentials
                "wie": "how", "was": "what", "wer": "who", "wo": "where", "woher": "where from",
                "wohin": "where to", "wann": "when", "warum": "why", "welche": "which", "welcher": "which",
                "nicht": "not", "ja": "yes", "nein": "no", "doch": "yes (contrary)",
                "auch": "also / too", "noch": "still / yet", "schon": "already", "nur": "only",
                "sehr": "very", "gut": "good / well", "gern": "gladly", "gerne": "gladly",
                "hier": "here", "dort": "there", "heute": "today", "morgen": "tomorrow / morning",
                "gestern": "yesterday", "jetzt": "now", "immer": "always", "oft": "often",
                "manchmal": "sometimes", "nie": "never", "bitte": "please / you're welcome",
                "danke": "thank you", "hallo": "hello", "guten": "good", "tag": "day",
                "abend": "evening", "nacht": "night", "tschüss": "bye", "entschuldigung": "excuse me",
                "viel": "much", "viele": "many", "alles": "everything", "etwas": "something",
                // Frequent cities, countries & names
                "münchen": "Munich", "wien": "Vienna", "zürich": "Zurich", "berlin": "Berlin",
                "hamburg": "Hamburg", "köln": "Cologne", "frankfurt": "Frankfurt",
                "deutschland": "Germany", "österreich": "Austria", "schweiz": "Switzerland",
                "deutsch": "German", "englisch": "English", "uhr": "o'clock", "euro": "euro",
                "lina": "Lina (name)", "lukas": "Lukas (name)", "anna": "Anna (name)", "max": "Max (name)"
            ]
        case "french":
            return [
                "je": "I", "j'": "I", "tu": "you", "il": "he", "elle": "she", "on": "we / one",
                "nous": "we", "vous": "you (formal/pl.)", "ils": "they", "elles": "they (fem.)",
                "suis": "am", "es": "are", "est": "is", "sommes": "are", "êtes": "are", "sont": "are",
                "ai": "have", "as": "have", "a": "has", "avons": "have", "avez": "have", "ont": "have",
                "m'appelle": "am called", "habite": "live", "viens": "come", "parle": "speak",
                "voudrais": "would like", "peux": "can", "pouvez": "can", "vais": "go", "allez": "go",
                "le": "the (masc.)", "la": "the (fem.)", "les": "the (pl.)", "un": "a / an", "une": "a / an",
                "des": "some", "du": "of the / some", "de": "of / from", "à": "to / at", "au": "at the",
                "en": "in / to", "dans": "in", "avec": "with", "pour": "for", "sur": "on", "sans": "without",
                "et": "and", "ou": "or", "mais": "but", "parce": "because", "que": "that", "qui": "who",
                "ne": "not", "pas": "not", "très": "very", "bien": "well / good", "aussi": "also",
                "bonjour": "hello", "bonsoir": "good evening", "merci": "thank you", "oui": "yes", "non": "no",
                "paris": "Paris", "lyon": "Lyon", "france": "France", "français": "French"
            ]
        case "japanese":
            return [
                "私": "I / me", "わたし": "I / me", "あなた": "you", "これ": "this", "それ": "that",
                "は": "topic marker", "が": "subject marker", "を": "object marker", "に": "in / at / to",
                "で": "at / by", "へ": "toward", "と": "and / with", "も": "also / too", "の": "of / 's",
                "です": "is / am / are (polite)", "ます": "polite verb ending", "でした": "was (polite)",
                "から": "from / because", "まで": "until / to", "東京": "Tokyo", "大阪": "Osaka",
                "日本": "Japan", "日本語": "Japanese", "ありがとう": "thank you", "すみません": "excuse me"
            ]
        default:
            return [
                "i": "first-person pronoun", "you": "second-person pronoun", "we": "first-person plural",
                "am": "be (1st sg.)", "is": "be (3rd sg.)", "are": "be (plural)",
                "from": "origin preposition", "and": "conjunction", "in": "location preposition",
                "with": "accompaniment preposition", "for": "purpose preposition"
            ]
        }
    }

    private static func buildEnglishDistractors(
        for topic: PlayTopicUnit,
        excluding expected: [String],
        seed: String
    ) -> [String] {
        let excludedSet = Set(expected.map { $0.lowercased().trimmingCharacters(in: .punctuationCharacters) })
        var pool: [String] = []
        for pair in topic.matchPairs {
            for word in tokenizeEnglish(pair.english) {
                let clean = word.lowercased().trimmingCharacters(in: .punctuationCharacters)
                if !clean.isEmpty, !excludedSet.contains(clean), !pool.contains(word) {
                    pool.append(word)
                }
            }
        }
        let defaults = ["tomorrow", "coffee", "station", "please", "always", "friend"]
        for d in defaults where !excludedSet.contains(d) && !pool.contains(d) {
            pool.append(d)
        }
        return Array(deterministicShuffle(pool, seed: seed).prefix(3))
    }

    private static func morphologicalGroups(for languageId: String) -> [[String]] {
        switch LearningLanguage.normalize(languageId) {
        case "german":
            return [
                ["bin", "bist", "ist", "sind"],
                ["heiße", "heißt", "heißen", "wohne"],
                ["komme", "kommst", "kommt", "kommen"],
                ["habe", "hast", "hat", "haben"],
                ["möchte", "möchtest", "möchten", "kann"],
                ["der", "die", "das", "den"],
                ["ein", "eine", "einen", "einem"],
                ["aus", "in", "mit", "nach"]
            ]
        case "french":
            return [
                ["suis", "es", "est", "sommes"],
                ["ai", "as", "a", "avons"],
                ["le", "la", "les", "un"],
                ["habite", "habites", "parle", "viens"],
                ["à", "de", "en", "pour"]
            ]
        case "japanese":
            return [
                ["は", "が", "を", "に"],
                ["です", "ます", "でした", "ません"],
                ["から", "まで", "で", "へ"]
            ]
        default:
            return [
                ["am", "is", "are", "were"],
                ["do", "does", "did", "have"],
                ["in", "at", "on", "from"],
                ["a", "an", "the", "this"]
            ]
        }
    }

    private static func hasMorphologicalGroup(for token: String, languageId: String) -> Bool {
        let clean = token.trimmingCharacters(in: .punctuationCharacters).lowercased()
        return morphologicalGroups(for: languageId).contains { group in
            group.contains { $0.lowercased() == clean }
        }
    }

    private static func morphologicalDistractors(
        for token: String,
        languageId: String,
        fallbackPool: [String]
    ) -> [String] {
        let clean = token.trimmingCharacters(in: .punctuationCharacters).lowercased()
        var out: [String] = []
        for group in morphologicalGroups(for: languageId) {
            if group.contains(where: { $0.lowercased() == clean }) {
                out.append(contentsOf: group.filter { $0.lowercased() != clean })
            }
        }
        for candidate in fallbackPool {
            let piece = tokenizeSentence(candidate, languageId: languageId).first ?? candidate
            if piece.lowercased() != clean && !out.contains(where: { $0.caseInsensitiveCompare(piece) == .orderedSame }) {
                out.append(piece)
            }
        }
        let safetyDefaults: [String] = {
            switch LearningLanguage.normalize(languageId) {
            case "german": return ["ist", "sind", "und", "oder", "gut", "hier"]
            case "french": return ["est", "sont", "et", "ou", "bien", "ici"]
            case "japanese": return ["です", "ます", "は", "が", "を", "に"]
            default: return ["is", "are", "and", "or", "good", "here"]
            }
        }()
        for s in safetyDefaults where s.lowercased() != clean && !out.contains(s) {
            out.append(s)
        }
        return Array(out.prefix(4))
    }

    /// Deterministic FNV-1a seeded Fisher-Yates shuffle (100% reproducible in tests & UI).
    public static func deterministicShuffle<T>(_ items: [T], seed: String) -> [T] {
        guard items.count > 1 else { return items }
        var result = items
        var state: UInt64 = 14695981039346656037
        for byte in seed.utf8 {
            state ^= UInt64(byte)
            state = state &* 1099511628211
        }
        for i in stride(from: result.count - 1, through: 1, by: -1) {
            state = state &* 6364136223846793005 &+ 1442695040888963407
            let j = Int(state % UInt64(i + 1))
            if i != j { result.swapAt(i, j) }
        }
        return result
    }
}
