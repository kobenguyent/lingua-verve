import XCTest
import SwiftUI
@testable import LinguaVerveCore
@testable import LinguaVerveUI

final class PlayfulLearningTests: XCTestCase {

    // MARK: - 72-Topic German A1–C2 Catalog Integrity

    func testGermanPlayCatalogCoversAllSixCEFRLevelsWithTwelveTopicsEach() {
        XCTAssertEqual(GermanPlayCatalog.allTopics.count, 72, "Expected 12 topics × 6 CEFR levels = 72 German topics")

        var seenTopicIds = Set<String>()
        var seenLessonIds = Set<String>()

        for level in CEFRLevel.allCases {
            let topics = GermanPlayCatalog.topics(for: level)
            XCTAssertEqual(topics.count, 12, "Expected 12 topics for German \(level.rawValue)")

            for (idx, topic) in topics.enumerated() {
                XCTAssertEqual(topic.topicNumber, idx + 1)
                XCTAssertEqual(topic.level, level)
                XCTAssertTrue(seenTopicIds.insert(topic.id).inserted, "Duplicate topic id: \(topic.id)")

                // 6 playable nodes per topic -> 432 lessons total
                XCTAssertEqual(topic.lessons.count, 6, "Topic \(topic.id) must have 6 lessons")
                for lesson in topic.lessons {
                    XCTAssertTrue(seenLessonIds.insert(lesson.id).inserted, "Duplicate lesson id: \(lesson.id)")
                }

                // Rich Guidebook assertions
                XCTAssertFalse(topic.guidebook.plainExplanation.isEmpty)
                XCTAssertGreaterThanOrEqual(topic.guidebook.patternRows.count, 3)
                XCTAssertGreaterThanOrEqual(topic.guidebook.phrases.count, 3)

                // Mini-games, Story & Boss Quest assertions
                XCTAssertGreaterThanOrEqual(topic.builder.targetTokens.count, 5)
                XCTAssertGreaterThanOrEqual(topic.matchPairs.count, 5)
                XCTAssertEqual(topic.cloze.answers.count, 2)
                XCTAssertEqual(topic.cloze.tokens.filter { $0 == nil }.count, 2, "Audio cloze must have 2 blank slots in \(topic.id)")
                XCTAssertEqual(topic.bossQuest.objectives.count, 3, "Boss quest must have 3 win conditions in \(topic.id)")
            }
        }

        XCTAssertEqual(seenLessonIds.count, 432, "Expected 72 topics × 6 lessons = 432 total German lessons")
    }

    // MARK: - Backwards-Compatible Persistence Decoding

