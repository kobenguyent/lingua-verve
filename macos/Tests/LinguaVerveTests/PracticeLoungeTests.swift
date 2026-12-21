import XCTest
@testable import LinguaVerveCore

@MainActor
final class PracticeLoungeTests: XCTestCase {

    // MARK: - 1. Catalog Loading & Multi-Language Invariants

    func testPracticeLoungeCatalogLoadsAllFourLanguagesWithoutBundleModuleCrash() {
        let service = PracticeLoungeCatalogService()
        for lang in ["german", "french", "english", "japanese"] {
            XCTAssertGreaterThanOrEqual(service.crosswords(for: lang).count, 2, "Expected >= 2 crosswords for \(lang)")
            XCTAssertGreaterThanOrEqual(service.connections(for: lang).count, 2, "Expected >= 2 connections for \(lang)")
            XCTAssertGreaterThanOrEqual(service.funnyReadings(for: lang).count, 2, "Expected >= 2 funny readings for \(lang)")
            XCTAssertGreaterThanOrEqual(service.madLibs(for: lang).count, 1, "Expected >= 1 mad lib for \(lang)")
        }
    }

    func testAllCuratedCrosswordsHaveValidIntersectionsAndZeroAdjacencyCollisions() {
        let service = PracticeLoungeCatalogService()
        XCTAssertFalse(service.catalog.crosswords.isEmpty)
        for puzzle in service.catalog.crosswords {
            let issues = PracticeLoungeEngine.validateCrossword(puzzle)
            XCTAssertTrue(issues.isEmpty, "Crossword \(puzzle.id) failed invariants: \(issues.joined(separator: "; "))")
        }
    }

    func testJapaneseCrosswordsProvideKanaBankCoveringAllGridCharacters() {
        let service = PracticeLoungeCatalogService()
        let jaCrosswords = service.crosswords(for: "japanese")
        XCTAssertFalse(jaCrosswords.isEmpty)
        for puzzle in jaCrosswords {
            XCTAssertTrue(puzzle.isKanaBoard, "\(puzzle.id) should be flagged as Kana board")
            let bankSet = Set(puzzle.kanaBank)
            for row in puzzle.grid {
                for ch in row.compactMap({ $0 }) {
                    XCTAssertTrue(bankSet.contains(ch), "\(puzzle.id) kanaBank missing '\(ch)'")
                }
            }
        }
    }

    func testAllCuratedConnectionsHaveSixteenUniqueWordsAcrossFourTiers() {
        let service = PracticeLoungeCatalogService()
        XCTAssertFalse(service.catalog.connections.isEmpty)
        for puzzle in service.catalog.connections {
            let issues = PracticeLoungeEngine.validateConnections(puzzle)
            XCTAssertTrue(issues.isEmpty, "Connections \(puzzle.id) invalid: \(issues.joined(separator: "; "))")
        }
    }

    // MARK: - 2. Diacritic Matching & Dynamic Crossword Builder

    func testCrosswordDiacriticTolerantMatcherAcceptsFoldedAndCanonicalForms() {
        XCTAssertTrue(CrosswordCharacterMatcher.matches(input: "e", expected: "ë", isKana: false))
        XCTAssertTrue(CrosswordCharacterMatcher.matches(input: "u", expected: "ü", isKana: false))
        XCTAssertTrue(CrosswordCharacterMatcher.matches(input: "ss", expected: "ß", isKana: false))
        XCTAssertTrue(CrosswordCharacterMatcher.matches(input: "K", expected: "k", isKana: false))
        XCTAssertFalse(CrosswordCharacterMatcher.matches(input: "a", expected: "e", isKana: false))

        // Japanese Kana stays exact (no cross-kana folding)
        XCTAssertTrue(CrosswordCharacterMatcher.matches(input: "あ", expected: "あ", isKana: true))
        XCTAssertFalse(CrosswordCharacterMatcher.matches(input: "あ", expected: "い", isKana: true))
    }

    func testDynamicCrosswordBuilderSynthesizesValidGridOrFallsBackGracefully() {
        let candidates: [PracticeLoungeEngine.CrosswordWordCandidate] = [
            .init(displayWord: "Kaffee", clue: "morning drink", isWeakWord: true, mistakeRecordId: "m1"),
            .init(displayWord: "Katze", clue: "purring pet"),
            .init(displayWord: "Freund", clue: "close friend"),
            .init(displayWord: "Themen", clue: "discussion topics"),
            .init(displayWord: "Apfel", clue: "crisp fruit"),
            .init(displayWord: "Essen", clue: "food / to eat"),
            .init(displayWord: "Lesen", clue: "to read")
        ]
        let generated = PracticeLoungeEngine.buildDynamicCrossword(
            languageId: "german",
            cefrLevel: .A2,
            candidates: candidates,
            title: "Dynamic Mini",
            subtitle: "Generated"
        )
        XCTAssertNotNil(generated)
        if let generated {
            XCTAssertTrue(PracticeLoungeEngine.validateCrossword(generated).isEmpty)
            XCTAssertGreaterThanOrEqual(generated.clues.count, 4)
        }

        // Disjoint tiny set gracefully returns nil so caller falls back to curated catalog
        let sparse = PracticeLoungeEngine.buildDynamicCrossword(
            languageId: "german",
            cefrLevel: .A1,
            candidates: [.init(displayWord: "xyz", clue: "one"), .init(displayWord: "qwp", clue: "two")],
            title: "Sparse",
            subtitle: "Fallback"
        )
        XCTAssertNil(sparse)
    }

