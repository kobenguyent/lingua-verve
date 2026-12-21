import XCTest
@testable import LinguaVerveCore
@testable import LinguaVerveUI

@MainActor
final class TargetLanguageVoiceOverTests: XCTestCase {

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.voiceover.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return CurriculumStore(defaults: defaults)
    }

    // 1. German speech sanitizer strips English commentary, glosses, and single English tiles while preserving pure German & dialogues
    func testGermanSanitizerRemovesEnglishGlossesCommentaryAndTilesWhilePreservingGerman() {
        // Mixed English explanation + quoted German sentence -> speak only the German quote
        let mixedCoach = "Great job! Next time say: \"Ich möchte einen Kaffee, bitte.\" Try repeating it!"
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(mixedCoach, languageId: "german"),
            "Ich möchte einen Kaffee, bitte."
        )

        // Parenthetical English translation & case abbreviations stripped; both German sides of comparison preserved
        let glossed = "Guten Morgen! (Good morning!) In die Stadt (Akk) vs. in der Stadt (Dat)"
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(glossed, languageId: "german"),
            "Guten Morgen! In die Stadt, in der Stadt"
        )

        // Em-dash English gloss dropped, while genuine German em-dash pause is preserved intact
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Guten Morgen! — Good morning!", languageId: "german"),
            "Guten Morgen!"
        )
        let germanEmDash = "Hallo Lara, mein Zug hat Verspätung — ich komme 15 Minuten später!"
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(germanEmDash, languageId: "german"),
            germanEmDash
        )

        // Shared words & cognates ("also", "her", "Hotel", "Taxi", "Berlin") are NEVER dropped
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Also, wie geht es dir?", languageId: "german"),
            "Also, wie geht es dir?"
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Wo kommst du her?", languageId: "german"),
            "Wo kommst du her?"
        )
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("Hotel", languageId: "german"), "Hotel")
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("Taxi", languageId: "german"), "Taxi")
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("Berlin", languageId: "german"), "Berlin")

        // Pure English word-bank tiles & English trap options are completely suppressed
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("tomorrow", languageId: "german"), "")
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("coffee", languageId: "german"), "")
        XCTAssertEqual(NativeAudioEngine.sanitizeToTargetLanguage("the", languageId: "german"), "")
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("This method can easily be applied.", languageId: "german"),
            ""
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Avoid literal word-for-word translation.", languageId: "german"),
            ""
        )

        // Multi-speaker German dialogues preserve speaker labels for multi-voice casting
        let dialogue = """
        Lena: Entschuldigung! Sind die Erdbeeren heute im Angebot?
        Verkäufer: Ja klar, frisch vom Hof!
        """
        let sanitizedDialogue = NativeAudioEngine.sanitizeToTargetLanguage(dialogue, languageId: "german")
        XCTAssertEqual(sanitizedDialogue, dialogue)
        let turns = NativeAudioEngine.parseDialogueTurns(sanitizedDialogue)
        XCTAssertEqual(turns.count, 2)
        XCTAssertEqual(turns[0].speaker, "Lena")
        XCTAssertEqual(turns[1].speaker, "Verkäufer")
    }

    // 2. French and Japanese sanitizers strip English meta labels, arrows, romaji, and English commentary
    func testFrenchAndJapaneseSanitizerEnforceTargetLanguageOnly() {
        let frenchContrast = "Direct : « Je finirai demain. » -> Indirect : Il a dit qu’il finirait le lendemain."
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(frenchContrast, languageId: "french"),
            "« Je finirai demain. » Il a dit qu’il finirait le lendemain."
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("J'habite à Nice. C'est correct.", languageId: "french"),
            "J'habite à Nice. C'est correct."
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Welcome! Let's practice this rule together.", languageId: "french"),
            ""
        )

        // Japanese strips romaji glosses, Kansai/Casual/Formal English labels, and English sentences
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("私は寿司が好きです。(Watashi wa sushi ga suki desu.)", languageId: "japanese"),
            "私は寿司が好きです。"
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Kansai: 明日の会議、場所ちゃうねん。三階やで。", languageId: "japanese"),
            "明日の会議、場所ちゃうねん。三階やで。"
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(
                "Casual: すごいね！企画通ったんだ！ ↔ Formal: このたびは新企画のご採択、誠におめでとうございます。",
                languageId: "japanese"
            ),
            "すごいね！企画通ったんだ！このたびは新企画のご採択、誠におめでとうございます。"
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("こんにちは！ (Hello!) Let's practice together.", languageId: "japanese"),
            "こんにちは！"
        )
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage("Hello, how are you?", languageId: "japanese"),
            ""
        )
    }

    // 3. When studying English, text passes through untouched
    func testEnglishLearningLanguagePassesThroughUnchanged() {
        let englishText = "Welcome! Let's practice \"Present Perfect\" (have + past participle)."
        XCTAssertEqual(
            NativeAudioEngine.sanitizeToTargetLanguage(englishText, languageId: "english"),
            englishText
        )
        XCTAssertFalse(NativeAudioEngine.isPredominantlyEnglish(englishText, targetLanguageId: "english"))
    }

    // 4. TipExample.speakablePhrase strips all parenthetical grammar tags while preserving both comparison halves
    func testTipExampleSpeakablePhrasePreservesFullComparisonWithoutParentheticals() {
        let ex1 = TipExample(
            source: "In die Stadt (Akk) vs. in der Stadt (Dat)",
            target: nil,
            explanation: "Motion vs location",
            audioPrompt: nil
        )
        XCTAssertEqual(ex1.speakablePhrase, "In die Stadt, in der Stadt")

        let ex2 = TipExample(
            source: "Ich habe einen Apfel (der Apfel -> einen Apfel)",
            target: nil,
            explanation: "Accusative masculine",
            audioPrompt: nil
        )
        XCTAssertEqual(ex2.speakablePhrase, "Ich habe einen Apfel")

        let ex3 = TipExample(
            source: "Written: Je ne sais pas. -> Spoken: Chais pas.",
            target: nil,
            explanation: "Spoken reduction",
            audioPrompt: "Je ne sais pas ce qu’il y a."
        )
        XCTAssertEqual(ex3.speakablePhrase, "Je ne sais pas ce qu’il y a.")
    }

    // 5. AI Coach reply parser enforces target-language-only spokenText when languageId is provided
    func testAICoachParseCoachReplyFiltersEnglishForNonEnglishTargets() {
        let mixedGermanReply = """
        Sehr gut gemacht! Morgen fahren wir zusammen nach München. (Tomorrow we are driving to Munich together.)
        Here is a quick tip: remember verb-second word order after "Morgen".
        """
        let parsedGerman = AIClientService.parseCoachReply(mixedGermanReply, skill: .speaking, languageId: "german")
        XCTAssertTrue(parsedGerman.spokenText.contains("Sehr gut gemacht!"))
        XCTAssertTrue(parsedGerman.spokenText.contains("Morgen fahren wir zusammen nach München."))
        XCTAssertFalse(parsedGerman.spokenText.contains("Tomorrow"))
        XCTAssertFalse(parsedGerman.spokenText.contains("verb-second"))

        // Pure English writing feedback when studying German yields empty spokenText so the Listen button stays hidden
        let pureEnglishFeedback = """
        Your essay has a strong structure and clear thesis statement. Try replacing repetitive connectors with stronger transitions in paragraph two.
        """
        let parsedWritingGerman = AIClientService.parseCoachReply(pureEnglishFeedback, skill: .writing, languageId: "german")
        XCTAssertEqual(parsedWritingGerman.spokenText, "")
        XCTAssertFalse(parsedWritingGerman.displayBody.isEmpty)

        // When studying English, spokenText remains full English
        let parsedWritingEnglish = AIClientService.parseCoachReply(pureEnglishFeedback, skill: .writing, languageId: "english")
        XCTAssertTrue(parsedWritingEnglish.spokenText.contains("strong structure"))
    }

    // 6. All 216 non-English Play Path topics & generated Spot-the-Trap cards have pure target-language spoken prompts
    func testAllNonEnglishPlayTopicsHavePureTargetLanguageTrapsAndBossOpenings() {
        let store = makeIsolatedStore()
        var checkedTopics = 0
        var checkedTrapCards = 0

        for lang in ["german", "french", "japanese"] {
            for level in CEFRLevel.allCases {
                let course = store.bundle.intensiveCourses.first { $0.languageId == lang && $0.level == level }
                let topics = store.playTopics(for: level, languageId: lang)
                for topic in topics {
                    checkedTopics += 1
                    XCTAssertFalse(
                        NativeAudioEngine.isPredominantlyEnglish(topic.guidebook.trapRight, targetLanguageId: lang),
                        "guidebook.trapRight leaked English in \(topic.id): \(topic.guidebook.trapRight)"
                    )
                    XCTAssertFalse(
                        NativeAudioEngine.isPredominantlyEnglish(topic.guidebook.trapWrong, targetLanguageId: lang),
                        "guidebook.trapWrong leaked English in \(topic.id): \(topic.guidebook.trapWrong)"
                    )
                    XCTAssertFalse(
                        NativeAudioEngine.isPredominantlyEnglish(topic.bossQuest.openingLine, targetLanguageId: lang),
                        "bossQuest.openingLine leaked English in \(topic.id): \(topic.bossQuest.openingLine)"
                    )

                    // Specifically verify Spot-the-Trap cards built with curriculum practiceQuestions never contain English options
                    for step in 1...3 {
                        let deck = PlayTemplateEngine.buildDeck(
                            topic: topic,
                            kind: step == 1 ? .audioCloze : (step == 2 ? .sentenceBuilder : .vocabBlitz),
                            subStep: step,
                            levelTopics: topics,
                            course: course
                        )
                        for card in deck.cards {
                            if case .spotTheTrap(_, let ex) = card {
                                checkedTrapCards += 1
                                XCTAssertFalse(
                                    NativeAudioEngine.isPredominantlyEnglish(ex.naturalSentence, targetLanguageId: lang),
                                    "SpotTheTrap naturalSentence leaked English in \(topic.id): \(ex.naturalSentence)"
                                )
                                XCTAssertFalse(
                                    NativeAudioEngine.isPredominantlyEnglish(ex.trapSentence, targetLanguageId: lang),
                                    "SpotTheTrap trapSentence leaked English in \(topic.id): \(ex.trapSentence)"
                                )
                            }
                        }
                    }
                }
            }
        }

        XCTAssertEqual(checkedTopics, 216)
        XCTAssertGreaterThan(checkedTrapCards, 100)
    }
}