    func testLegacyLearnerProgressStateDecodesWithoutPlayProfile() throws {
        let legacyJSON = """
        {
          "version": 1,
          "learnerName": "Clara Bergmann",
          "completedModuleIds": ["de-a1-m1"],
          "enrolledCourseIds": ["de-intensive-a1"]
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(LearnerProgressState.self, from: legacyJSON)
        XCTAssertEqual(decoded.learnerName, "Clara Bergmann")
        XCTAssertEqual(decoded.playProfile.avatarId, .owl)
        XCTAssertEqual(decoded.playProfile.dailyXPGoal, 50)
        XCTAssertEqual(decoded.playProfile.hearts, 5)
        XCTAssertEqual(decoded.playProfile.leagueRivals.count, 6)
    }

    // MARK: - CurriculumStore XP, Quests, Chests, Profile & Zero-Login League

    func testProfileUpdateSyncsLearnerNameAndRivalPasscode() {
        let suite = "com.linguaverve.tests.play.profile.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        store.courseLevel = .B1
        store.updatePlayProfile(name: "Lina Bergmann", avatarId: .fox, dailyXPGoal: 100, soundEffectsEnabled: false)

        XCTAssertEqual(store.displayLearnerName, "Lina Bergmann")
        XCTAssertEqual(store.learnerState.learnerName, "Lina Bergmann")
        XCTAssertEqual(store.playProfile.avatarId, .fox)
        XCTAssertEqual(store.playProfile.dailyXPGoal, 100)
        XCTAssertFalse(store.playProfile.soundEffectsEnabled)
        XCTAssertTrue(store.rivalPasscode.hasPrefix("LV-LINABERG-B1-"))
    }

    func testClaimTopicChestIsIdempotentAndClimbsLeagueRank() {
        let suite = "com.linguaverve.tests.play.chest.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let initialRank = store.currentLeagueRank
        let initialXP = store.playProfile.weeklyXP

        let firstClaim = store.claimTopicChest(topicId: "de-a1-t1")
        XCTAssertEqual(firstClaim, 40)
        XCTAssertEqual(store.playProfile.weeklyXP, initialXP + 40)
        XCTAssertTrue(store.isTopicChestClaimed("de-a1-t1"))

        // Second claim on same topic must award 0 XP
        let secondClaim = store.claimTopicChest(topicId: "de-a1-t1")
        XCTAssertEqual(secondClaim, 0)

        // Earn more XP to guarantee climbing into Top 3 Promotion Zone
        store.completePlayLesson(lessonId: "de-a1-t1-l2", kind: .sentenceBuilder, baseXP: 30, comboMultiplier: 3)
        store.completePlayLesson(lessonId: "de-a1-t1-l5", kind: .bossQuest, baseXP: 30, comboMultiplier: 2)

        XCTAssertTrue(store.isPlayLessonCompleted("de-a1-t1-l2"))
        XCTAssertLessThanOrEqual(store.currentLeagueRank, initialRank)
        XCTAssertLessThanOrEqual(store.currentLeagueRank, 3, "User should have climbed into Top 3 Promotion Zone")

        // Verify Daily Quests auto-completed
        let builderQuest = store.playProfile.dailyQuests.first { $0.id == "q_builder" }
        let storyQuest = store.playProfile.dailyQuests.first { $0.id == "q_story" }
        XCTAssertEqual(builderQuest?.isCompleted, true)
        XCTAssertEqual(storyQuest?.isCompleted, true)
    }

    // MARK: - Progressive Level/Topic Gating & Jump-Ahead Placement Tests

    func testProgressiveLevelTopicAndLessonGating() {
        let suite = "com.linguaverve.tests.play.gating.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let a1Topics = GermanPlayCatalog.topics(for: .A1)
        let topic1 = a1Topics[0]
        let topic2 = a1Topics[1]
        let topic5 = a1Topics[4]

        // Default state: only A1 and A1 Topic 1 Lesson 1 are unlocked
        XCTAssertTrue(store.isPlayLevelUnlocked(.A1))
        XCTAssertFalse(store.isPlayLevelUnlocked(.A2))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1))

        XCTAssertTrue(store.isPlayTopicUnlocked(topic1))
        XCTAssertFalse(store.isPlayTopicUnlocked(topic2))
        XCTAssertFalse(store.isPlayTopicUnlocked(topic5))
        XCTAssertTrue(store.isPlayLessonUnlocked(topic1.lessons[0], in: topic1))
        XCTAssertFalse(store.isPlayLessonUnlocked(topic1.lessons[1], in: topic1))

        // Completing all playable lessons in Topic 1 naturally unlocks Topic 2
        for lesson in store.playableLessons(in: topic1) {
            store.completePlayLesson(lessonId: lesson.id, kind: lesson.kind, baseXP: 10)
        }
        XCTAssertTrue(store.isPlayTopicCompleted(topic1))
        XCTAssertTrue(store.isPlayTopicUnlocked(topic2))
        XCTAssertEqual(store.activePlayTopicNumber(for: .A1), 2)
        XCTAssertFalse(store.isPlayTopicUnlocked(topic5))

        // Passing Topic Jump-Ahead Test unlocks Topic 5 (and prior topics in A1) + awards 40 XP
        let xpBeforeTopicJump = store.playProfile.weeklyXP
        let topicJumpXP = store.unlockPlayTopicViaJumpTest(topic5)
        XCTAssertEqual(topicJumpXP, 40)
        XCTAssertEqual(store.playProfile.weeklyXP, xpBeforeTopicJump + 40)
        XCTAssertTrue(store.isPlayTopicUnlocked(topic5))
        XCTAssertEqual(store.activePlayTopicNumber(for: .A1), 5)

        // Passing CEFR Placement Test unlocks B1 (and A2) + switches to B1 + awards 80 XP
        let xpBeforeLevelJump = store.playProfile.weeklyXP
        let levelJumpXP = store.unlockPlayLevelViaPlacement(.B1)
        XCTAssertEqual(levelJumpXP, 80)
        XCTAssertEqual(store.playProfile.weeklyXP, xpBeforeLevelJump + 80)
        XCTAssertTrue(store.isPlayLevelUnlocked(.A2))
        XCTAssertTrue(store.isPlayLevelUnlocked(.B1))
        XCTAssertFalse(store.isPlayLevelUnlocked(.B2))
        XCTAssertEqual(store.courseLevel, .B1)

        let b1Topics = GermanPlayCatalog.topics(for: .B1)
        XCTAssertTrue(store.isPlayTopicUnlocked(b1Topics[0]))
        XCTAssertFalse(store.isPlayTopicUnlocked(b1Topics[1]))
    }

    func testJumpTestGeneratorProducesStandardizedQuestions() {
        let a1Topic6 = GermanPlayCatalog.topics(for: .A1)[5]
        let topicQuestions = PlayJumpTestGenerator.questions(for: .topic(a1Topic6))
        XCTAssertEqual(topicQuestions.count, 5)
        for q in topicQuestions {
            XCTAssertFalse(q.prompt.isEmpty)
            XCTAssertFalse(q.options.isEmpty)
            XCTAssertFalse(q.correctOption.isEmpty)
        }

        for level in [CEFRLevel.A2, .B1, .B2, .C1, .C2] {
            let levelQuestions = PlayJumpTestGenerator.questions(for: .level(level))
            XCTAssertEqual(levelQuestions.count, 6, "Expected 6 placement questions for \(level.rawValue)")
            for q in levelQuestions {
                XCTAssertFalse(q.prompt.isEmpty)
                XCTAssertFalse(q.options.isEmpty)
                XCTAssertFalse(q.correctOption.isEmpty)
            }
        }
    }

    func testSynthesizedSoundEffectsProduceValidPCMHeaders() {
        for effect in PlaySoundEffect.allCases {
            let wav = PlaySoundFXEngine.synthesizeWAV(for: effect)
            XCTAssertGreaterThan(wav.count, 44, "WAV for \(effect.rawValue) must include PCM payload")
            let riff = String(data: wav.prefix(4), encoding: .ascii)
            let wave = String(data: wav[8..<12], encoding: .ascii)
            XCTAssertEqual(riff, "RIFF")
            XCTAssertEqual(wave, "WAVE")
        }
    }

    func testFreshDefaultsStartAtZeroXPAndResetPlayProgressClearsState() {
        let suite = "com.linguaverve.tests.play.reset.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        XCTAssertEqual(store.playProfile.weeklyXP, 0)
        XCTAssertEqual(store.playProfile.totalXP, 0)
        XCTAssertEqual(store.playProfile.currentStreak, 0)
        XCTAssertEqual(store.playProfile.hearts, 5)
        XCTAssertEqual(store.playProfile.leagueTier, .bronze)

        store.updatePlayProfile(name: "Joseph", avatarId: .fox, dailyXPGoal: 100, soundEffectsEnabled: true)
        store.awardPlayXP(120)
        store.unlockPlayLevelViaPlacement(.B1)
        XCTAssertGreaterThan(store.playProfile.weeklyXP, 0)
        XCTAssertTrue(store.isPlayLevelUnlocked(.B1))

        store.resetPlayProgress()
        XCTAssertEqual(store.playProfile.weeklyXP, 0)
        XCTAssertEqual(store.playProfile.totalXP, 0)
        XCTAssertEqual(store.playProfile.currentStreak, 0)
        XCTAssertEqual(store.playProfile.hearts, 5)
        XCTAssertEqual(store.playProfile.leagueTier, .bronze)
        XCTAssertEqual(store.courseLevel, .A1)
        XCTAssertFalse(store.isPlayLevelUnlocked(.B1))
        XCTAssertEqual(store.displayLearnerName, "Joseph")
        XCTAssertEqual(store.playProfile.avatarId, .fox)
    }

    func testLifetimeXPRankProgressionAndAutoPromotion() {
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 0).divisionTitle, "Bronze III")
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 600).divisionTitle, "Bronze II")
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 1_100).divisionTitle, "Bronze I")
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 1_500).tier, .silver)
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 1_500).divisionTitle, "Silver III")
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 5_000).tier, .gold)
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 15_000).tier, .sapphire)
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 35_000).tier, .diamond)
        XCTAssertEqual(LeagueTier.rankProgress(forTotalXP: 41_000).divisionTitle, "Diamond · Apex Lv.2")

        let suite = "com.linguaverve.tests.play.rank.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        XCTAssertEqual(store.playProfile.leagueTier, .bronze)
        store.awardPlayXP(1_500)
        XCTAssertEqual(store.playProfile.leagueTier, .silver)
        store.awardPlayXP(3_500)
        XCTAssertEqual(store.playProfile.leagueTier, .gold)
    }

    // MARK: - PlayPath Keyboard Shortcut Policy (Typing Safety Regression)

    func testPlaySessionKeyboardPolicyNeverHijacksSpaceOrTypingOnActiveTypeItCard() {
        let typeItCard = PlayActivityCard.activeTypeIt(
            id: "type-1",
            exercise: ActiveTypeItExercise(
                promptEnglish: "I would like a coffee, please.",
                expectedTarget: "Ich möchte einen Kaffee, bitte.",
                hintPrefix: "Ich",
                grammarTip: "Use möchte for polite requests."
            )
        )

        // Focused text input on Type-It must ignore space, return, delete, and digits
        for key in [KeyEquivalent.space, .return, .delete, KeyEquivalent("1"), KeyEquivalent("a")] {
            XCTAssertEqual(
                PlaySessionKeyboardPolicy.resolve(
                    key: key,
                    card: typeItCard,
                    sessionFinished: false,
                    cardSolvedCorrectly: nil,
                    isTextInputFocused: true
                ),
                .ignored,
                "Expected key \(key) to pass through to TextField while typing"
            )
        }

        // Even if SwiftUI focus transiently reports false on an unanswered Type-It card, Space must not trigger audio
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: typeItCard,
                sessionFinished: false,
                cardSolvedCorrectly: nil,
                isTextInputFocused: false
            ),
            .ignored
        )

        // Once solved and focus has left the disabled field, Space still does not hijack, while Return advances
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: typeItCard,
                sessionFinished: false,
                cardSolvedCorrectly: true,
                isTextInputFocused: false
            ),
            .ignored
        )
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .return,
                card: typeItCard,
                sessionFinished: false,
                cardSolvedCorrectly: true,
                isTextInputFocused: false
            ),
            .advanceToNextCard
        )
    }

    func testPlaySessionKeyboardPolicyReplaysCurrentCardAudioOnlyWhenNotTypingAndNoModifiers() {
        let listenCard = PlayActivityCard.listenPickMeaning(
            id: "listen-1",
            exercise: ListenPickMeaningExercise(
                spokenTarget: "Guten Morgen, wie geht es Ihnen?",
                correctMeaning: "Good morning, how are you?",
                options: ["Good morning, how are you?", "Good night."]
            )
        )
        let clozeCard = PlayActivityCard.audioCloze(
            id: "cloze-1",
            exercise: AudioClozeExercise(
                spokenGerman: "Ich fahre mit dem Zug.",
                translation: "I travel by train.",
                tokens: ["Ich", "fahre", "mit", nil, "Zug."],
                answers: ["dem"],
                options: ["dem", "den", "der"]
            )
        )

        // Plain Space on audio cards replays the active card's spoken text
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: listenCard,
                sessionFinished: false,
                cardSolvedCorrectly: nil,
                isTextInputFocused: false
            ),
            .replayAudio("Guten Morgen, wie geht es Ihnen?")
        )
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: clozeCard,
                sessionFinished: false,
                cardSolvedCorrectly: nil,
                isTextInputFocused: false
            ),
            .replayAudio("Ich fahre mit dem Zug.")
        )

        // Any active text input or modifier key (e.g. Ctrl+Space keyboard switcher) must always pass through
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: clozeCard,
                sessionFinished: false,
                cardSolvedCorrectly: nil,
                isTextInputFocused: true
            ),
            .ignored
        )
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                modifiers: [.control],
                card: clozeCard,
                sessionFinished: false,
                cardSolvedCorrectly: nil,
                isTextInputFocused: false
            ),
            .ignored
        )
        XCTAssertEqual(
            PlaySessionKeyboardPolicy.resolve(
                key: .space,
                card: clozeCard,
                sessionFinished: true,
                cardSolvedCorrectly: true,
                isTextInputFocused: false
            ),
            .ignored
        )
    }

    @MainActor
    func testPlaySessionStoryAndQuestCheckpointsPersistAcrossStoreReloadAndClearOnCompletion() throws {
        let suiteName = "PlayfulLearningTests.Checkpoints.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let topics = store.playTopics(for: .A1, languageId: "german")
        let topic = try XCTUnwrap(topics.first)
        let lesson = try XCTUnwrap(topic.lessons.first { $0.kind == .audioCloze })
        let storyLesson = try XCTUnwrap(topic.lessons.first { $0.kind == .storyEpisode })
        let bossLesson = try XCTUnwrap(topic.lessons.first { $0.kind == .bossQuest })

        let deck = PlayLessonSessionBuilder.buildDeck(
            topic: topic,
            kind: lesson.kind,
            subStep: 1,
            levelTopics: topics,
            course: store.matchingIntensiveCourse(for: "german", level: .A1)
        )

        let sessionCP = PlaySessionCheckpoint(
            lessonId: lesson.id,
            subStep: 1,
            deck: deck,
            activeQueue: deck.cards,
            currentIndex: 2,
            mistakeQueue: [deck.cards[0]],
            isReviewingMistakes: false,
            firstTryCorrectCount: 1,
            firstTryAttemptedIds: [deck.cards[0].id, deck.cards[1].id],
            currentCombo: 1,
            bestCombo: 1
        )
        store.savePlaySessionCheckpoint(sessionCP)

        let storyCP = PlayStoryCheckpoint(
            lessonId: storyLesson.id,
            subStep: 1,
            storyTitle: topic.story.title,
            storyCursor: 2,
            bubbles: [
                PlayStoryBubbleSnapshot(speaker: "Host", isLearner: false, line: "Hallo!", gloss: "Hello!"),
                PlayStoryBubbleSnapshot(speaker: "You", isLearner: true, line: "Guten Tag!", gloss: "Good day!")
            ]
        )
        store.savePlayStoryCheckpoint(storyCP)

        let questCP = PlayQuestCheckpoint(
            lessonId: bossLesson.id,
            subStep: 1,
            questTitle: topic.bossQuest.title,
            messages: [
                PlayQuestMessageSnapshot(isUser: false, text: topic.bossQuest.openingLine),
                PlayQuestMessageSnapshot(isUser: true, text: "Guten Tag, ich heiße Alex.")
            ],
            questTurn: 1,
            metObjectiveIds: ["obj1", "obj2"],
            usedTacticChips: []
        )
        store.savePlayQuestCheckpoint(questCP)

        // Simulate closing & reopening the app with a fresh CurriculumStore backed by the same UserDefaults
        let reloaded = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let restoredSession = try XCTUnwrap(reloaded.playSessionCheckpoint(lessonId: lesson.id, subStep: 1))
        XCTAssertEqual(restoredSession.currentIndex, 2)
        XCTAssertEqual(restoredSession.mistakeQueue.count, 1)
        XCTAssertEqual(restoredSession.deck.id, deck.id)
        XCTAssertEqual(reloaded.savedCheckpointBadge(lessonId: lesson.id, subStep: 1), "Resume Card 3/6")

        let restoredStory = try XCTUnwrap(reloaded.playStoryCheckpoint(lessonId: storyLesson.id, subStep: 1))
        XCTAssertEqual(restoredStory.storyCursor, 2)
        XCTAssertEqual(restoredStory.bubbles.count, 2)
        XCTAssertEqual(reloaded.savedCheckpointBadge(lessonId: storyLesson.id, subStep: 1), "Resume Story (2 lines)")

        let restoredQuest = try XCTUnwrap(reloaded.playQuestCheckpoint(lessonId: bossLesson.id, subStep: 1))
        XCTAssertEqual(restoredQuest.metObjectiveIds.count, 2)
        XCTAssertEqual(reloaded.savedCheckpointBadge(lessonId: bossLesson.id, subStep: 1), "Resume Boss (2/3 goals)")

        // Completing the sub-lesson clears its checkpoint and increments session play count
        _ = reloaded.completePlaySubLesson(lessonId: lesson.id, kind: lesson.kind, subStep: 1)
        XCTAssertNil(reloaded.playSessionCheckpoint(lessonId: lesson.id, subStep: 1))
        XCTAssertEqual(reloaded.playSessionPlayCount(lessonId: lesson.id, subStep: 1), 1)
    }

    @MainActor
    func testDeckBuilderGuaranteesUniqueCardsWithinDeckAndFreshVarietyAcrossLessons() throws {
        let suiteName = "PlayfulLearningTests.Variety.\(UUID().uuidString)"
        let defaults = try XCTUnwrap(UserDefaults(suiteName: suiteName))
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let topics = store.playTopics(for: .A1, languageId: "german")
        let topic = try XCTUnwrap(topics.first)
        let course = store.matchingIntensiveCourse(for: "german", level: .A1)

        // 1. Verify every kind x step produces 6/6/8 cards with zero duplicate sentences or overlapping vocab match sets
        for kind in [PlayLessonKind.audioCloze, .sentenceBuilder, .vocabBlitz] {
            for step in 1...3 {
                let deck = PlayLessonSessionBuilder.buildDeck(
                    topic: topic,
                    kind: kind,
                    subStep: step,
                    levelTopics: topics,
                    course: course,
                    recentPromptKeys: store.playProfile.recentPlayPromptKeys,
                    sessionAttemptCount: 0
                )
                let expectedCount = step >= 3 ? 8 : 6
                XCTAssertEqual(deck.cards.count, expectedCount, "Expected \(expectedCount) cards for \(kind.rawValue) step \(step)")

                let sentenceSigs = deck.cards.compactMap(\.normalizedSentenceSignature)
                XCTAssertEqual(
                    Set(sentenceSigs).count,
                    sentenceSigs.count,
                    "Duplicate sentence inside single deck for \(kind.rawValue) step \(step): \(sentenceSigs)"
                )

                if kind == .vocabBlitz && step <= 2 {
                    let matchCards = deck.cards.compactMap { card -> [String]? in
                        if case .vocabMatch(_, let pairs, _) = card {
                            return pairs.map { $0.german.lowercased().trimmingCharacters(in: .whitespacesAndNewlines) }
                        }
                        return nil
                    }
                    XCTAssertGreaterThanOrEqual(matchCards.count, 2)
                    let overlap = Set(matchCards[0]).intersection(Set(matchCards[1]))
                    XCTAssertTrue(overlap.isEmpty, "Vocab Blitz step \(step) reused identical vocab between match cards: \(overlap)")
                }
            }
        }

        // 2. Verify cross-session anti-repetition: completing Lesson .1 and opening Lesson .2 yields fresh prompts
        let deck1 = PlayLessonSessionBuilder.buildDeck(
            topic: topic,
            kind: .audioCloze,
            subStep: 1,
            levelTopics: topics,
            course: course,
            recentPromptKeys: [],
            sessionAttemptCount: 0
        )
        store.recordSeenPlayPrompts(deck1.cards.map(\.promptSignature))

        let deck2 = PlayLessonSessionBuilder.buildDeck(
            topic: topic,
            kind: .sentenceBuilder,
            subStep: 1,
            levelTopics: topics,
            course: course,
            recentPromptKeys: store.playProfile.recentPlayPromptKeys,
            sessionAttemptCount: 0
        )
        let sigs1 = Set(deck1.cards.map(\.promptSignature))
        let sigs2 = Set(deck2.cards.map(\.promptSignature))
        XCTAssertTrue(sigs1.intersection(sigs2).isEmpty, "Lesson .2 repeated exact prompt signatures from Lesson .1")

        // 3. Replaying the same Audio Cloze lesson after recording seen prompts surfaces fresh unseen prompts
        let deck1Replay = PlayLessonSessionBuilder.buildDeck(
            topic: topic,
            kind: .audioCloze,
            subStep: 1,
            levelTopics: topics,
            course: course,
            recentPromptKeys: store.playProfile.recentPlayPromptKeys,
            sessionAttemptCount: 1
        )
        let replaySigs = Set(deck1Replay.cards.map(\.promptSignature))
        XCTAssertTrue(sigs1.intersection(replaySigs).isEmpty, "Replay of Lesson .1 repeated exact prompts from first run")
    }
}
