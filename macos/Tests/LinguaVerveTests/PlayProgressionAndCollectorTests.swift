import XCTest
@testable import LinguaVerveCore

@MainActor
final class PlayProgressionAndCollectorTests: XCTestCase {

    // MARK: - 1. Science-Backed XP Economy & Anti-Farming

    func testXPCalculatorRewardsSubStepMasteryAndCapsMasteredReplays() {
        let learn = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 1, cefrLevel: .A1, accuracyPercent: 80))
        let practice = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 2, cefrLevel: .A1, accuracyPercent: 80))
        let master = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 3, cefrLevel: .A1, accuracyPercent: 80))
        XCTAssertEqual(learn.totalXP, 15)
        XCTAssertEqual(practice.totalXP, 20)
        XCTAssertEqual(master.totalXP, 30)

        // Accuracy bonus: 100% -> +10, 92% -> +5
        let perfect = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 1, cefrLevel: .A1, accuracyPercent: 100))
        XCTAssertEqual(perfect.accuracyBonusXP, 10)
        XCTAssertEqual(perfect.totalXP, 25)

        let sharp = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 1, cefrLevel: .A1, accuracyPercent: 92))
        XCTAssertEqual(sharp.accuracyBonusXP, 5)
        XCTAssertEqual(sharp.totalXP, 20)

        // Anti-farming: replaying already 3/3 mastered lesson yields flat 5 XP
        let replay = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .vocabBlitz, subStep: 3, cefrLevel: .A1, accuracyPercent: 100, isReplayOfMastered: true))
        XCTAssertEqual(replay.totalXP, PlayXPCalculator.masteredReplayXP)
    }

    func testXPCalculatorAppliesCEFRScalingSoftDailyTaperAndPerks() {
        // CEFR C2 scaling (1.75x): 30 * 1.75 = 52.5 -> 53
        let c2Master = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .sentenceBuilder, subStep: 3, cefrLevel: .C2, accuracyPercent: 80))
        XCTAssertEqual(c2Master.baseXP, 53)
        XCTAssertEqual(c2Master.totalXP, 53)

        // Soft daily taper beyond 300 XP/day -> 50% XP
        let tapered = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .sentenceBuilder, subStep: 3, cefrLevel: .A1, accuracyPercent: 100, dailyXPEarnedBefore: 320))
        XCTAssertTrue(tapered.wasSoftTapered)
        XCTAssertEqual(tapered.totalXP, 20) // (30 + 10) * 0.5

        // Gold Laureate (+15% on 3/3 Master)
        let goldBonus = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 3, cefrLevel: .A1, accuracyPercent: 100, equippedAvatar: .goldLaureate))
        XCTAssertEqual(goldBonus.perkBonusXP, 6) // 15% of 40
        XCTAssertEqual(goldBonus.totalXP, 46)

        // Sapphire Dragon (+50% on Mistakes Bank)
        let mistakeBonus = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 1, cefrLevel: .A1, accuracyPercent: 100, isMistakesBankPractice: true, equippedAvatar: .sapphireDragon))
        XCTAssertEqual(mistakeBonus.perkBonusXP, 13) // 50% of (15 + 10) = 12.5 -> 13
        XCTAssertEqual(mistakeBonus.totalXP, 38)

        // Kyoto Kitsune (+20 XP on 2nd language today)
        let polyglot = PlayXPCalculator.lessonXP(for: PlayXPLessonInput(lessonKind: .audioCloze, subStep: 1, cefrLevel: .A1, accuracyPercent: 80, equippedAvatar: .kyotoKitsune, isSecondLanguageTodayBonus: true))
        XCTAssertEqual(polyglot.perkBonusXP, 20)
        XCTAssertEqual(polyglot.totalXP, 35)

        // Vault Keymaster (+15 XP on chests & finales)
        XCTAssertEqual(PlayXPCalculator.topicChestXP(equippedAvatar: .owl), 40)
        XCTAssertEqual(PlayXPCalculator.topicChestXP(equippedAvatar: .vaultKeymaster), 55)
        XCTAssertEqual(PlayXPCalculator.levelFinaleXP(for: .B2, equippedAvatar: .vaultKeymaster), 665)
    }

    // MARK: - 2. Collector Unlock Gates & Permanent Retention

    func testAllEightCollectorMedallionsAndFourFramesGateAccurately() {
        var profile = PlayProfileState()
        let emptyExams: [ExamAttemptRecord] = []

        // Starters unlocked from day 1; exclusives locked
        for starter in PlayAvatarID.starterCases {
            XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: starter, profile: profile, activeStudyDays: 0, effectiveStreak: 0, examHistory: emptyExams).isUnlocked)
        }
        for exclusive in PlayAvatarID.exclusiveCases {
            XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: exclusive, profile: profile, activeStudyDays: 0, effectiveStreak: 0, examHistory: emptyExams).isUnlocked)
        }

        // 1. Flame Phoenix: 14d streak + 2,000 XP
        profile.totalXP = 2_000
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .flamePhoenix, profile: profile, activeStudyDays: 13, effectiveStreak: 13, examHistory: emptyExams).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .flamePhoenix, profile: profile, activeStudyDays: 14, effectiveStreak: 14, examHistory: emptyExams).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .flame, profile: profile, effectiveStreak: 14).isUnlocked)

        // 2. Vault Keymaster: 12 Topic Chests
        profile.claimedChestTopicIds = (1...11).map { "t\($0)" }
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .vaultKeymaster, profile: profile, activeStudyDays: 14, effectiveStreak: 14, examHistory: emptyExams).isUnlocked)
        profile.claimedChestTopicIds.append("t12")
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .vaultKeymaster, profile: profile, activeStudyDays: 14, effectiveStreak: 14, examHistory: emptyExams).isUnlocked)

        // 3. Berlin Owl: A1 Finale + 30 Active Days + 5,000 XP
        profile.claimedLevelFinaleRawValues = ["A1"]
        profile.totalXP = 5_000
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .berlinOwl, profile: profile, activeStudyDays: 29, effectiveStreak: 1, examHistory: emptyExams).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .berlinOwl, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: emptyExams).isUnlocked)

        // 4. Silver Sentinel: Gold League (5,000 XP) + 25 Perfect Lessons
        profile.perfectLessonCount = 24
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .silverSentinel, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: emptyExams).isUnlocked)
        profile.perfectLessonCount = 25
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .silverSentinel, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: emptyExams).isUnlocked)

        // 5. Gold Laureate: 36 Gold 3/3 Lessons + Pass 1 Exam Mock
        for i in 1...36 { profile.lessonSubStepProgress["l\(i)"] = 3 }
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .goldLaureate, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: emptyExams).isUnlocked)
        let passedA1Exam = ExamAttemptRecord(
            id: "ex-1", timestamp: "2026-12-01T10:00:00Z", examId: "de-a1", examTitle: "Goethe A1",
            alignedCertificate: "Goethe-Zertifikat A1", languageId: "german", level: .A1,
            mode: "strict", durationUsedSeconds: 1200, overallScore: 82, passed: true,
            officialGradeLabel: "Gut", skills: [:], writingSubmission: nil, speakingTranscript: nil,
            questionReviews: nil, writingNotes: nil, speakingNotes: nil, aiAssessment: nil
        )
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .goldLaureate, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: [passedA1Exam]).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .gold, profile: profile, effectiveStreak: 1).isUnlocked)

        // 6. Kyoto Kitsune: 3,000+ XP in 2 languages
        profile.xpByLanguage = ["german": 3_500, "japanese": 2_900]
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .kyotoKitsune, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: [passedA1Exam]).isUnlocked)
        profile.xpByLanguage["japanese"] = 3_000
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .kyotoKitsune, profile: profile, activeStudyDays: 30, effectiveStreak: 1, examHistory: [passedA1Exam]).isUnlocked)

        // 7. Sapphire Dragon: Sapphire (15k XP) + 60 Mistakes Cleared + 60 Active Days
        profile.totalXP = 15_000
        profile.resolvedMistakesCount = 59
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .sapphireDragon, profile: profile, activeStudyDays: 60, effectiveStreak: 1, examHistory: [passedA1Exam]).isUnlocked)
        profile.resolvedMistakesCount = 60
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .sapphireDragon, profile: profile, activeStudyDays: 60, effectiveStreak: 1, examHistory: [passedA1Exam]).isUnlocked)

        // 8. Diamond Astrolabe: Diamond (35k XP) + B2+ Finale & Exam Pass + 120 Active Days
        profile.totalXP = 35_000
        profile.claimedLevelFinaleRawValues.append("german-B2")
        let passedB2Exam = ExamAttemptRecord(
            id: "ex-2", timestamp: "2026-12-10T10:00:00Z", examId: "de-b2", examTitle: "Goethe B2",
            alignedCertificate: "Goethe-Zertifikat B2", languageId: "german", level: .B2,
            mode: "strict", durationUsedSeconds: 1800, overallScore: 84, passed: true,
            officialGradeLabel: "Gut", skills: [:], writingSubmission: nil, speakingTranscript: nil,
            questionReviews: nil, writingNotes: nil, speakingNotes: nil, aiAssessment: nil
        )
        XCTAssertFalse(PlayCollectorUnlockEvaluator.progress(for: .diamondAstrolabe, profile: profile, activeStudyDays: 119, effectiveStreak: 1, examHistory: [passedB2Exam]).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .diamondAstrolabe, profile: profile, activeStudyDays: 120, effectiveStreak: 1, examHistory: [passedB2Exam]).isUnlocked)
        XCTAssertTrue(PlayCollectorUnlockEvaluator.progress(for: .diamond, profile: profile, effectiveStreak: 1).isUnlocked)
    }

    // MARK: - 3. Flame Phoenix Streak Shield & Equip Guard

    func testFlamePhoenixStreakShieldBridgesSingleMissedDay() {
        let suite = "com.linguaverve.tests.streak.shield.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suite)!
        defer { defaults.removePersistentDomain(forName: suite) }

        let store = CurriculumStore(defaults: defaults, persistSynchronously: true)
        let cal = Calendar(identifier: .gregorian)
        let day1 = cal.date(from: DateComponents(year: 2026, month: 12, day: 1, hour: 12))!

        // Cannot equip locked Flame Phoenix initially
        store.updatePlayProfile(name: "Joseph", avatarId: .flamePhoenix, dailyXPGoal: 50, soundEffectsEnabled: true)
        XCTAssertEqual(store.playProfile.avatarId, .owl)

        // Study 14 consecutive days (150 XP/day = 2,100 XP) -> automatically unlocks Flame Phoenix!
        for offset in 0..<14 {
            let day = cal.date(byAdding: .day, value: offset, to: day1)!
            store.awardPlayXP(150, today: day)
        }
        let day14 = cal.date(byAdding: .day, value: 13, to: day1)!
        XCTAssertTrue(store.isAvatarUnlocked(.flamePhoenix, referenceDate: day14))
        XCTAssertEqual(store.pendingCollectorUnlock?.avatarId, .flamePhoenix)

        // Skip day 15 (1 missed day), then check streak on day 16
        let day16 = cal.date(byAdding: .day, value: 15, to: day1)!
        // Without Flame Phoenix equipped, streak drops to 0 on day 16 (before studying)
        XCTAssertEqual(store.studyStreak(referenceDate: day16), 0)

        // Equip unlocked Flame Phoenix -> Streak Shield bridges the 1 missed day!
        store.equipCollectorIdentity(avatarId: .flamePhoenix, frameId: .flame)
        XCTAssertEqual(store.playProfile.avatarId, .flamePhoenix)
        XCTAssertEqual(store.playProfile.avatarFrameId, .flame)
        XCTAssertEqual(store.studyStreak(referenceDate: day16), 14)
    }

    // MARK: - 4. Bundled 3D-Enamel PNG Medallion Assets Verification

    func testAllEightCollectorMedallionPNGsResolveInCoreResourceBundle() throws {
        for avatar in PlayAvatarID.exclusiveCases {
            let assetName = try XCTUnwrap(avatar.assetResourceName, "\(avatar.rawValue) must declare an assetResourceName")
            let url = try XCTUnwrap(
                CoreResourceBundle.avatarImageURL(named: assetName),
                "Missing bundled medallion PNG for \(assetName)"
            )
            let data = try Data(contentsOf: url)
            XCTAssertGreaterThan(data.count, 5_000, "Medallion PNG \(assetName) looks unexpectedly small")
        }
    }

    // MARK: - 5. Legacy PlayProfileState Codable Backwards Compatibility

    func testLegacyPlayProfileJSONDecodesSafelyWithCollectorDefaults() throws {
        let legacyJSON = """
        {
          "avatarId": "fox",
          "dailyXPGoal": 50,
          "dailyXPEarned": 20,
          "weeklyXP": 120,
          "totalXP": 645,
          "currentStreak": 4,
          "hearts": 5
        }
        """.data(using: .utf8)!
        let decoded = try JSONDecoder().decode(PlayProfileState.self, from: legacyJSON)
        XCTAssertEqual(decoded.avatarId, .fox)
        XCTAssertEqual(decoded.avatarFrameId, .classic)
        XCTAssertTrue(decoded.unlockedAvatarIds.isEmpty)
        XCTAssertTrue(decoded.unlockedFrameIds.isEmpty)
        XCTAssertEqual(decoded.totalXP, 645)
        XCTAssertEqual(decoded.perfectLessonCount, 0)
        XCTAssertEqual(decoded.resolvedMistakesCount, 0)
    }
}
