import XCTest
@testable import LinguaVerveCore

private final class MockPlayAIHTTPTransport: AIHTTPTransport, @unchecked Sendable {
    var queuedResponses: [Result<String, Error>]
    private let lock = NSLock()

    init(responses: [Result<String, Error>]) {
        self.queuedResponses = responses
    }

    func data(for request: URLRequest) async throws -> (Data, URLResponse) {
        let next: Result<String, Error> = {
            lock.lock()
            defer { lock.unlock() }
            if queuedResponses.isEmpty {
                return .failure(URLError(.cannotConnectToHost))
            }
            return queuedResponses.removeFirst()
        }()

        let url = request.url ?? URL(string: "https://api.openai.com/v1/chat/completions")!
        switch next {
        case .success(let content):
            let payload: [String: Any] = [
                "choices": [
                    ["message": ["role": "assistant", "content": content]]
                ]
            ]
            let data = try JSONSerialization.data(withJSONObject: payload)
            let response = HTTPURLResponse(url: url, statusCode: 200, httpVersion: nil, headerFields: nil)!
            return (data, response)
        case .failure(let error):
            throw error
        }
    }
}

final class AIPlayContentTests: XCTestCase {

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.aiplay.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return CurriculumStore(defaults: defaults)
    }

    private func makeReadyOpenAIConfig() -> AIProviderConfig {
        var cfg = AIProviderConfig(
            provider: .openai,
            endpoint: "https://api.openai.com/v1/chat/completions",
            model: "gpt-4o-mini",
            apiKey: "test-key-not-secret"
        )
        cfg.enabled = true
        return cfg
    }

    func testPlayCatalogServiceProduces288ValidTopicsAcrossAllFourLanguages() {
        let store = makeIsolatedStore()
        let languages = ["german", "english", "french", "japanese"]
        var totalTopics = 0
        var allTopicIds = Set<String>()

        for lang in languages {
            for level in CEFRLevel.allCases {
                let topics = store.playTopics(for: level, languageId: lang)
                XCTAssertEqual(topics.count, 12, "Expected 12 topics for \(lang) \(level.rawValue)")
                for topic in topics {
                    totalTopics += 1
                    XCTAssertTrue(allTopicIds.insert(topic.id).inserted, "Duplicate topic ID \(topic.id)")
                    XCTAssertEqual(topic.languageId, lang)
                    XCTAssertEqual(topic.lessons.count, 6)
                    XCTAssertFalse(topic.guidebook.plainExplanation.isEmpty)
                    XCTAssertFalse(topic.guidebook.phrases.isEmpty)

                    // Audio Cloze invariant
                    let blankCount = topic.cloze.tokens.filter { $0 == nil }.count
                    XCTAssertGreaterThanOrEqual(blankCount, 1, "Missing cloze blank in \(topic.id)")
                    XCTAssertEqual(blankCount, topic.cloze.answers.count, "Cloze blank/answer mismatch in \(topic.id)")

                    // Sentence Builder invariant
                    XCTAssertGreaterThanOrEqual(topic.builder.targetTokens.count, 1, "Empty builder in \(topic.id)")

                    // Vocab Blitz invariant
                    XCTAssertGreaterThanOrEqual(topic.matchPairs.count, 5, "Too few blitz pairs in \(topic.id)")

                    // Story Episode choice invariant
                    let choiceSteps = topic.story.steps.filter { !$0.options.isEmpty }
                    XCTAssertFalse(choiceSteps.isEmpty, "Story missing choice step in \(topic.id)")
                    for step in choiceSteps {
                        XCTAssertEqual(step.options.filter(\.isCorrect).count, 1, "Story choice must have strictly 1 correct option in \(topic.id)")
                    }

                    // Boss Quest invariant
                    XCTAssertEqual(topic.bossQuest.objectives.count, 3, "Boss quest must have 3 objectives in \(topic.id)")
                }
            }
        }

        XCTAssertEqual(totalTopics, 288)
    }

    func testJapaneseTokenizerProducesPlayableBunsetsuTilesAndRoundTrips() {
        let sentence = "私は東京の駅で切符を買いました。"
        let tiles = PlayTextTokenizer.tokenize(sentence, languageId: "japanese")
        XCTAssertGreaterThanOrEqual(tiles.count, 3)
        XCTAssertLessThanOrEqual(tiles.count, 9)
        XCTAssertEqual(PlayTextTokenizer.join(tiles, languageId: "japanese"), sentence)
    }

    func testDeterministicValidatorsAutoRepairMalformedLLMOutputs() {
        // 1. Audio Cloze repair when LLM provides non-verbatim answer
        let repairedCloze = AIPlayContentService.validateAndRepairAudioCloze(
            spokenText: "**Partner:** Heute fahre ich mit dem Zug nach München.",
            translation: "Today I am taking the train to Munich.",
            answers: ["NON_EXISTENT_WORD"],
            distractors: ["Bus", "Auto", "Flugzeug"],
            languageId: "german"
        )
        XCTAssertNotNil(repairedCloze)
        if let cloze = repairedCloze {
            XCTAssertFalse(cloze.spokenGerman.contains("**"))
            XCTAssertEqual(cloze.tokens.filter { $0 == nil }.count, cloze.answers.count)
            XCTAssertGreaterThanOrEqual(cloze.answers.count, 1)
            for ans in cloze.answers {
                XCTAssertTrue(cloze.options.contains(ans))
            }
        }

        // 2. Sentence Builder auto-chunks unspaced Japanese & removes colliding distractors
        let repairedBuilder = AIPlayContentService.validateAndRepairSentenceBuilder(
            promptEnglish: "I bought a ticket at Tokyo station.",
            grammarTip: "Place particle で marks location of action.",
            targetTokens: ["私は東京の駅で切符を買いました。"],
            distractors: ["私は", "ホテル"],
            focusWordIndex: 99,
            wordGlosses: ["切符": "ticket"],
            fallbackTip: "Fallback",
            languageId: "japanese"
        )
        XCTAssertNotNil(repairedBuilder)
        if let builder = repairedBuilder {
            XCTAssertGreaterThanOrEqual(builder.targetTokens.count, 3)
            XCTAssertEqual(builder.spokenGerman, "私は東京の駅で切符を買いました。")
            XCTAssertLessThan(builder.focusWordIndex, builder.targetTokens.count)
            XCTAssertFalse(builder.distractors.contains { d in builder.targetTokens.contains(d) })
        }

        // 3. Vocab Blitz deduplicates collisions and requires >= 5 unique pairs
        let validBlitz = AIPlayContentService.validateAndRepairVocabBlitz(
            rawPairs: [
                ("der Bahnhof", "train station"),
                ("der Bahnhof", "station duplicate"),
                ("das Gleis", "platform"),
                ("die Fahrkarte", "ticket"),
                ("abfahren", "to depart"),
                ("ankommen", "to arrive"),
                ("umsteigen", "to transfer")
            ],
            idPrefix: "test-blitz"
        )
        XCTAssertEqual(validBlitz?.count, 6)

        let tooShortBlitz = AIPlayContentService.validateAndRepairVocabBlitz(
            rawPairs: [("a", "1"), ("b", "2")],
            idPrefix: "short"
        )
        XCTAssertNil(tooShortBlitz)
    }

    func testAIPlayContentServiceGeneratesValidatedRemixRoundsAndGuidebookPhrases() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "french").first)

        let clozeJSON = """
        ```json
        {
          "spokenText": "Bonjour, je prends un café au lait s'il vous plaît.",
          "translation": "Hello, I'll have a coffee with milk please.",
          "answers": ["prends", "café"],
          "distractors": ["mange", "thé", "eau"],
        }
        ```
        """
        let builderJSON = """
        {
          "promptEnglish": "We live in Lyon with a friend.",
          "grammarTip": "Use 'nous habitons à' before a city.",
          "targetTokens": ["Nous", "habitons", "à", "Lyon", "avec", "un", "ami."],
          "distractors": ["habite", "dans"],
          "focusWordIndex": 1,
          "wordGlosses": {"habitons": "live (we)", "avec": "with"}
        }
        """
        let phrasesJSON = """
        {
          "phrases": [
            {"target": "Bonjour, je m'appelle Claire.", "english": "Hello, my name is Claire.", "grammarNote": "Reflexive s'appeler"},
            {"target": "Je travaille à Paris.", "english": "I work in Paris.", "grammarNote": "Preposition à + city"},
            {"target": "Enchanté de vous rencontrer.", "english": "Pleased to meet you.", "grammarNote": "Polite vous register"}
          ]
        }
        """

        let transport = MockPlayAIHTTPTransport(responses: [
            .success(clozeJSON),
            .success(builderJSON),
            .success(phrasesJSON)
        ])
        let service = AIPlayContentService(aiClient: AIClientService(transport: transport))
        let config = makeReadyOpenAIConfig()

        let clozeRound = try await service.generateRemixRound(config: config, topic: topic, kind: .audioCloze, vibe: .travel)
        XCTAssertEqual(clozeRound.languageId, "french")
        XCTAssertEqual(clozeRound.cloze?.answers.count, 2)
        XCTAssertEqual(clozeRound.cloze?.tokens.filter { $0 == nil }.count, 2)

        let builderRound = try await service.generateRemixRound(config: config, topic: topic, kind: .sentenceBuilder, vibe: .everyday)
        XCTAssertEqual(builderRound.builder?.targetTokens.count, 7)
        XCTAssertEqual(builderRound.builder?.spokenGerman, "Nous habitons à Lyon avec un ami.")

        let phrases = try await service.generateGuidebookPhrases(config: config, topic: topic, contextHint: "Café in Paris")
        XCTAssertEqual(phrases.count, 3)
        XCTAssertEqual(phrases[0].german, "Bonjour, je m'appelle Claire.")
    }

    func testLiveBossQuestSemanticEvaluationAndOfflineFallback() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)
        let firstObjId = try XCTUnwrap(topic.bossQuest.objectives.first?.id)

        let aiTurnJSON = """
        {
          "npcReply": "Partner: Guten Tag! Schön, Sie kennenzulernen. Woher kommen Sie?",
          "npcReplyGloss": "Good day! Nice to meet you. Where are you from?",
          "satisfiedObjectiveIds": ["\(firstObjId)", "invalid-id-ignored"],
          "microFeedback": "Great polite greeting! Watch verb position in follow-ups.",
          "correctedLearnerInput": "Guten Tag, ich heiße Alex."
        }
        """

        let transport = MockPlayAIHTTPTransport(responses: [
            .success(aiTurnJSON),
            .failure(URLError(.timedOut)),
            .failure(URLError(.timedOut))
        ])
        let service = AIPlayContentService(aiClient: AIClientService(transport: transport))
        let config = makeReadyOpenAIConfig()

        // 1. Live AI turn evaluates semantically, strips role prefix, filters invalid objective IDs
        let liveEval = await service.evaluateBossQuestTurn(
            config: config,
            topic: topic,
            quest: topic.bossQuest,
            history: [(isUser: false, text: topic.bossQuest.openingLine)],
            learnerMessage: "Guten Tag, ich bin heißen Alex.",
            alreadyMetObjectiveIds: [],
            fallbackTurnIndex: 0
        )
        XCTAssertFalse(liveEval.usedFallback)
        XCTAssertFalse(liveEval.npcReply.hasPrefix("Partner:"))
        XCTAssertTrue(liveEval.satisfiedObjectiveIds.contains(firstObjId))
        XCTAssertFalse(liveEval.satisfiedObjectiveIds.contains("invalid-id-ignored"))
        XCTAssertEqual(liveEval.correctedLearnerInput, "Guten Tag, ich heiße Alex.")
        XCTAssertNotNil(liveEval.npcReplyGloss)

        // 2. Network timeout gracefully falls back to scripted reply without crashing
        let fallbackEval = await service.evaluateBossQuestTurn(
            config: config,
            topic: topic,
            quest: topic.bossQuest,
            history: [],
            learnerMessage: topic.bossQuest.tacticChips.first ?? "Hallo",
            alreadyMetObjectiveIds: [],
            fallbackTurnIndex: 0
        )
        XCTAssertTrue(fallbackEval.usedFallback)
        XCTAssertFalse(fallbackEval.npcReply.isEmpty)
    }

    func testLocalPlayAICachePersistsCapsAtFiveRoundsAndDeduplicatesGuidebookPhrases() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("linguaverve-play-ai-cache-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let cache = LocalPlayAICache(directory: tempDir)
        for i in 1...7 {
            cache.saveRound(
                PlayAIRemixRound(
                    id: "round-\(i)",
                    topicId: "de-a1-t1",
                    languageId: "german",
                    kind: .vocabBlitz,
                    modelLabel: "Mock",
                    matchPairs: [MatchBlitzPair(german: "Wort \(i)", english: "Word \(i)")]
                )
            )
        }
        _ = cache.appendGuidebookPhrases(
            [
                GuidebookPhrase(german: "Guten Morgen!", english: "Good morning!", grammarNote: "Greeting"),
                GuidebookPhrase(german: "guten morgen!", english: "Duplicate", grammarNote: "Dup"),
                GuidebookPhrase(german: "Bis bald!", english: "See you soon!", grammarNote: "Farewell")
            ],
            topicId: "de-a1-t1",
            languageId: "german"
        )

        // Reload fresh cache from disk
        let reloaded = LocalPlayAICache(directory: tempDir)
        let savedRounds = reloaded.rounds(for: "de-a1-t1", kind: .vocabBlitz)
        XCTAssertEqual(savedRounds.count, LocalPlayAICache.maxRoundsPerNode)
        XCTAssertEqual(savedRounds.map(\.id), ["round-3", "round-4", "round-5", "round-6", "round-7"])

        let savedPhrases = reloaded.guidebookPhrases(for: "de-a1-t1")
        XCTAssertEqual(savedPhrases.count, 2)
    }

    func testMultiLanguageLevelUnlocksPreserveGermanLegacyCompatibility() {
        let store = makeIsolatedStore()
        // Unlock B1 in French only
        _ = store.unlockPlayLevelViaPlacement(.B1, languageId: "french")
        XCTAssertTrue(store.isPlayLevelUnlocked(.B1, languageId: "french"))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1, languageId: "english"))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1, languageId: "japanese"))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1, languageId: "german"))

        // Unlock B1 in German uses legacy bare "B1" key without unlocking English/Japanese
        _ = store.unlockPlayLevelViaPlacement(.B1, languageId: "german")
        XCTAssertTrue(store.isPlayLevelUnlocked(.B1, languageId: "german"))
        XCTAssertTrue(store.learnerState.playProfile.unlockedLevelRawValues.contains("B1"))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1, languageId: "english"))
    }

    func testAppleFoundationFlatBossQuestJSONValidatesCleanly() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)

        // Simulates a compact 3B Apple Intelligence on-device JSON response with plain-string objectives & omitted chips/replies
        let flatBossJSON = """
        {
          "title": "Café am Alexanderplatz",
          "scenario": "Order a coffee and introduce yourself to a new study partner.",
          "opening": "Hallo! Ist der Platz hier noch frei?",
          "objectives": [
            "Greet politely",
            "Introduce your name",
            "Ask where they are from"
          ]
        }
        """
        let transport = MockPlayAIHTTPTransport(responses: [.success(flatBossJSON)])
        let service = AIPlayContentService(aiClient: AIClientService(transport: transport))
        let config = makeReadyOpenAIConfig()

        let round = try await service.generateRemixRound(config: config, topic: topic, kind: .bossQuest, vibe: .everyday)
        let quest = try XCTUnwrap(round.bossQuest)
        XCTAssertEqual(quest.title, "Café am Alexanderplatz")
        XCTAssertEqual(quest.openingLine, "Hallo! Ist der Platz hier noch frei?")
        XCTAssertEqual(quest.objectives.count, 3)
        XCTAssertEqual(quest.objectives[0].label, "Greet politely")
        XCTAssertFalse(quest.tacticChips.isEmpty, "Omitted tacticChips should hydrate from fallback")
        XCTAssertFalse(quest.replies.isEmpty, "Omitted replies should hydrate from fallback")
    }

    func testSubLessonProgressUnlocksNextNodeAtOneOfThreeAndPersistsGoldMastery() throws {
        let suiteName = "com.linguaverve.tests.sublessons.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let store = CurriculumStore(defaults: defaults)
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)
        let lesson1 = topic.lessons[0]
        let lesson2 = topic.lessons[1]

        XCTAssertEqual(store.subLessonProgress(for: lesson1.id), 0)
        XCTAssertFalse(store.isPlayLessonUnlocked(lesson2, in: topic))

        // Completing 1/3 unlocks the next node immediately
        _ = store.completePlaySubLesson(lessonId: lesson1.id, kind: lesson1.kind, subStep: 1, baseXP: 20)
        XCTAssertEqual(store.subLessonProgress(for: lesson1.id), 1)
        XCTAssertTrue(store.isPlayLessonUnlocked(lesson2, in: topic))

        // Advancing to 3/3 Gold Mastery persists across reload
        _ = store.completePlaySubLesson(lessonId: lesson1.id, kind: lesson1.kind, subStep: 3, baseXP: 40)
        XCTAssertEqual(store.subLessonProgress(for: lesson1.id), 3)

        let reloaded = CurriculumStore(defaults: defaults)
        XCTAssertEqual(reloaded.subLessonProgress(for: lesson1.id), 3)
        XCTAssertTrue(reloaded.isPlayLessonUnlocked(lesson2, in: topic))
    }

    func testQualityValidatorRejectsMetaInstructionAndRetriesWithCleanA1Sentence() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)

        // Verify A1 vibe guard excludes B2+ witty/academic vibes
        let a1Vibes = PlayRemixVibe.allowedVibes(for: .A1)
        XCTAssertFalse(a1Vibes.contains(.witty))
        XCTAssertFalse(a1Vibes.contains(.academic))

        // Attempt 1: exact broken meta-instruction from real-world bug
        let badMetaJSON = """
        {
          "targetSentence": "Heute bei Ich sehe bin den Laden Sie verstehen",
          "englishTranslation": "Write a lively greeting and self-introduction using 'Heute', keeping the verb in Slot 2 — add a cheeky twist!",
          "grammarTip": "V2",
          "distractors": ["den Laden"]
        }
        """
        // Attempt 2: clean CEFR A1 Sentence-First response
        let cleanA1JSON = """
        {
          "targetSentence": "Heute wohne ich in Berlin.",
          "englishTranslation": "Today I live in Berlin.",
          "grammarTip": "When 'Heute' is first, 'wohne' stays in Slot 2.",
          "distractors": ["wohnst", "seid"]
        }
        """

        let transport = MockPlayAIHTTPTransport(responses: [
            .success(badMetaJSON),
            .success(cleanA1JSON)
        ])
        let service = AIPlayContentService(aiClient: AIClientService(transport: transport))
        let round = try await service.generateRemixRound(
            config: makeReadyOpenAIConfig(),
            topic: topic,
            kind: .sentenceBuilder,
            subStep: 3,
            vibe: .witty // should be clamped to level-safe A1 vibe automatically
        )

        let builder = try XCTUnwrap(round.builder)
        XCTAssertEqual(round.cefrLevel, .A1)
        XCTAssertEqual(round.subStep, 3)
        XCTAssertEqual(builder.promptEnglish, "Today I live in Berlin.")
        XCTAssertEqual(builder.targetTokens, ["Heute", "wohne", "ich", "in", "Berlin."])
        XCTAssertTrue(builder.targetTokens.allSatisfy { !$0.contains(" ") }, "Latin tiles must be single words")
        XCTAssertEqual(builder.spokenGerman, "Heute wohne ich in Berlin.")
    }

    func testJapaneseScriptGuardRejectsRomajiOnlyOutput() {
        let romajiRejected = AIPlayContentService.validateAndRepairSentenceBuilder(
            targetSentence: "Watashi wa gakusei desu.",
            promptEnglish: "I am a student.",
            grammarTip: "Use wa + desu.",
            targetTokens: [],
            distractors: ["wo"],
            focusWordIndex: 0,
            wordGlosses: [:],
            fallbackTip: "Fallback",
            languageId: "japanese",
            cefrLevel: .A1
        )
        XCTAssertNil(romajiRejected, "Romaji-only output must be rejected for Japanese")

        let kanaAccepted = AIPlayContentService.validateAndRepairSentenceBuilder(
            targetSentence: "私は東京の学生です。",
            promptEnglish: "I am a student in Tokyo.",
            grammarTip: "Use は + の + です.",
            targetTokens: [],
            distractors: ["を", "駅"],
            focusWordIndex: 1,
            wordGlosses: [:],
            fallbackTip: "Fallback",
            languageId: "japanese",
            cefrLevel: .A1
        )
        XCTAssertNotNil(kanaAccepted)
        XCTAssertEqual(kanaAccepted?.spokenGerman, "私は東京の学生です。")
    }

    func testCacheV2IsolatesStep2GuidedAndStep3MasterySlots() {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("linguaverve-cache-v2-slots-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let cache = LocalPlayAICache(directory: tempDir)
        cache.saveRound(PlayAIRemixRound(id: "r-step2", topicId: "de-a1-t1", languageId: "german", cefrLevel: .A1, subStep: 2, kind: .sentenceBuilder, modelLabel: "Mock"))
        cache.saveRound(PlayAIRemixRound(id: "r-step3", topicId: "de-a1-t1", languageId: "german", cefrLevel: .A1, subStep: 3, kind: .sentenceBuilder, modelLabel: "Mock"))

        let reloaded = LocalPlayAICache(directory: tempDir)
        XCTAssertEqual(reloaded.rounds(for: "de-a1-t1", kind: .sentenceBuilder, subStep: 2).map(\.id), ["r-step2"])
        XCTAssertEqual(reloaded.rounds(for: "de-a1-t1", kind: .sentenceBuilder, subStep: 3).map(\.id), ["r-step3"])
    }

    func testAIMixWorkoutPackGeneratesThreeInterleavedCardsAndFallsBackPerCardCleanly() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)

        // 1. Offline fallback always builds a valid 3-card interleaved pack in 0ms
        let offline = AIPlayContentService.buildOfflineMixPack(for: topic)
        XCTAssertFalse(offline.isAIGenerated)
        XCTAssertGreaterThanOrEqual(offline.cloze.answers.count, 1)
        XCTAssertNotEqual(offline.trap.naturalSentence, offline.trap.trapSentence)
        XCTAssertEqual(offline.quickPairs.count, 3)

        // 2. Live AI mix pack validates all 3 cards cleanly (even with a partial/bad card falling back gracefully)
        let mixJSON = """
        {
          "clozeSpoken": "Guten Tag, ich wohne heute in Berlin.",
          "clozeTranslation": "Good day, I live in Berlin today.",
          "clozeAnswer": "wohne",
          "clozeDistractors": ["wohnst", "bin"],
          "naturalSentence": "Heute lerne ich Deutsch.",
          "trapSentence": "Heute ich lerne Deutsch.",
          "trapWhy": "Keep the conjugated verb 'lerne' in Position 2.",
          "pairs": [
            {"target": "wohnen", "english": "to live"},
            {"target": "lernen", "english": "to learn"},
            {"target": "heute", "english": "today"}
          ]
        }
        """
        let transport = MockPlayAIHTTPTransport(responses: [.success(mixJSON)])
        let service = AIPlayContentService(aiClient: AIClientService(transport: transport))
        let pack = await service.generateAIMixPack(config: makeReadyOpenAIConfig(), topic: topic, vibe: .everyday)

        XCTAssertTrue(pack.isAIGenerated)
        XCTAssertEqual(pack.cefrLevel, .A1)
        XCTAssertEqual(pack.cloze.answers, ["wohne"])
        XCTAssertEqual(pack.trap.naturalSentence, "Heute lerne ich Deutsch.")
        XCTAssertEqual(pack.trap.trapSentence, "Heute ich lerne Deutsch.")
        XCTAssertEqual(pack.quickPairs.count, 3)
    }

    func testPlaceholderGuardRejectsBracketAndTemplateEchoes() {
        XCTAssertTrue(PlayContentQualityValidator.containsUnfilledPlaceholder("Hallo, ich heiße [Name]. Ich komme aus [Country]."))
        XCTAssertTrue(PlayContentQualityValidator.containsUnfilledPlaceholder("1 sentence English mission"))
        XCTAssertTrue(PlayContentQualityValidator.containsUnfilledPlaceholder("goal 1 in English"))
        XCTAssertTrue(PlayContentQualityValidator.containsUnfilledPlaceholder("Ich wohne in <city>."))
        XCTAssertTrue(PlayContentQualityValidator.containsUnfilledPlaceholder("Hello {name}!"))

        XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder("Guten Tag! Ich heiße Frau Weber und komme aus München."))
        XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder("Introduce yourself politely and ask where they are from."))
    }

    func testBossQuestValidatorRejectsPlaceholderScenarioAndDropsFallbackKeywords() throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)

        // 1. Placeholder-tainted Boss Quest ("1 sentence English mission") MUST be rejected
        let badJSON = """
        {
          "title": "Train Station Arrival",
          "scenario": "1 sentence English mission",
          "openingLine": "Hallo, ich heiße [Name].",
          "objectives": ["ask name in German", "state origin simply", "request surname spelling"]
        }
        """
        let badRaw = try XCTUnwrap(AIExamGeneratorService.decodeJSONObject(from: badJSON) as AIPlayContentService.RawBossQuest?)
        XCTAssertNil(
            AIPlayContentService.validateAndRepairBossQuest(
                raw: badRaw,
                fallback: topic.bossQuest,
                idPrefix: "bad-boss",
                languageId: "german"
            )
        )

        // 2. Clean AI Boss Quest with plain-string objectives must NOT inherit unrelated fallback keywords
        let cleanJSON = """
        {
          "title": "Café in München",
          "scenario": "Greet Frau Weber, introduce yourself, and say where you are from.",
          "openingLine": "Guten Tag! Ich bin Frau Weber. Wie heißen Sie?",
          "objectives": ["Greet Frau Weber", "Say your name", "Say where you are from"]
        }
        """
        let cleanRaw = try XCTUnwrap(AIExamGeneratorService.decodeJSONObject(from: cleanJSON) as AIPlayContentService.RawBossQuest?)
        let validated = try XCTUnwrap(
            AIPlayContentService.validateAndRepairBossQuest(
                raw: cleanRaw,
                fallback: topic.bossQuest,
                idPrefix: "clean-boss",
                languageId: "german"
            )
        )
        XCTAssertEqual(validated.objectives.count, 3)
        XCTAssertTrue(validated.objectives.allSatisfy { $0.keywords.isEmpty }, "AI plain-string objectives must not inherit unrelated fallback keywords")
    }

    func testBossTurnAntiSycophancyCapsShortUtteranceAndRejectsPlaceholderNPC() throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)
        let quest = topic.bossQuest
        let allIds = quest.objectives.map(\.id)

        // 1. Sycophantic 3B output claiming all 3 objectives on a 4-word input ("Bitte, wie heißen Sie?")
        //    AND containing `[Name]` / `[Country]` in npcReply.
        let sycophanticJSON = """
        {
          "npcReply": "Hallo, ich heiße [Name]. Ich komme aus [Country].",
          "npcReplyGloss": "Hello, my name is [Name].",
          "satisfiedObjectiveIds": ["\(allIds[0])", "\(allIds[1])", "\(allIds[2])"],
          "microFeedback": "Great!",
          "correctedLearnerInput": ""
        }
        """
        let raw = try XCTUnwrap(AIExamGeneratorService.decodeJSONObject(from: sycophanticJSON) as AIPlayContentService.RawBossTurn?)
        let eval = AIPlayContentService.validateAndRepairBossTurn(
            raw: raw,
            quest: quest,
            learnerMessage: "Bitte, wie heißen Sie?",
            deterministicHits: [],
            alreadyMetObjectiveIds: [],
            languageId: "german",
            fallbackTurnIndex: 0
        )

        XCTAssertTrue(eval.usedFallback, "NPC reply with [Name]/[Country] placeholders must trigger clean fallback")
        XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder(eval.npcReply))
        XCTAssertLessThanOrEqual(eval.satisfiedObjectiveIds.count, 1, "4-word learner message must be capped to at most 1 newly satisfied objective")

        // 2. Full multi-clause learner message (>= 9 tokens) can satisfy up to 3 objectives
        let cleanLongJSON = """
        {
          "npcReply": "Guten Tag! Schön, Sie kennenzulernen, Joseph. München ist eine wunderbare Stadt!",
          "npcReplyGloss": "Good day! Nice to meet you, Joseph. Munich is a wonderful city!",
          "satisfiedObjectiveIds": ["\(allIds[0])", "\(allIds[1])", "\(allIds[2])"],
          "microFeedback": "Excellent complete introduction!",
          "correctedLearnerInput": ""
        }
        """
        let longRaw = try XCTUnwrap(AIExamGeneratorService.decodeJSONObject(from: cleanLongJSON) as AIPlayContentService.RawBossTurn?)
        let longEval = AIPlayContentService.validateAndRepairBossTurn(
            raw: longRaw,
            quest: quest,
            learnerMessage: "Guten Tag, ich heiße Joseph und ich komme aus Vietnam und wohne in München.",
            deterministicHits: [],
            alreadyMetObjectiveIds: [],
            languageId: "german",
            fallbackTurnIndex: 0
        )
        XCTAssertFalse(longEval.usedFallback)
        XCTAssertEqual(longEval.satisfiedObjectiveIds.count, 3)
    }

    func testPlayNPCPersonasAreConcreteAcrossAllFourLanguages() {
        for lang in ["german", "english", "french", "japanese"] {
            for idx in 0..<3 {
                let p = PlayNPCPersona.persona(for: lang, variantIndex: idx)
                XCTAssertFalse(p.name.isEmpty)
                XCTAssertFalse(p.city.isEmpty)
                XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder(p.greetingSample))
                XCTAssertTrue(PlayContentQualityValidator.hasValidScript(p.greetingSample, languageId: lang))
            }
        }
    }

    func testCacheV3WritesToV3FilenameAndIgnoresLegacyV2() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("linguaverve-cache-v3-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }
        try FileManager.default.createDirectory(at: tempDir, withIntermediateDirectories: true)

        // Write a poisoned v2 file
        let legacyV2 = tempDir.appendingPathComponent("play-ai-cache-v2.json")
        try Data("{}".utf8).write(to: legacyV2)

        let cache = LocalPlayAICache(directory: tempDir)
        cache.saveRound(PlayAIRemixRound(id: "clean-v3", topicId: "de-a1-t1", languageId: "german", cefrLevel: .A1, subStep: 3, kind: .bossQuest, modelLabel: "Apple"))

        let v3URL = tempDir.appendingPathComponent("play-ai-cache-v3.json")
        XCTAssertTrue(FileManager.default.fileExists(atPath: v3URL.path))
        let reloaded = LocalPlayAICache(directory: tempDir)
        XCTAssertEqual(reloaded.rounds(for: "de-a1-t1", kind: .bossQuest, subStep: 3).map(\.id), ["clean-v3"])
    }

    func testBundledPlayVariationsPackDecodesAndPassesAllInvariants() throws {
        let store = makeIsolatedStore()
        let bank = PlayVariationBank.shared
        let expectedIds = [
            "de-a1-t1", "de-a1-t2", "de-a1-t3", "de-a1-t4", "de-a1-t5", "de-a1-t6",
            "en-a1-t1", "en-a1-t2",
            "fr-a1-t1", "fr-a1-t2",
            "ja-a1-t1", "ja-a1-t2"
        ]
        for id in expectedIds {
            XCTAssertTrue(bank.bundledTopicIds.contains(id), "Missing bundled starter variation for \(id)")
        }

        for lang in ["german", "english", "french", "japanese"] {
            let topics = store.playTopics(for: .A1, languageId: lang)
            for topic in topics where bank.bundledTopicIds.contains(topic.id) {
                for step in [2, 3] {
                    let clozeRound = bank.variationRound(for: topic, kind: .audioCloze, subStep: step)
                    let cloze = try XCTUnwrap(clozeRound.cloze)
                    XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder(cloze.spokenGerman))
                    XCTAssertEqual(cloze.tokens.filter { $0 == nil }.count, cloze.answers.count)

                    let builderRound = bank.variationRound(for: topic, kind: .sentenceBuilder, subStep: step)
                    let builder = try XCTUnwrap(builderRound.builder)
                    XCTAssertGreaterThanOrEqual(builder.targetTokens.count, 3)
                    XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder(builder.spokenGerman))

                    let storyRound = bank.variationRound(for: topic, kind: .storyEpisode, subStep: step)
                    let story = try XCTUnwrap(storyRound.story)
                    let choiceSteps = story.steps.filter { !$0.options.isEmpty }
                    XCTAssertEqual(choiceSteps.count, 1, "Story \(topic.id) step \(step) must have 1 choice step")
                    XCTAssertEqual(choiceSteps[0].options.filter(\.isCorrect).count, 1)
                    for s in story.steps {
                        if let line = s.line {
                            XCTAssertFalse(PlayContentQualityValidator.containsUnfilledPlaceholder(line))
                        }
                    }

                    let mixPack = bank.mixWorkoutPack(for: topic, subStep: step)
                    XCTAssertEqual(mixPack.quickPairs.count, 3)
                    XCTAssertNotEqual(mixPack.trap.naturalSentence, mixPack.trap.trapSentence)
                }
            }
        }
    }

    func testDeterministicVariationBankCoversAll288TopicsAtZeroLatency() throws {
        let store = makeIsolatedStore()
        let bank = PlayVariationBank.shared
        var checked = 0

        for lang in ["german", "english", "french", "japanese"] {
            for level in CEFRLevel.allCases {
                for topic in store.playTopics(for: level, languageId: lang) {
                    checked += 1
                    let storyRound = bank.variationRound(for: topic, kind: .storyEpisode, subStep: 2)
                    let story = try XCTUnwrap(storyRound.story)
                    XCTAssertGreaterThanOrEqual(story.steps.count, 2)
                    XCTAssertEqual(story.steps.filter { !$0.options.isEmpty }.count, 1)

                    let mix = bank.mixWorkoutPack(for: topic, subStep: 2)
                    XCTAssertEqual(mix.quickPairs.count, 3)
                    XCTAssertGreaterThanOrEqual(mix.cloze.answers.count, 1)
                }
            }
        }

        XCTAssertEqual(checked, 288)
    }

    func testAppleFoundationRoutesLongFormRemixToCuratedVariationBank() async throws {
        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)

        var appleCfg = AIProviderConfig(provider: .appleFoundation, enabled: true)
        appleCfg.model = "apple-intelligence"
        XCTAssertFalse(appleCfg.supportsLongFormRemix, "Apple Intelligence 3B must route long-form remix to PlayVariationBank")
        XCTAssertTrue(makeReadyOpenAIConfig().supportsLongFormRemix, "Cloud frontier models must retain live creative remix")

        // Empty transport proves 0 network calls are made on .appleFoundation
        let service = AIPlayContentService(aiClient: AIClientService(transport: MockPlayAIHTTPTransport(responses: [])))
        let storyRound = try await service.generateRemixRound(config: appleCfg, topic: topic, kind: .storyEpisode, subStep: 2)
        XCTAssertEqual(storyRound.modelLabel, "Curated Pack · Instant")
        XCTAssertEqual(storyRound.story?.title, "Kaffee im Sprachkurs")

        let mixPack = await service.generateAIMixPack(config: appleCfg, topic: topic)
        XCTAssertEqual(mixPack.modelLabel, "Curated Pack · Instant")
        XCTAssertEqual(mixPack.quickPairs.count, 3)

        // Vocab Blitz Step 2 & Step 3 must return Vocab Blitz pairs distinct from Step 1 Core
        let blitzStep2 = try await service.generateRemixRound(config: appleCfg, topic: topic, kind: .vocabBlitz, subStep: 2)
        let blitzStep3 = try await service.generateRemixRound(config: appleCfg, topic: topic, kind: .vocabBlitz, subStep: 3)
        let coreWords = Set(topic.matchPairs.map(\.german))
        let step2Words = Set((blitzStep2.matchPairs ?? []).map(\.german))
        let step3Words = Set((blitzStep3.matchPairs ?? []).map(\.german))
        XCTAssertEqual(step2Words.count, 5)
        XCTAssertEqual(step3Words.count, 5)
        XCTAssertNotEqual(step2Words, coreWords, "2/3 Vocab Blitz must present fresh pairs, not identical Step 1 Core pairs")
        XCTAssertNotEqual(step3Words, coreWords, "3/3 Vocab Blitz must present fresh pairs, not identical Step 1 Core pairs")
        XCTAssertNotEqual(step2Words, step3Words, "2/3 and 3/3 Vocab Blitz must present distinct word sets")
    }

    func testPlayLessonSessionBuilderBuilds6_6_8MultimodalDecksAcrossAll288TopicsAnd3Steps() {
        let store = makeIsolatedStore()
        var totalTopics = 0

        for lang in ["german", "english", "french", "japanese"] {
            for level in CEFRLevel.allCases {
                for topic in store.playTopics(for: level, languageId: lang) {
                    totalTopics += 1
                    for kind in [PlayLessonKind.audioCloze, .sentenceBuilder, .vocabBlitz] {
                        for step in 1...3 {
                            let expectedCount = step == 3 ? 8 : 6
                            let deck = PlayLessonSessionBuilder.buildDeck(topic: topic, kind: kind, subStep: step)
                            XCTAssertEqual(deck.cards.count, expectedCount, "Expected \(expectedCount) cards for \(topic.id) \(kind.rawValue) step \(step)")
                            XCTAssertEqual(Set(deck.cards.map(\.id)).count, expectedCount, "All \(expectedCount) card IDs must be unique")

                            // Step 3 Master must end with Active Type-It production capstone
                            if step == 3 {
                                if case .activeTypeIt = deck.cards.last {
                                    // expected
                                } else {
                                    XCTFail("Step 3 Master must end with Active Type-It production card for \(topic.id) \(kind.rawValue)")
                                }
                            }

                            // Verify ListenPickMeaning options always contain correctMeaning and >= 3 distinct options
                            for card in deck.cards {
                                if case .listenPickMeaning(_, let ex) = card {
                                    XCTAssertTrue(ex.options.contains(ex.correctMeaning))
                                    XCTAssertGreaterThanOrEqual(ex.options.count, 3)
                                }
                                if case .vocabMatch(_, let pairs, let audioOnly) = card {
                                    XCTAssertGreaterThanOrEqual(pairs.count, 3)
                                    if step == 1 {
                                        XCTAssertFalse(audioOnly, "Step 1 Learn should keep text visible on match cards")
                                    }
                                }
                            }
                        }
                    }
                }
            }
        }
        XCTAssertEqual(totalTopics, 288)
    }

    func testActiveTypeItMatchesLenientlyAcrossDiacriticsPunctuationAndCase() {
        let de = ActiveTypeItExercise(
            promptEnglish: "Hello, my name is Lukas and I live in Munich.",
            expectedTarget: "Guten Tag! Ich heiße Lukas und wohne in München."
        )
        XCTAssertTrue(de.matches(userInput: "guten tag ich heisse lukas und wohne in munchen", languageId: "german"))
        XCTAssertTrue(de.matches(userInput: "Guten Tag! Ich heiße Lukas und wohne in München.", languageId: "german"))
        XCTAssertFalse(de.matches(userInput: "Hallo ich bin Lukas", languageId: "german"))

        let ja = ActiveTypeItExercise(
            promptEnglish: "I am a student.",
            expectedTarget: "私は学生です。"
        )
        XCTAssertTrue(ja.matches(userInput: "私は 学生 です", languageId: "japanese"))
        XCTAssertFalse(ja.matches(userInput: "彼は先生です", languageId: "japanese"))
    }

    func testCoreResourceBundleResolvesPackagedMacOSAppLayoutWithoutFatalError() throws {
        // 1. Default SwiftPM test lookup resolves both core JSON resources without touching Bundle.module
        let variationsURL = try XCTUnwrap(
            CoreResourceBundle.url(forResource: "play-variations", withExtension: "json")
        )
        let curriculumURL = try XCTUnwrap(
            CoreResourceBundle.url(forResource: "curriculum", withExtension: "json")
        )
        XCTAssertTrue(FileManager.default.fileExists(atPath: variationsURL.path))
        XCTAssertTrue(FileManager.default.fileExists(atPath: curriculumURL.path))

        // 2. Simulate a standalone macOS .app bundle where SwiftPM's .bundle lives under Contents/Resources/
        //    (the exact layout produced by scripts/build-macos-app.sh where Bundle.module previously fatalError'd)
        let fm = FileManager.default
        let tempRoot = fm.temporaryDirectory.appendingPathComponent("linguaverve-app-layout-\(UUID().uuidString)")
        defer { try? fm.removeItem(at: tempRoot) }

        let fakeApp = tempRoot.appendingPathComponent("LinguaVerve.app")
        let contentsDir = fakeApp.appendingPathComponent("Contents")
        let resourcesDir = contentsDir.appendingPathComponent("Resources")
        let nestedBundleDir = resourcesDir.appendingPathComponent("\(CoreResourceBundle.bundleName).bundle")
        try fm.createDirectory(at: nestedBundleDir, withIntermediateDirectories: true)

        let plist = """
        <?xml version="1.0" encoding="UTF-8"?>
        <!DOCTYPE plist PUBLIC "-//Apple//DTD PLIST 1.0//EN" "http://www.apple.com/DTDs/PropertyList-1.0.dtd">
        <plist version="1.0"><dict>
            <key>CFBundleIdentifier</key><string>com.linguaverve.testapp</string>
            <key>CFBundlePackageType</key><string>APPL</string>
        </dict></plist>
        """
        try plist.write(to: contentsDir.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)
        try fm.copyItem(at: variationsURL, to: nestedBundleDir.appendingPathComponent("play-variations.json"))

        let fakeAppBundle = try XCTUnwrap(Bundle(url: fakeApp))
        let resolvedInFakeApp = CoreResourceBundle.resolveBundle(
            mainBundle: fakeAppBundle,
            anchorBundle: fakeAppBundle,
            environment: [:],
            searchLoadedBundles: false
        )
        XCTAssertNotNil(resolvedInFakeApp, "Must locate LinguaVerve_LinguaVerveCore.bundle inside Contents/Resources")

        let bankFromApp = PlayVariationBank(bundle: fakeAppBundle)
        XCTAssertTrue(bankFromApp.bundledTopicIds.contains("de-a1-t1"))

        // 3. Missing resource bundle must return empty bank & fall back to deterministic synthesis without crashing
        let emptyApp = tempRoot.appendingPathComponent("Empty.app")
        let emptyContents = emptyApp.appendingPathComponent("Contents")
        try fm.createDirectory(at: emptyContents, withIntermediateDirectories: true)
        try plist.write(to: emptyContents.appendingPathComponent("Info.plist"), atomically: true, encoding: .utf8)

        let emptyBundle = try XCTUnwrap(Bundle(url: emptyApp))
        XCTAssertNil(
            CoreResourceBundle.resolveBundle(
                mainBundle: emptyBundle,
                anchorBundle: emptyBundle,
                environment: [:],
                searchLoadedBundles: false
            )
        )
        let fallbackBank = PlayVariationBank(bundle: emptyBundle)
        XCTAssertTrue(fallbackBank.bundledTopicIds.isEmpty)

        let store = makeIsolatedStore()
        let topic = try XCTUnwrap(store.playTopics(for: .A1, languageId: "german").first)
        let mixPack = fallbackBank.mixWorkoutPack(for: topic, subStep: 2)
        XCTAssertEqual(mixPack.quickPairs.count, 3)
        XCTAssertFalse(mixPack.cloze.answers.isEmpty)
    }
}
