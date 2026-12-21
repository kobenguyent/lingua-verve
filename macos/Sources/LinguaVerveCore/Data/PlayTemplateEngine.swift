import Foundation

// MARK: - 0ms Deterministic 9-Template Exercise Engine (All 288 Topics · 4 Languages)

public enum PlayTemplateEngine {

    // MARK: - Tiered Anti-Repetition Candidate Pools

    private struct SentenceCandidate {
        let target: String
        let english: String
        let note: String
        let tier: Int // 0 = current topic core/variations, 1 = matched CEFR module, 2 = spiral review
        let normKey: String
    }

    private struct BuilderCandidate {
        let exercise: SentenceBuilderExercise
        let tier: Int
        let sentenceKey: String
    }

    private struct TrapCandidate {
        let exercise: SpotTheTrapExercise
        let tier: Int
        let sentenceKey: String
        let promptKey: String
    }

    private struct VocabCandidate {
        let target: String
        let english: String
        let tier: Int
        let termKey: String
    }

    private struct ChatCandidate {
        let exercise: CompleteChatExercise
        let tier: Int
        let replyKey: String
        let promptKey: String
    }

    private struct StoryCandidate {
        let exercise: StoryContinuationExercise
        let tier: Int
        let replyKey: String
        let promptKey: String
    }

    // MARK: - Primary Lesson Session Deck Compiler (6 / 6 / 8 Cards)

