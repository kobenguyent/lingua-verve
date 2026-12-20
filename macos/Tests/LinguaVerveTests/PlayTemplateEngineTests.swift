import XCTest
@testable import LinguaVerveCore
@testable import LinguaVerveUI

@MainActor
final class PlayTemplateEngineTests: XCTestCase {

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.templateengine.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return CurriculumStore(defaults: defaults)
    }

    // 1. All 288 topics × 3 sub-steps produce exact 6 / 6 / 8 card decks with valid non-empty content
    func testTemplateEngineProduces6_6_8DecksAcrossAll288Topics() {
        let store = makeIsolatedStore()
        let languages = ["english", "german", "french", "japanese"]
        var totalTopicsChecked = 0

        for lang in languages {
            for level in CEFRLevel.allCases {
                let topics = store.playTopics(for: level, languageId: lang)
                XCTAssertEqual(topics.count, 12, "Expected 12 topics for \(lang) \(level.rawValue)")
                for topic in topics {
                    totalTopicsChecked += 1
                    let d1 = PlayTemplateEngine.buildDeck(topic: topic, kind: .audioCloze, subStep: 1)
                    let d2 = PlayTemplateEngine.buildDeck(topic: topic, kind: .sentenceBuilder, subStep: 2)
                    let d3 = PlayTemplateEngine.buildDeck(topic: topic, kind: .vocabBlitz, subStep: 3)

                    XCTAssertEqual(d1.cards.count, 6, "Step 1 must have 6 cards for \(topic.id)")
                    XCTAssertEqual(d2.cards.count, 6, "Step 2 must have 6 cards for \(topic.id)")
                    XCTAssertEqual(d3.cards.count, 8, "Step 3 must have 8 cards for \(topic.id)")

                    if case .activeTypeIt = d3.cards.last {
                        // Valid mastery capstone
                    } else {
                        XCTFail("Step 3 deck must end with .activeTypeIt for \(topic.id)")
                    }
                }
            }
        }
        XCTAssertEqual(totalTopicsChecked, 288)
    }

    // 2. CJK Japanese bunsetsu tokenization & punctuation attachment
    func testTokenizeSentenceHandlesLatinPunctuationAndJapanese() {
        let deTokens = PlayTemplateEngine.tokenizeSentence("Ich komme aus München.", languageId: "german")
        XCTAssertEqual(deTokens, ["Ich", "komme", "aus", "München."])

        let jaTokens = PlayTemplateEngine.tokenizeSentence("こんにちは、元気ですか。", languageId: "japanese")
        XCTAssertFalse(jaTokens.isEmpty)
        XCTAssertTrue(jaTokens.count >= 2, "Japanese sentence should segment into multiple tokens: \(jaTokens)")
    }

    // 3. Listening mute replaces all audio-required cards cleanly
    func testListeningMutedReplacesAudioRequiredCards() {
        let store = makeIsolatedStore()
        guard let topic = store.playTopics(for: .A1, languageId: "german").first else {
            return XCTFail("Missing German A1 topic")
        }
        let mutedDeck = PlayTemplateEngine.buildDeck(
            topic: topic,
            kind: .audioCloze,
            subStep: 2,
            isListeningMuted: true
        )
        XCTAssertEqual(mutedDeck.cards.count, 6)
        XCTAssertFalse(
            mutedDeck.cards.contains(where: { $0.requiresListeningAudio }),
            "Muted deck must not contain listening-required cards"
        )
    }

    // 4. Mistakes Bank dedupes, caps at 60, and resolves cleanly
    func testMistakesBankDedupeCapAndResolve() {
        let store = makeIsolatedStore()
        for idx in 1...70 {
            store.recordPlayMistake(
                PlayMistakeRecord(
                    languageId: "german",
                    topicId: "de-a1-1",
                    cefrLevel: .A1,
                    templateKind: "fillInTheBlank",
                    prompt: "Prompt \(idx)",
                    solution: "Lösung \(idx)",
                    meaning: "Meaning \(idx)"
                )
            )
        }
        // Duplicate of #70 should not increase count
        store.recordPlayMistake(
            PlayMistakeRecord(
                languageId: "german",
                topicId: "de-a1-1",
                cefrLevel: .A1,
                templateKind: "fillInTheBlank",
                prompt: "Prompt 70",
                solution: "Lösung 70",
                meaning: "Meaning 70"
            )
        )

        let saved = store.playMistakes(for: "german")
        XCTAssertEqual(saved.count, 60, "Mistakes bank should be capped at 60 entries")

        if let first = saved.first {
            store.resolvePlayMistake(id: first.id)
            XCTAssertEqual(store.playMistakes(for: "german").count, 59)
        }
    }

    // 5. Legacy PlayProfileState JSON without mistakesBank / listeningMutedUntil decodes cleanly
    func testLegacyPlayProfileStateDecoding() throws {
        let legacyJSON = """
        {
          "totalXP": 645,
          "weeklyXP": 120,
          "currentStreak": 4,
          "hearts": 5,
          "completedLessonIds": [],
          "claimedChestTopicIds": [],
          "completedDailyQuestIds": []
        }
        """
        let data = try XCTUnwrap(legacyJSON.data(using: .utf8))
        let decoded = try JSONDecoder().decode(PlayProfileState.self, from: data)
        XCTAssertEqual(decoded.totalXP, 645)
        XCTAssertEqual(decoded.hearts, 5)
        XCTAssertTrue(decoded.mistakesBank.isEmpty)
        XCTAssertNil(decoded.listeningMutedUntil)
    }

    // 6. Zero-heart policy: deductPlayHeart is a no-op keeping hearts == 5
    func testDeductPlayHeartIsNoOpForZeroHeartPolicy() {
        let store = makeIsolatedStore()
        XCTAssertEqual(store.playProfile.hearts, 5)
        store.deductPlayHeart()
        XCTAssertEqual(store.playProfile.hearts, 5)
    }

    // 7. Practice Hub deck builders produce valid non-empty decks
    func testPracticeHubDeckBuilders() {
        let store = makeIsolatedStore()
        let topics = store.playTopics(for: .A1, languageId: "german")
        let listenDeck = PlayTemplateEngine.buildListenOnlyDeck(topics: topics, languageId: "german", cefrLevel: .A1)
        XCTAssertEqual(listenDeck.cards.count, 6)

        let mistakes = [
            PlayMistakeRecord(
                languageId: "german",
                topicId: topics[0].id,
                cefrLevel: .A1,
                templateKind: "translateToTarget",
                prompt: "I live in Berlin.",
                solution: "Ich wohne in Berlin.",
                meaning: "I live in Berlin."
            )
        ]
        let mistakeDeck = PlayTemplateEngine.buildMistakesDrillDeck(mistakes: mistakes, languageId: "german", cefrLevel: .A1)
        XCTAssertEqual(mistakeDeck.cards.count, 1)
    }

    // 8. Keyboard policy replays audio for new template cards and ignores typing cards
    func testKeyboardPolicyForNewTemplates() {
        let hearCard = PlayActivityCard.tapWhatYouHear(
            id: "k1",
            exercise: TapWhatYouHearExercise(
                spokenTarget: "Guten Morgen!",
                expectedTargetTokens: ["Guten", "Morgen!"],
                wordBank: ["Guten", "Morgen!"],
                meaning: "Good morning!"
            )
        )
        let action = PlaySessionKeyboardPolicy.resolve(
            key: .space,
            card: hearCard,
            sessionFinished: false,
            cardSolvedCorrectly: nil,
            isTextInputFocused: false
        )
        XCTAssertEqual(action, .replayAudio("Guten Morgen!"))

        let typeCard = PlayActivityCard.activeTypeIt(
            id: "k2",
            exercise: ActiveTypeItExercise(
                promptEnglish: "Good morning!",
                expectedTarget: "Guten Morgen!",
                hintPrefix: "Guten",
                grammarTip: ""
            )
        )
        let typingAction = PlaySessionKeyboardPolicy.resolve(
            key: .space,
            card: typeCard,
            sessionFinished: false,
            cardSolvedCorrectly: nil,
            isTextInputFocused: false
        )
        XCTAssertEqual(typingAction, .ignored)
    }

    // 9. Adaptive lesson sheet dimensions clamp safely inside smaller app windows without forcing overflow
    func testAdaptiveLessonSheetClampsInsideParentWindow() {
        let largeMonitor = CGSize(width: 2560, height: 1440)
        let compactWindow = CGSize(width: 980, height: 700)
        let dims = PlayAdaptiveLessonSheetModifier.resolvedSheetDimensions(
            screenVisibleSize: largeMonitor,
            parentWindowSize: compactWindow
        )
        XCTAssertLessThanOrEqual(dims.idealWidth, compactWindow.width - 48)
        XCTAssertLessThanOrEqual(dims.idealHeight, compactWindow.height - 64)
        XCTAssertLessThanOrEqual(dims.minWidth, dims.idealWidth)
        XCTAssertLessThanOrEqual(dims.minHeight, dims.idealHeight)
        XCTAssertLessThanOrEqual(dims.minWidth, 640)
        XCTAssertLessThanOrEqual(dims.minHeight, 500)

        let fullWindow = CGSize(width: 1728, height: 1080)
        let wideDims = PlayAdaptiveLessonSheetModifier.resolvedSheetDimensions(
            screenVisibleSize: CGSize(width: 1728, height: 1080),
            parentWindowSize: fullWindow
        )
        XCTAssertLessThanOrEqual(wideDims.idealWidth, 1180)
        XCTAssertLessThanOrEqual(wideDims.idealHeight, 860)
        XCTAssertLessThan(wideDims.minWidth, wideDims.idealWidth)
        XCTAssertLessThan(wideDims.minHeight, wideDims.idealHeight)
    }

    // 10. NewWordIntro annotates high-frequency words with instant English glosses for hover/tap peek
    func testNewWordIntroProvidesHoverGlossesForCoreWords() {
        let topics = PlayCatalogService.topics(for: "german", level: .A1, courses: [])
        guard let topic = topics.first else {
            XCTFail("Expected German A1 topic")
            return
        }
        let ex = PlayTemplateEngine.buildNewWordIntro(topic: topic, step: 1, variantOffset: 0)
        let wordTokens = ex.tokens.filter { !$0.attachesToPrevious }
        let glossedCount = wordTokens.filter { !($0.gloss ?? "").isEmpty }.count
        XCTAssertGreaterThanOrEqual(glossedCount, max(1, wordTokens.count / 2), "Most words in New Phrase should have instant hover/tap glosses")
    }

    // 11. Completing all Match Pairs after a slip still renders a green solved state (never a red error banner)
    func testVocabMatchCompletionAfterSlipResolvesAsSolvedNotError() {
        let clean = PlayVocabMatchOutcomePolicy.resolve(mistakeCount: 0, targetLanguageName: "German")
        XCTAssertTrue(clean.isSolvedCorrectly)
        XCTAssertTrue(clean.countsAsFirstTryPerfect)
        XCTAssertEqual(clean.title, "Clean sweep!")

        let oneSlip = PlayVocabMatchOutcomePolicy.resolve(mistakeCount: 1, targetLanguageName: "German")
        XCTAssertTrue(oneSlip.isSolvedCorrectly, "Matching all pairs must never show a red error banner")
        XCTAssertFalse(oneSlip.countsAsFirstTryPerfect, "Accuracy should still reflect earlier slips")
        XCTAssertEqual(oneSlip.title, "All pairs matched!")
        XCTAssertTrue(oneSlip.detail.contains("1 slip"))

        let multiSlip = PlayVocabMatchOutcomePolicy.resolve(mistakeCount: 3, targetLanguageName: "French")
        XCTAssertTrue(multiSlip.isSolvedCorrectly)
        XCTAssertFalse(multiSlip.countsAsFirstTryPerfect)
        XCTAssertTrue(multiSlip.detail.contains("3 slips"))
    }
}