    // MARK: - 3. Audio Vocab Bingo & Stealth Weak-Word Weaving

    func testAudioBingoWeavesUpToThreeStealthWeakWordsAndDetectsAllEightWinLines() {
        let mistakes = [
            PlayMistakeRecord(languageId: "german", topicId: "t1", cefrLevel: .A2, templateKind: "cloze", prompt: "p1", solution: "gemütlich", meaning: "cozy"),
            PlayMistakeRecord(languageId: "german", topicId: "t1", cefrLevel: .A2, templateKind: "cloze", prompt: "p2", solution: "Rechnung", meaning: "bill"),
            PlayMistakeRecord(languageId: "german", topicId: "t1", cefrLevel: .A2, templateKind: "cloze", prompt: "p3", solution: "überrascht", meaning: "surprised"),
            PlayMistakeRecord(languageId: "german", topicId: "t1", cefrLevel: .A2, templateKind: "cloze", prompt: "p4", solution: "Bahnhof", meaning: "station")
        ]
        let board = PracticeLoungeEngine.buildBingoBoard(
            languageId: "german",
            cefrLevel: .A2,
            topics: [],
            mistakes: mistakes,
            stealthEnabled: true,
            gridSize: 3,
            seed: 42
        )
        XCTAssertEqual(board.tiles.count, 9)
        XCTAssertEqual(board.weakWordCount, 3, "At most 3 weak words should be woven into a 3×3 board")
        XCTAssertEqual(Set(board.callerQueueIds), Set(board.tiles.map(\.id)))

        let disabledBoard = PracticeLoungeEngine.buildBingoBoard(
            languageId: "german",
            cefrLevel: .A2,
            topics: [],
            mistakes: mistakes,
            stealthEnabled: false,
            gridSize: 3,
            seed: 42
        )
        XCTAssertEqual(disabledBoard.weakWordCount, 0)

        // All 8 lines on a 3×3 board
        let expectedLines: [Set<Int>] = [
            [0, 1, 2], [3, 4, 5], [6, 7, 8],
            [0, 3, 6], [1, 4, 7], [2, 5, 8],
            [0, 4, 8], [2, 4, 6]
        ]
        for line in expectedLines {
            let detected = PracticeLoungeEngine.bingoWinningLines(stampedIndices: line, gridSize: 3)
            XCTAssertEqual(detected.count, 1, "Failed to detect winning line \(line)")
        }
        XCTAssertTrue(PracticeLoungeEngine.bingoWinningLines(stampedIndices: [0, 1, 4], gridSize: 3).isEmpty)
    }

    // MARK: - 4. Word Connections Evaluator & Mad Libs Renderer

    func testWordConnectionsEvaluatorDetectsMatchOneAwayAndMiss() throws {
        let puzzle = try XCTUnwrap(PracticeLoungeCatalogService().connections(for: "german").first)
        let firstGroup = puzzle.groups[0]
        let secondGroup = puzzle.groups[1]

        let match = PracticeLoungeEngine.evaluateConnectionsSelection(firstGroup.words, puzzle: puzzle, solvedGroupIds: [])
        XCTAssertEqual(match, .matched(firstGroup))

        let oneAwayWords = Array(firstGroup.words.prefix(3)) + [secondGroup.words[0]]
        let oneAway = PracticeLoungeEngine.evaluateConnectionsSelection(oneAwayWords, puzzle: puzzle, solvedGroupIds: [])
        XCTAssertEqual(oneAway, .oneAway)

        let missWords = [firstGroup.words[0], firstGroup.words[1], secondGroup.words[0], secondGroup.words[1]]
        let miss = PracticeLoungeEngine.evaluateConnectionsSelection(missWords, puzzle: puzzle, solvedGroupIds: [])
        XCTAssertEqual(miss, .miss)

        // Already solved group no longer matches
        let alreadySolved = PracticeLoungeEngine.evaluateConnectionsSelection(firstGroup.words, puzzle: puzzle, solvedGroupIds: [firstGroup.id])
        XCTAssertEqual(alreadySolved, .miss)
    }

