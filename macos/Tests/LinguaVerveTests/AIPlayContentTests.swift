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
}