    public static func buildDeck(
        topic: PlayTopicUnit,
        kind: PlayLessonKind,
        subStep: Int,
        aiRound: PlayAIRemixRound? = nil,
        variantOffset: Int = 0,
        isListeningMuted: Bool = false,
        levelTopics: [PlayTopicUnit] = [],
        course: IntensiveCourse? = nil,
        recentPromptKeys: [String] = [],
        sessionAttemptCount: Int = 0
    ) -> PlayLessonSessionDeck {
        let step = min(3, max(1, subStep))
        let bank = PlayVariationBank.shared
        let kindSeed: Int = {
            switch kind {
            case .audioCloze: return 0
            case .sentenceBuilder: return 1
            case .vocabBlitz: return 2
            case .storyEpisode: return 3
            case .bossQuest: return 4
            case .bonusChest: return 5
            }
        }()
        let rotation = max(0, variantOffset + sessionAttemptCount)
        let deckSeed = topic.topicNumber * 29 + kindSeed * 13 + step * 7 + rotation * 5
        let aiSuffix = aiRound.map { "-\($0.id.prefix(6))" } ?? ""
        let idPrefix = "\(topic.id)-\(kind.rawValue)-s\(step)-a\(sessionAttemptCount)-v\(variantOffset)\(aiSuffix)"

        // Map recently seen prompt signatures -> recency index (higher = more recently seen; nil = unseen!)
        var recentRank: [String: Int] = [:]
        for (idx, key) in recentPromptKeys.enumerated() {
            recentRank[key] = idx
        }

        let curated = bank.curatedExtras(for: topic)
        let siblingTopics = orderedSiblingTopics(for: topic, in: levelTopics)
        let (matchedModule, otherModules) = orderedCourseModules(for: topic, in: course)

        // 1. Gather tiered sentence, vocab, builder, trap, and chat pools
        let sentencePool = buildSentencePool(
            topic: topic,
            curated: curated,
            aiRound: aiRound,
            matchedModule: matchedModule,
            otherModules: otherModules,
            siblingTopics: siblingTopics
        )
        let vocabPool = buildVocabPool(
            topic: topic,
            curated: curated,
            aiRound: aiRound,
            matchedModule: matchedModule,
            otherModules: otherModules,
            siblingTopics: siblingTopics
        )
        let distractorTokens: [String] = Array(
            (topic.builder.distractors + vocabPool.prefix(24).map(\.target))
                .filter { !$0.trimmingCharacters(in: .whitespacesAndNewlines).isEmpty }
        )
        let builderPool = buildBuilderPool(
            topic: topic,
            curated: curated,
            aiRound: aiRound,
            sentencePool: sentencePool,
            distractorTokens: distractorTokens
        )
        let trapPool = buildTrapPool(
            topic: topic,
            curated: curated,
            aiRound: aiRound,
            matchedModule: matchedModule,
            otherModules: otherModules,
            siblingTopics: siblingTopics
        )
        let chatPool = buildChatPool(
            topic: topic,
            step: step,
            variantOffset: rotation,
            sentencePool: sentencePool,
            siblingTopics: siblingTopics
        )
        let storyPool = buildStoryContinuationPool(
            topic: topic,
            step: step,
            variantOffset: rotation,
            siblingTopics: siblingTopics
        )

        // Track everything already placed in THIS 6/6/8-card deck so zero duplicates appear within one session
        var usedSentences = Set<String>()
        var usedTraps = Set<String>()
        var usedVocabTerms = Set<String>()
        var usedChatKeys = Set<String>()

        func pickNewWord(slotOffset: Int) -> NewWordIntroExercise {
            let chosen = selectBest(
                from: sentencePool,
                excluding: usedSentences,
                keyOf: { $0.normKey },
                promptKeyOf: { "newword::\($0.normKey)" },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 11
            )
            if let chosen {
                usedSentences.insert(chosen.normKey)
                return buildNewWordIntro(
                    topic: topic,
                    targetSentence: chosen.target,
                    englishMeaning: chosen.english,
                    grammarTip: chosen.note,
                    step: step,
                    variantOffset: rotation + slotOffset
                )
            }
            let fallback = buildNewWordIntro(topic: topic, step: step, variantOffset: rotation + slotOffset)
            usedSentences.insert(normalizeSentence(fallback.spokenTarget))
            return fallback
        }

        func pickChat(slotOffset: Int) -> CompleteChatExercise {
            let combinedExclusions = usedChatKeys.union(usedSentences)
            let chosen = selectBest(
                from: chatPool,
                excluding: combinedExclusions,
                keyOf: { $0.replyKey },
                promptKeyOf: { $0.promptKey },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 13
            ) ?? selectBest(
                from: chatPool,
                excluding: usedChatKeys,
                keyOf: { $0.replyKey },
                promptKeyOf: { $0.promptKey },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 13
            )
            if let chosen {
                usedChatKeys.insert(chosen.replyKey)
                usedSentences.insert(chosen.replyKey)
                return chosen.exercise
            }
            let fallback = buildCompleteChat(topic: topic, step: step, variantOffset: rotation + slotOffset)
            if fallback.choices.indices.contains(fallback.correctIndex) {
                let key = normalizeSentence(fallback.choices[fallback.correctIndex])
                usedChatKeys.insert(key)
                usedSentences.insert(key)
            }
            return fallback
        }

        func pickBuilderForSlot(promptPrefix: String, slotOffset: Int, preferAIRound: Bool) -> SentenceBuilderExercise {
            if preferAIRound, let aiBuilder = aiRound?.builder {
                let key = normalizeSentence(aiBuilder.spokenGerman)
                if !usedSentences.contains(key) {
                    usedSentences.insert(key)
                    return aiBuilder
                }
            }
            let chosen = selectBest(
                from: builderPool,
                excluding: usedSentences,
                keyOf: { $0.sentenceKey },
                promptKeyOf: { "\(promptPrefix)::\($0.sentenceKey)" },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 17
            )
            if let chosen {
                usedSentences.insert(chosen.sentenceKey)
                return chosen.exercise
            }
            usedSentences.insert(normalizeSentence(topic.builder.spokenGerman))
            return topic.builder
        }

        func pickTapWhatYouHear(slotOffset: Int, preferAIRound: Bool) -> TapWhatYouHearExercise {
            let b = pickBuilderForSlot(promptPrefix: "hear", slotOffset: slotOffset, preferAIRound: preferAIRound)
            return buildTapWhatYouHear(topic: topic, builder: b, step: step, variantOffset: rotation + slotOffset)
        }

        func pickFillInTheBlank(slotOffset: Int, preferAIRound: Bool = false) -> FillInTheBlankExercise {
            let b = pickBuilderForSlot(promptPrefix: "blank", slotOffset: slotOffset, preferAIRound: preferAIRound)
            return buildFillInTheBlank(topic: topic, builder: b, seedOffset: deckSeed + slotOffset * 3)
        }

        func pickTranslate(slotOffset: Int, preferAIRound: Bool = false) -> TranslateToTargetExercise {
            let b = pickBuilderForSlot(promptPrefix: "translate", slotOffset: slotOffset, preferAIRound: preferAIRound)
            return buildTranslateToTarget(topic: topic, builder: b, seedOffset: deckSeed + slotOffset * 5)
        }

        func pickActiveTypeIt(slotOffset: Int) -> ActiveTypeItExercise {
            let b = pickBuilderForSlot(promptPrefix: "type", slotOffset: slotOffset, preferAIRound: false)
            return buildActiveTypeIt(topic: topic, builder: b)
        }

        func pickTrap(slotOffset: Int, preferAIRound: Bool) -> SpotTheTrapExercise {
            if preferAIRound, let aiTrap = aiRound?.mixPack?.trap {
                let key = normalizeSentence(aiTrap.naturalSentence)
                usedTraps.insert(key)
                usedSentences.insert(key)
                return aiTrap
            }
            let combinedExclusions = usedTraps.union(usedSentences)
            let chosen = selectBest(
                from: trapPool,
                excluding: combinedExclusions,
                keyOf: { $0.sentenceKey },
                promptKeyOf: { $0.promptKey },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 19
            ) ?? selectBest(
                from: trapPool,
                excluding: usedTraps,
                keyOf: { $0.sentenceKey },
                promptKeyOf: { $0.promptKey },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 19
            )
            if let chosen {
                usedTraps.insert(chosen.sentenceKey)
                usedSentences.insert(chosen.sentenceKey)
                return chosen.exercise
            }
            let langName = LearningLanguage.from(topic.languageId).name
            return SpotTheTrapExercise(
                prompt: "Spot the natural \(langName) sentence",
                naturalSentence: topic.guidebook.trapRight,
                trapSentence: topic.guidebook.trapWrong,
                explanation: topic.guidebook.trapReason
            )
        }

        func pickVocabBatch(count: Int, slotOffset: Int, preferAIRound: Bool) -> [MatchBlitzPair] {
            let prefix = "\(idPrefix)-vm\(slotOffset)"
            if preferAIRound, let aiPairs = aiRound?.matchPairs, aiPairs.count >= count {
                let batch = Array(aiPairs.prefix(count))
                for p in batch { usedVocabTerms.insert(normalizeSentence(p.german)) }
                return batch.enumerated().map { idx, p in
                    MatchBlitzPair(id: "\(prefix)-p\(idx)", german: p.german, english: p.english)
                }
            }

            let ordered = rankVocabCandidates(
                vocabPool,
                excludingTerms: usedVocabTerms,
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 37
            )

            var chosen: [VocabCandidate] = []
            var batchTargets = Set<String>()
            var batchEnglish = Set<String>()

            func appendFrom(_ list: [VocabCandidate]) {
                for item in list where chosen.count < count {
                    let engKey = normalizeSentence(item.english)
                    guard !item.termKey.isEmpty, !engKey.isEmpty,
                          batchTargets.insert(item.termKey).inserted,
                          batchEnglish.insert(engKey).inserted else { continue }
                    chosen.append(item)
                }
            }

            appendFrom(ordered)
            if chosen.count < count {
                let fallback = rankVocabCandidates(
                    vocabPool,
                    excludingTerms: [],
                    recentRank: recentRank,
                    seed: deckSeed + slotOffset * 41
                )
                appendFrom(fallback)
            }

            for item in chosen {
                usedVocabTerms.insert(item.termKey)
            }

            if chosen.isEmpty {
                return Array(topic.matchPairs.prefix(count))
            }
            return chosen.enumerated().map { idx, item in
                MatchBlitzPair(id: "\(prefix)-p\(idx)", german: item.target, english: item.english)
            }
        }

        func pickStoryContinuation(slotOffset: Int) -> StoryContinuationExercise {
            let chosen = selectBest(
                from: storyPool,
                excluding: usedSentences,
                keyOf: { $0.replyKey },
                promptKeyOf: { $0.promptKey },
                tierOf: { $0.tier },
                recentRank: recentRank,
                seed: deckSeed + slotOffset * 29
            )
            if let chosen {
                usedSentences.insert(chosen.replyKey)
                return chosen.exercise
            }
            let ex = buildStoryContinuation(topic: topic, step: step, variantOffset: rotation + slotOffset)
            if ex.choices.indices.contains(ex.correctIndex) {
                usedSentences.insert(normalizeSentence(ex.choices[ex.correctIndex]))
            }
            return ex
        }

        var rawCards: [PlayActivityCard]
        switch step {
        case 1:
            // 1/3 Learn — 6 scaffolded, non-repeating cards
            if kind == .vocabBlitz {
                let c1 = pickNewWord(slotOffset: 1)
                let c2 = pickVocabBatch(count: 5, slotOffset: 2, preferAIRound: true)
                let c3 = pickTapWhatYouHear(slotOffset: 3, preferAIRound: false)
                let c4 = pickFillInTheBlank(slotOffset: 4)
                let c5 = pickVocabBatch(count: 5, slotOffset: 5, preferAIRound: false)
                let c6 = pickTranslate(slotOffset: 6)
                rawCards = [
                    .newWordIntro(id: "\(idPrefix)-c1", exercise: c1),
                    .vocabMatch(id: "\(idPrefix)-c2", pairs: c2, audioOnlyLeft: false),
                    .tapWhatYouHear(id: "\(idPrefix)-c3", exercise: c3),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: c4),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: c5, audioOnlyLeft: false),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: c6, preferKeyboard: false)
                ]
            } else {
                let c1 = pickNewWord(slotOffset: 1)
                let c2 = pickChat(slotOffset: 2)
                let c3 = pickTapWhatYouHear(slotOffset: 3, preferAIRound: kind == .audioCloze)
                let c4 = pickFillInTheBlank(slotOffset: 4)
                let c5 = pickVocabBatch(count: 4, slotOffset: 5, preferAIRound: false)
                let c6 = pickTranslate(slotOffset: 6, preferAIRound: kind == .sentenceBuilder)
                rawCards = [
                    .newWordIntro(id: "\(idPrefix)-c1", exercise: c1),
                    .completeChat(id: "\(idPrefix)-c2", exercise: c2),
                    .tapWhatYouHear(id: "\(idPrefix)-c3", exercise: c3),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: c4),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: c5, audioOnlyLeft: false),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: c6, preferKeyboard: false)
                ]
            }

        case 2:
            // 2/3 Practice — 6 fresh variation cards (Audio-Only Match + Spot the Trap)
            if kind == .vocabBlitz {
                let c1 = pickVocabBatch(count: 5, slotOffset: 1, preferAIRound: true)
                let c2 = pickTapWhatYouHear(slotOffset: 2, preferAIRound: false)
                let c3 = pickTrap(slotOffset: 3, preferAIRound: true)
                let c4 = pickVocabBatch(count: 4, slotOffset: 4, preferAIRound: false)
                let c5 = pickFillInTheBlank(slotOffset: 5)
                let c6 = pickTranslate(slotOffset: 6)
                rawCards = [
                    .vocabMatch(id: "\(idPrefix)-c1", pairs: c1, audioOnlyLeft: false),
                    .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: c2),
                    .spotTheTrap(id: "\(idPrefix)-c3", exercise: c3),
                    .vocabMatch(id: "\(idPrefix)-c4", pairs: c4, audioOnlyLeft: true),
                    .fillInTheBlank(id: "\(idPrefix)-c5", exercise: c5),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: c6, preferKeyboard: false)
                ]
            } else {
                let c1 = pickChat(slotOffset: 1)
                let c2 = pickTapWhatYouHear(slotOffset: 2, preferAIRound: kind == .audioCloze)
                let c3 = pickTrap(slotOffset: 3, preferAIRound: true)
                let c4 = pickFillInTheBlank(slotOffset: 4)
                let c5 = pickVocabBatch(count: 4, slotOffset: 5, preferAIRound: false)
                let c6 = pickTranslate(slotOffset: 6, preferAIRound: kind == .sentenceBuilder)
                rawCards = [
                    .completeChat(id: "\(idPrefix)-c1", exercise: c1),
                    .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: c2),
                    .spotTheTrap(id: "\(idPrefix)-c3", exercise: c3),
                    .fillInTheBlank(id: "\(idPrefix)-c4", exercise: c4),
                    .vocabMatch(id: "\(idPrefix)-c5", pairs: c5, audioOnlyLeft: true),
                    .translateToTarget(id: "\(idPrefix)-c6", exercise: c6, preferKeyboard: false)
                ]
            }

        default:
            // 3/3 Master (Gold) — 8 distinct cards ending with active production
            let c1 = pickChat(slotOffset: 1)
            let c2 = pickTapWhatYouHear(slotOffset: 2, preferAIRound: kind == .audioCloze)
            let c3 = pickTrap(slotOffset: 3, preferAIRound: true)
            let c4 = pickFillInTheBlank(slotOffset: 4)
            let c5 = pickStoryContinuation(slotOffset: 5)
            let c6 = pickVocabBatch(count: 4, slotOffset: 6, preferAIRound: kind == .vocabBlitz)
            let c7 = pickTranslate(slotOffset: 7, preferAIRound: kind == .sentenceBuilder)
            let c8 = pickActiveTypeIt(slotOffset: 8)
            rawCards = [
                .completeChat(id: "\(idPrefix)-c1", exercise: c1),
                .tapWhatYouHear(id: "\(idPrefix)-c2", exercise: c2),
                .spotTheTrap(id: "\(idPrefix)-c3", exercise: c3),
                .fillInTheBlank(id: "\(idPrefix)-c4", exercise: c4),
                .storyContinuation(id: "\(idPrefix)-c5", exercise: c5),
                .vocabMatch(id: "\(idPrefix)-c6", pairs: c6, audioOnlyLeft: true),
                .translateToTarget(id: "\(idPrefix)-c7", exercise: c7, preferKeyboard: true),
                .activeTypeIt(id: "\(idPrefix)-c8", exercise: c8)
            ]
        }

        // Apply "Can't listen now" (15-min mute) automatic substitution with fresh non-repeating cards
        if isListeningMuted {
            rawCards = rawCards.enumerated().map { idx, card in
                switch card {
                case .tapWhatYouHear(let id, _):
                    return idx % 2 == 0
                        ? .fillInTheBlank(id: id, exercise: pickFillInTheBlank(slotOffset: 20 + idx))
                        : .completeChat(id: id, exercise: pickChat(slotOffset: 20 + idx))
                case .vocabMatch(let id, let pairs, true):
                    return .vocabMatch(id: id, pairs: pairs, audioOnlyLeft: false)
                case .listenPickMeaning(let id, _), .audioCloze(let id, _):
                    return .fillInTheBlank(id: id, exercise: pickFillInTheBlank(slotOffset: 20 + idx))
                default:
                    return card
                }
            }
        }

        let sourceLabel: String = {
            if let ai = aiRound, !ai.modelLabel.isEmpty { return ai.modelLabel }
            if rotation > 0 { return "Fresh Spiral Remix" }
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
                return phrases[abs(step + variantOffset) % phrases.count]
            }
            return GuidebookPhrase(
                german: topic.builder.spokenGerman,
                english: topic.builder.promptEnglish,
                grammarNote: topic.guidebook.trapReason
            )
        }()
        return buildNewWordIntro(
            topic: topic,
            targetSentence: chosen.german,
            englishMeaning: chosen.english,
            grammarTip: chosen.grammarNote,
            step: step,
            variantOffset: variantOffset
        )
    }

    public static func buildNewWordIntro(
        topic: PlayTopicUnit,
        targetSentence: String,
        englishMeaning: String,
        grammarTip: String,
        step: Int,
        variantOffset: Int
    ) -> NewWordIntroExercise {
        let glossMap = buildTopicGlossMap(for: topic)
        let tokens = buildAnnotatedTokens(sentence: targetSentence, languageId: topic.languageId, glossMap: glossMap)
        let expectedEnglish = tokenizeEnglish(englishMeaning)
        let englishDistractors = buildEnglishDistractors(for: topic, excluding: expectedEnglish, seed: "\(topic.id)-nw-\(variantOffset)")
        let bank = deterministicShuffle(expectedEnglish + englishDistractors, seed: "\(topic.id)-nwb-\(step)-\(variantOffset)")

        return NewWordIntroExercise(
            tokens: tokens,
            spokenTarget: targetSentence,
            expectedEnglishTokens: expectedEnglish,
            wordBank: bank,
            meaning: englishMeaning,
            grammarTip: grammarTip.isEmpty ? topic.guidebook.trapReason : grammarTip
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

    // MARK: - Tiered Anti-Repetition Pool Builders & Rankers

    private static func normalizeSentence(_ raw: String) -> String {
        raw.lowercased()
            .trimmingCharacters(in: .whitespacesAndNewlines)
            .trimmingCharacters(in: .punctuationCharacters)
            .replacingOccurrences(of: "\\s+", with: " ", options: .regularExpression)
    }

    private static func orderedSiblingTopics(
        for topic: PlayTopicUnit,
        in levelTopics: [PlayTopicUnit]
    ) -> [PlayTopicUnit] {
        let others = levelTopics.filter { $0.id != topic.id }
        let earlier = others.filter { $0.topicNumber < topic.topicNumber }
            .sorted { $0.topicNumber > $1.topicNumber }
        let later = others.filter { $0.topicNumber > topic.topicNumber }
            .sorted { $0.topicNumber < $1.topicNumber }
        return earlier + later
    }

    private static func orderedCourseModules(
        for topic: PlayTopicUnit,
        in course: IntensiveCourse?
    ) -> (matched: CourseModule?, others: [CourseModule]) {
        guard let modules = course?.modules, !modules.isEmpty else { return (nil, []) }
        let matchedIdx = min(modules.count - 1, max(0, (topic.topicNumber - 1) / 2))
        let matched = modules[matchedIdx]
        var others: [CourseModule] = []
        for offset in 1..<modules.count {
            if matchedIdx - offset >= 0 { others.append(modules[matchedIdx - offset]) }
            if matchedIdx + offset < modules.count { others.append(modules[matchedIdx + offset]) }
        }
        return (matched, others)
    }

    private static func buildSentencePool(
        topic: PlayTopicUnit,
        curated: PlayVariationBank.CuratedTopicExtras,
        aiRound: PlayAIRemixRound?,
        matchedModule: CourseModule?,
        otherModules: [CourseModule],
        siblingTopics: [PlayTopicUnit]
    ) -> [SentenceCandidate] {
        var result: [SentenceCandidate] = []
        var seen = Set<String>()

        func add(_ target: String, _ english: String, note: String, tier: Int) {
            let t = target.trimmingCharacters(in: .whitespacesAndNewlines)
            let e = english.trimmingCharacters(in: .whitespacesAndNewlines)
            let tokens = tokenizeSentence(t, languageId: topic.languageId)
            guard !t.isEmpty, !e.isEmpty, tokens.count >= 2 else { return }
            let key = normalizeSentence(t)
            guard !key.isEmpty, seen.insert(key).inserted else { return }
            result.append(SentenceCandidate(target: t, english: e, note: note, tier: tier, normKey: key))
        }

        // Tier 0: Current topic core, guidebook phrases, curated variation packs, and story lines
        if let aiC = aiRound?.cloze {
            add(aiC.spokenGerman, aiC.translation, note: topic.guidebook.conceptHeading, tier: 0)
        }
        if let aiB = aiRound?.builder {
            add(aiB.spokenGerman, aiB.promptEnglish, note: aiB.grammarTip, tier: 0)
        }
        for p in topic.guidebook.phrases {
            add(p.german, p.english, note: p.grammarNote.isEmpty ? topic.guidebook.conceptHeading : p.grammarNote, tier: 0)
        }
        add(topic.builder.spokenGerman, topic.builder.promptEnglish, note: topic.builder.grammarTip, tier: 0)
        add(topic.cloze.spokenGerman, topic.cloze.translation, note: topic.guidebook.conceptHeading, tier: 0)
        for s in curated.sentences {
            add(s.target, s.english, note: s.note, tier: 0)
        }
        for c in curated.clozes {
            add(c.spokenGerman, c.translation, note: topic.guidebook.conceptHeading, tier: 0)
        }
        for b in curated.builders {
            add(b.spokenGerman, b.promptEnglish, note: b.grammarTip, tier: 0)
        }
        for step in topic.story.steps {
            if let line = step.line, let gloss = step.gloss, !gloss.isEmpty {
                add(line, gloss, note: topic.story.title, tier: 0)
            }
            if let right = step.options.first(where: { $0.isCorrect }), !right.feedback.isEmpty {
                add(right.text, right.feedback, note: topic.story.title, tier: 0)
            }
        }

        // Tier 1: Matched CEFR course module verified examples & vocab usage sentences
        if let mod = matchedModule, let lesson = mod.lesson {
            for sec in lesson.sections {
                for ex in sec.examples {
                    add(ex.target, ex.translation, note: sec.heading, tier: 1)
                }
            }
            for vc in lesson.vocabCards {
                if let note = vc.exampleNote, !note.isEmpty {
                    add(vc.example, note, note: "\(vc.term) — \(vc.meaning)", tier: 1)
                }
            }
        }

        // Tier 2: Spiral review from earlier/adjacent topics in the same CEFR level & course modules
        for sib in siblingTopics.prefix(4) {
            add(sib.builder.spokenGerman, sib.builder.promptEnglish, note: "Review · \(sib.title)", tier: 2)
            add(sib.cloze.spokenGerman, sib.cloze.translation, note: "Review · \(sib.title)", tier: 2)
            for p in sib.guidebook.phrases.prefix(2) {
                add(p.german, p.english, note: "Review · \(sib.title)", tier: 2)
            }
        }
        for mod in otherModules.prefix(2) {
            guard let lesson = mod.lesson else { continue }
            for sec in lesson.sections {
                for ex in sec.examples.prefix(2) {
                    add(ex.target, ex.translation, note: "Review · \(mod.title)", tier: 2)
                }
            }
            for vc in lesson.vocabCards.prefix(3) {
                if let note = vc.exampleNote, !note.isEmpty {
                    add(vc.example, note, note: "Review · \(vc.term)", tier: 2)
                }
            }
        }

        return result
    }

    private static func buildVocabPool(
        topic: PlayTopicUnit,
        curated: PlayVariationBank.CuratedTopicExtras,
        aiRound: PlayAIRemixRound?,
        matchedModule: CourseModule?,
        otherModules: [CourseModule],
        siblingTopics: [PlayTopicUnit]
    ) -> [VocabCandidate] {
        var result: [VocabCandidate] = []
        var seen = Set<String>()

        func add(_ target: String, _ english: String, tier: Int) {
            let t = target.trimmingCharacters(in: .whitespacesAndNewlines)
            let e = english.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !t.isEmpty, !e.isEmpty else { return }
            let key = normalizeSentence(t)
            guard !key.isEmpty, seen.insert(key).inserted else { return }
            result.append(VocabCandidate(target: t, english: e, tier: tier, termKey: key))
        }

        for p in aiRound?.matchPairs ?? [] { add(p.german, p.english, tier: 0) }
        for p in topic.matchPairs { add(p.german, p.english, tier: 0) }
        for (t, e) in curated.vocabPairs { add(t, e, tier: 0) }
        for phrase in topic.guidebook.phrases where phrase.german.count <= 34 {
            add(phrase.german, phrase.english, tier: 0)
        }

        if let mod = matchedModule, let lesson = mod.lesson {
            for vc in lesson.vocabCards { add(vc.term, vc.meaning, tier: 1) }
        }

        for sib in siblingTopics.prefix(4) {
            for p in sib.matchPairs { add(p.german, p.english, tier: 2) }
        }
        for mod in otherModules.prefix(3) {
            for vc in mod.lesson?.vocabCards ?? [] { add(vc.term, vc.meaning, tier: 2) }
        }

        return result
    }

    private static func buildBuilderPool(
        topic: PlayTopicUnit,
        curated: PlayVariationBank.CuratedTopicExtras,
        aiRound: PlayAIRemixRound?,
        sentencePool: [SentenceCandidate],
        distractorTokens: [String]
    ) -> [BuilderCandidate] {
        var result: [BuilderCandidate] = []
        var seen = Set<String>()

        func appendBuilder(_ ex: SentenceBuilderExercise, tier: Int) {
            let key = normalizeSentence(ex.spokenGerman)
            guard !key.isEmpty, ex.targetTokens.count >= 2, seen.insert(key).inserted else { return }
            result.append(BuilderCandidate(exercise: ex, tier: tier, sentenceKey: key))
        }

        if let ai = aiRound?.builder { appendBuilder(ai, tier: 0) }
        appendBuilder(topic.builder, tier: 0)
        for b in curated.builders { appendBuilder(b, tier: 0) }

        for s in sentencePool where !seen.contains(s.normKey) {
            let tokens = tokenizeSentence(s.target, languageId: topic.languageId)
            guard tokens.count >= 2, tokens.count <= 11 else { continue }
            if let built = AIPlayContentService.validateAndRepairSentenceBuilder(
                targetSentence: s.target,
                promptEnglish: s.english,
                grammarTip: s.note.isEmpty ? topic.builder.grammarTip : s.note,
                targetTokens: [],
                distractors: topic.builder.distractors,
                fallbackDistractors: distractorTokens,
                focusWordIndex: min(1, tokens.count - 1),
                wordGlosses: topic.builder.wordGlosses,
                fallbackTip: topic.builder.grammarTip,
                languageId: topic.languageId
            ) {
                appendBuilder(built, tier: s.tier)
            }
        }
        return result
    }

    private static func buildTrapPool(
        topic: PlayTopicUnit,
        curated: PlayVariationBank.CuratedTopicExtras,
        aiRound: PlayAIRemixRound?,
        matchedModule: CourseModule?,
        otherModules: [CourseModule],
        siblingTopics: [PlayTopicUnit]
    ) -> [TrapCandidate] {
        var result: [TrapCandidate] = []
        var seen = Set<String>()
        let langName = LearningLanguage.from(topic.languageId).name
        let isNonEnglish = LearningLanguage.normalize(topic.languageId) != "english"

        func appendTrap(_ ex: SpotTheTrapExercise, tier: Int) {
            let nat = ex.naturalSentence.trimmingCharacters(in: .whitespacesAndNewlines)
            let trp = ex.trapSentence.trimmingCharacters(in: .whitespacesAndNewlines)
            guard !nat.isEmpty, !trp.isEmpty, normalizeSentence(nat) != normalizeSentence(trp) else { return }
            if isNonEnglish,
               (NativeAudioEngine.isPredominantlyEnglish(nat, targetLanguageId: topic.languageId)
                || NativeAudioEngine.isPredominantlyEnglish(trp, targetLanguageId: topic.languageId)) {
                return
            }
            let key = normalizeSentence(nat)
            guard seen.insert(key).inserted else { return }
            result.append(TrapCandidate(exercise: ex, tier: tier, sentenceKey: key, promptKey: "trap::\(key)"))
        }

        func appendStoryTraps(from t: PlayTopicUnit, tier: Int) {
            for step in t.story.steps where !step.options.isEmpty {
                if let right = step.options.first(where: { $0.isCorrect }),
                   let wrong = step.options.first(where: { !$0.isCorrect }) {
                    appendTrap(
                        SpotTheTrapExercise(
                            prompt: step.choicePrompt ?? "Spot the natural \(langName) sentence",
                            naturalSentence: right.text,
                            trapSentence: wrong.text,
                            explanation: right.feedback.isEmpty ? t.guidebook.trapReason : right.feedback
                        ),
                        tier: tier
                    )
                }
            }
        }

        func appendModulePracticeTraps(from mod: CourseModule, tier: Int) {
            for q in mod.lesson?.practiceQuestions ?? [] {
                guard q.passage == nil, q.audioScript == nil,
                      q.options.indices.contains(q.correctIndex) else { continue }
                let right = q.options[q.correctIndex].trimmingCharacters(in: .whitespacesAndNewlines)
                guard right.count >= 6 else { continue }
                if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(right, targetLanguageId: topic.languageId) {
                    continue
                }
                for (idx, opt) in q.options.enumerated() where idx != q.correctIndex {
                    let wrong = opt.trimmingCharacters(in: .whitespacesAndNewlines)
                    guard wrong.count >= 6 else { continue }
                    if isNonEnglish && NativeAudioEngine.isPredominantlyEnglish(wrong, targetLanguageId: topic.languageId) {
                        continue
                    }
                    appendTrap(
                        SpotTheTrapExercise(
                            prompt: q.prompt,
                            naturalSentence: right,
                            trapSentence: wrong,
                            explanation: q.explanation
                        ),
                        tier: tier
                    )
                    break
                }
            }
        }

        if let aiTrap = aiRound?.mixPack?.trap { appendTrap(aiTrap, tier: 0) }
        appendTrap(
            SpotTheTrapExercise(
                prompt: "Spot the natural \(langName) sentence",
                naturalSentence: topic.guidebook.trapRight,
                trapSentence: topic.guidebook.trapWrong,
                explanation: topic.guidebook.trapReason
            ),
            tier: 0
        )
        for tr in curated.traps { appendTrap(tr, tier: 0) }
        appendStoryTraps(from: topic, tier: 0)

        if let mod = matchedModule {
            appendModulePracticeTraps(from: mod, tier: 1)
        }

        for sib in siblingTopics.prefix(4) {
            appendTrap(
                SpotTheTrapExercise(
                    prompt: "Review · Spot the natural \(langName) sentence",
                    naturalSentence: sib.guidebook.trapRight,
                    trapSentence: sib.guidebook.trapWrong,
                    explanation: sib.guidebook.trapReason
                ),
                tier: 2
            )
            appendStoryTraps(from: sib, tier: 2)
        }
        for mod in otherModules.prefix(2) {
            appendModulePracticeTraps(from: mod, tier: 2)
        }

        return result
    }

    private static func buildChatPool(
        topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int,
        sentencePool: [SentenceCandidate],
        siblingTopics: [PlayTopicUnit]
    ) -> [ChatCandidate] {
        var result: [ChatCandidate] = []
        var seen = Set<String>()

        func appendChat(_ ex: CompleteChatExercise, tier: Int) {
            guard ex.choices.indices.contains(ex.correctIndex) else { return }
            let reply = ex.choices[ex.correctIndex]
            let replyKey = normalizeSentence(reply)
            let incomingKey = normalizeSentence(ex.incomingLine)
            guard !replyKey.isEmpty, seen.insert("\(incomingKey)|\(replyKey)").inserted else { return }
            result.append(
                ChatCandidate(
                    exercise: ex,
                    tier: tier,
                    replyKey: replyKey,
                    promptKey: "chat::\(incomingKey)|\(replyKey)"
                )
            )
        }

        func appendStoryChats(from story: StoryEpisodeExercise, fallbackTopic: PlayTopicUnit, tier: Int, salt: Int) {
            var lastSpeaker = "Tutor"
            var lastLine = fallbackTopic.guidebook.phrases.first?.german ?? fallbackTopic.builder.spokenGerman
            for (idx, s) in story.steps.enumerated() {
                if let line = s.line, !line.isEmpty {
                    lastSpeaker = s.speaker ?? lastSpeaker
                    lastLine = line
                } else if !s.options.isEmpty,
                          let correctOpt = s.options.first(where: { $0.isCorrect }) {
                    var rawChoices = s.options.map(\.text)
                    if rawChoices.count < 3 {
                        let extra = fallbackTopic.guidebook.trapWrong
                        if !extra.isEmpty && !rawChoices.contains(extra) {
                            rawChoices.append(extra)
                        }
                    }
                    let shuffled = deterministicShuffle(Array(rawChoices.prefix(3)), seed: "\(fallbackTopic.id)-chat-\(idx)-\(salt)")
                    let correctIdx = shuffled.firstIndex(of: correctOpt.text) ?? 0
                    appendChat(
                        CompleteChatExercise(
                            speakerName: lastSpeaker,
                            incomingLine: lastLine,
                            choices: shuffled,
                            correctIndex: correctIdx,
                            meaning: correctOpt.feedback.isEmpty ? fallbackTopic.builder.promptEnglish : correctOpt.feedback,
                            grammarTip: fallbackTopic.guidebook.trapReason
                        ),
                        tier: tier
                    )
                }
            }
        }

        // Tier 0: Current topic core story + variation stories
        appendStoryChats(from: topic.story, fallbackTopic: topic, tier: 0, salt: variantOffset)
        for vStep in [2, 3] {
            if let vStory = PlayVariationBank.shared.variationRound(
                for: topic,
                kind: .storyEpisode,
                subStep: vStep,
                variantOffset: variantOffset + vStep
            ).story {
                appendStoryChats(from: vStory, fallbackTopic: topic, tier: 0, salt: variantOffset + vStep)
            }
        }

        // Tier 1/2: Sibling stories for spiral review when current topic chats have been seen
        for (idx, sib) in siblingTopics.prefix(3).enumerated() {
            appendStoryChats(from: sib.story, fallbackTopic: sib, tier: 2, salt: variantOffset + idx + 10)
        }

        // Guaranteed fallback chat from topic phrases if story lacked choice steps
        if result.isEmpty {
            appendChat(buildCompleteChat(topic: topic, step: step, variantOffset: variantOffset), tier: 0)
        } else if result.count < 2, sentencePool.count >= 2 {
            let p0 = sentencePool[0]
            let p1 = sentencePool[1]
            let wrong = topic.guidebook.trapWrong.isEmpty ? topic.matchPairs.last?.german ?? "" : topic.guidebook.trapWrong
            let extras = [wrong, sentencePool.dropFirst(2).first?.target ?? ""].filter { !$0.isEmpty && $0 != p1.target }
            let choices = deterministicShuffle([p1.target] + Array(extras.prefix(2)), seed: "\(topic.id)-chatx-\(variantOffset)")
            if choices.count >= 2 {
                appendChat(
                    CompleteChatExercise(
                        speakerName: "Tutor",
                        incomingLine: p0.target,
                        choices: choices,
                        correctIndex: choices.firstIndex(of: p1.target) ?? 0,
                        meaning: p1.english,
                        grammarTip: p1.note
                    ),
                    tier: 1
                )
            }
        }

        return result
    }

    private static func buildStoryContinuationPool(
        topic: PlayTopicUnit,
        step: Int,
        variantOffset: Int,
        siblingTopics: [PlayTopicUnit]
    ) -> [StoryCandidate] {
        var result: [StoryCandidate] = []
        var seen = Set<String>()

        func appendStoryExercises(from story: StoryEpisodeExercise, ownerTopic: PlayTopicUnit, tier: Int, salt: Int) {
            let choiceIndices = story.steps.indices.filter { !story.steps[$0].options.isEmpty }
            for (cIdx, choiceStepIndex) in choiceIndices.enumerated() {
                let cs = story.steps[choiceStepIndex]
                guard let correct = cs.options.first(where: { $0.isCorrect }) else { continue }
                let replyKey = normalizeSentence(correct.text)
                guard !replyKey.isEmpty, seen.insert(replyKey).inserted else { continue }

                let openingLines: [StoryDialogueLine] = story.steps[..<choiceStepIndex]
                    .compactMap { s -> StoryDialogueLine? in
                        guard let line = s.line, !line.isEmpty else { return nil }
                        return StoryDialogueLine(
                            id: s.id,
                            speaker: s.speaker ?? (s.isLearner ? "You" : "Tutor"),
                            isRightSide: s.isLearner,
                            targetText: line,
                            englishGloss: s.gloss ?? ""
                        )
                    }
                    .suffix(2)

                let opening: [StoryDialogueLine] = openingLines.isEmpty
                    ? [
                        StoryDialogueLine(
                            speaker: "Tutor",
                            isRightSide: false,
                            targetText: ownerTopic.guidebook.phrases.first?.german ?? ownerTopic.builder.spokenGerman,
                            englishGloss: ownerTopic.guidebook.phrases.first?.english ?? ownerTopic.builder.promptEnglish
                        )
                    ]
                    : Array(openingLines)

                let closing: StoryDialogueLine? = story.steps.dropFirst(choiceStepIndex + 1).first(where: { !($0.line ?? "").isEmpty }).map { s in
                    StoryDialogueLine(
                        id: s.id,
                        speaker: s.speaker ?? (s.isLearner ? "You" : "Tutor"),
                        isRightSide: s.isLearner,
                        targetText: s.line ?? "",
                        englishGloss: s.gloss ?? ""
                    )
                }

                var rawChoices = cs.options.map(\.text)
                if rawChoices.count < 3 {
                    let extra = ownerTopic.guidebook.trapWrong
                    if !extra.isEmpty && !rawChoices.contains(extra) {
                        rawChoices.append(extra)
                    }
                }
                let shuffled = deterministicShuffle(Array(rawChoices.prefix(3)), seed: "\(ownerTopic.id)-st-\(cIdx)-\(salt)")
                let correctIdx = shuffled.firstIndex(of: correct.text) ?? 0
                let ex = StoryContinuationExercise(
                    episodeTitle: story.title,
                    cityLabel: "\(story.locationTag) · \(ownerTopic.subStage)",
                    openingTurns: opening,
                    question: cs.choicePrompt ?? "How does the conversation continue naturally?",
                    choices: shuffled,
                    correctIndex: correctIdx,
                    closingTurn: closing,
                    meaning: correct.feedback.isEmpty ? ownerTopic.builder.promptEnglish : correct.feedback,
                    grammarTip: ownerTopic.guidebook.trapReason
                )
                let titleKey = normalizeSentence(story.title)
                result.append(
                    StoryCandidate(
                        exercise: ex,
                        tier: tier,
                        replyKey: replyKey,
                        promptKey: "story::\(titleKey)|\(replyKey)"
                    )
                )
            }
        }

        // Tier 0: Current topic core story + variation stories (all choice turns)
        appendStoryExercises(from: topic.story, ownerTopic: topic, tier: 0, salt: variantOffset)
        for vStep in [2, 3] {
            if let vStory = PlayVariationBank.shared.variationRound(
                for: topic,
                kind: .storyEpisode,
                subStep: vStep,
                variantOffset: variantOffset + vStep
            ).story {
                appendStoryExercises(from: vStory, ownerTopic: topic, tier: 0, salt: variantOffset + vStep)
            }
        }

        // Tier 2: Sibling stories for spiral review when current topic story replies were already used
        for (idx, sib) in siblingTopics.prefix(4).enumerated() {
            appendStoryExercises(from: sib.story, ownerTopic: sib, tier: 2, salt: variantOffset + idx + 10)
        }

        return result
    }

    private static func selectBest<T>(
        from items: [T],
        excluding excludedKeys: Set<String>,
        keyOf: (T) -> String,
        promptKeyOf: (T) -> String,
        tierOf: (T) -> Int,
        recentRank: [String: Int],
        seed: Int
    ) -> T? {
        let eligible = items.filter { !excludedKeys.contains(keyOf($0)) }
        let pool = eligible.isEmpty ? items : eligible
        guard !pool.isEmpty else { return nil }

        let indexed = pool.enumerated().map { (idx: $0.offset, item: $0.element) }
        let unseen = indexed.filter { recentRank[promptKeyOf($0.item)] == nil }

        if !unseen.isEmpty {
            let bestTier = unseen.map { tierOf($0.item) }.min() ?? 0
            let tierSlice = unseen.filter { tierOf($0.item) == bestTier }
            let pickIndex = abs(seed) % tierSlice.count
            return tierSlice[pickIndex].item
        }

        let sorted = indexed.sorted { lhs, rhs in
            let lRank = recentRank[promptKeyOf(lhs.item)] ?? -1
            let rRank = recentRank[promptKeyOf(rhs.item)] ?? -1
            if lRank != rRank { return lRank < rRank }
            let lTier = tierOf(lhs.item)
            let rTier = tierOf(rhs.item)
            if lTier != rTier { return lTier < rTier }
            return ((lhs.idx + abs(seed)) % pool.count) < ((rhs.idx + abs(seed)) % pool.count)
        }
        return sorted.first?.item
    }

    private static func rankVocabCandidates(
        _ pool: [VocabCandidate],
        excludingTerms: Set<String>,
        recentRank: [String: Int],
        seed: Int
    ) -> [VocabCandidate] {
        let filtered = pool.filter { !excludingTerms.contains($0.termKey) }
        guard !filtered.isEmpty else { return [] }

        var tier0 = filtered.filter { $0.tier == 0 }
        var tier1 = filtered.filter { $0.tier == 1 }
        var tier2 = filtered.filter { $0.tier >= 2 }

        func rotate(_ arr: inout [VocabCandidate], by offset: Int) {
            guard arr.count > 1 else { return }
            let shift = abs(offset) % arr.count
            arr = Array(arr[shift...]) + Array(arr[..<shift])
        }
        rotate(&tier0, by: seed)
        rotate(&tier1, by: seed + 3)
        rotate(&tier2, by: seed + 7)

        let recentVocabRank: [String: Int] = {
            var map: [String: Int] = [:]
            for (key, rank) in recentRank where key.hasPrefix("vocab::") {
                let raw = String(key.dropFirst("vocab::".count))
                for term in raw.split(separator: "|") {
                    let s = String(term)
                    map[s] = max(map[s] ?? -1, rank)
                }
            }
            return map
        }()

        let combined = tier0 + tier1 + tier2
        let unseen = combined.filter { recentVocabRank[$0.termKey] == nil }
        let seen = combined
            .filter { recentVocabRank[$0.termKey] != nil }
            .sorted { (recentVocabRank[$0.termKey] ?? -1) < (recentVocabRank[$1.termKey] ?? -1) }
        return unseen + seen
    }
}