    func testMadLibRendererSubstitutesAllSlotsCleanlyInTargetAndEnglish() throws {
        let template = try XCTUnwrap(PracticeLoungeCatalogService().madLibs(for: "german").first)
        var picks: [String: MadLibChoice] = [:]
        for slot in template.slots {
            picks[slot.slotKey] = slot.choices.first
        }
        let rendered = PracticeLoungeEngine.renderMadLib(template: template, picks: picks)
        XCTAssertFalse(rendered.targetText.contains("{{"))
        XCTAssertFalse(rendered.englishText.contains("{{"))
        XCTAssertTrue(rendered.targetText.contains(picks["animal"]?.word ?? ""))
        XCTAssertTrue(rendered.englishText.contains(picks["animal"]?.meaning ?? ""))
    }

    // MARK: - 5. Backward-Compatible Decoding & Store Economy

    func testPlayProfileStateDecodesLegacyJSONWithoutPracticeLoungeKey() throws {
        let legacyJSON = """
        {
          "totalXP": 250,
          "currentStreak": 4,
          "soundEffectsEnabled": true
        }
        """.data(using: .utf8)!

        let decoded = try JSONDecoder().decode(PlayProfileState.self, from: legacyJSON)
        XCTAssertEqual(decoded.totalXP, 250)
        XCTAssertEqual(decoded.practiceLounge.paceMode, .cozy)
        XCTAssertTrue(decoded.practiceLounge.stealthMistakesEnabled)
        XCTAssertEqual(decoded.practiceLounge.dailyStampedGames, [])
        XCTAssertEqual(decoded.practiceLounge.totalGamesPlayed, 0)
    }

    func testCurriculumStoreCompletesPracticeLoungeGameAwardsXPStampsAndResolvesStealthMistake() {
        let suiteName = "com.linguaverve.tests.practicelounge.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defer { defaults.removePersistentDomain(forName: suiteName) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let mistake = PlayMistakeRecord(
            languageId: "german",
            topicId: "de-a2-t1",
            cefrLevel: .A2,
            templateKind: "cloze",
            prompt: "Cozy",
            solution: "gemütlich",
            meaning: "cozy"
        )
        store.recordPlayMistake(mistake)
        XCTAssertEqual(store.playMistakes(for: "german").count, 1)

        // First completion stamps today + awards scaled XP + 1/2 stealth hit
        let firstAward = store.completePracticeLoungeGame(
            kind: .audioBingo,
            puzzleId: "bingo-de-1",
            languageId: "german",
            cefrLevel: .A2,
            clearedMistakeIds: [mistake.id]
        )
        XCTAssertGreaterThan(firstAward.totalXP, 0)
        XCTAssertTrue(store.isPracticeGameStampedToday(.audioBingo))
        XCTAssertEqual(store.dailyPracticeStamps().count, 1)
        XCTAssertEqual(store.playMistakes(for: "german").count, 1, "Mistake should resolve on 2nd clean hit")

        // Second completion on same day tapers base XP to 10 AND resolves the stealth weak word
        let secondAward = store.completePracticeLoungeGame(
            kind: .audioBingo,
            puzzleId: "bingo-de-2",
            languageId: "german",
            cefrLevel: .A2,
            clearedMistakeIds: [mistake.id]
        )
        XCTAssertEqual(secondAward.baseXP, 10)
        XCTAssertEqual(store.playMistakes(for: "german").count, 0)
        XCTAssertEqual(store.playProfile.resolvedMistakesCount, 1)

        // Save story word persists into lounge words bank
        store.saveLoungeWord(languageId: "german", word: "Pfannkuchen", meaning: "Berlin jelly donut")
        XCTAssertEqual(store.savedLoungeWords(for: "german").count, 1)
        XCTAssertEqual(store.savedLoungeWords(for: "german").first?.word, "Pfannkuchen")
    }

    // MARK: - 6. AI Service MEM-002 Guardrail & Offline Fallback

    func testAIPracticeLoungeServiceSkipsAppleIntelligence3BAndFallsBackOffline() async {
        let service = AIPracticeLoungeService()
        let appleConfig = AIProviderConfig(provider: .appleFoundation, endpoint: "", model: "Apple Intelligence", apiKey: "")
        XCTAssertFalse(AIPracticeLoungeService.canGenerateLongForm(with: appleConfig))

        let storyResult = await service.generateFunnyReading(
            languageId: "german",
            cefrLevel: .A2,
            weakWords: ["gemütlich"],
            config: appleConfig
        )
        if case .fallbackToOffline(let reason) = storyResult {
            XCTAssertTrue(reason.localizedCaseInsensitiveContains("curated") || reason.localizedCaseInsensitiveContains("Connect"))
        } else {
            XCTFail("Expected safe offline fallback for Apple Intelligence 3B")
        }

        let unconfigured = AIProviderConfig(provider: .openai, endpoint: "", model: "", apiKey: "")
        let connResult = await service.generateConnections(languageId: "french", cefrLevel: .B1, config: unconfigured)
        if case .fallbackToOffline = connResult {
            // Expected safe fallback
        } else {
            XCTFail("Expected offline fallback when AI is not configured")
        }
    }
}
