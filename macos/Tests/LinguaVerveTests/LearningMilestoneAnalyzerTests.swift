import XCTest
@testable import LinguaVerveCore

final class LearningMilestoneAnalyzerTests: XCTestCase {

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.milestones.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        return CurriculumStore(defaults: defaults, persistSynchronously: true)
    }

    func testColdStartProducesValidStarterMilestone() {
        let store = makeIsolatedStore()
        let snapshot = store.progressMilestoneSnapshot(languageId: "french")

        XCTAssertEqual(snapshot.languageId, "french")
        XCTAssertEqual(snapshot.languageName, "French")
        XCTAssertEqual(snapshot.primaryMilestone.category, .topicChest)
        XCTAssertEqual(snapshot.primaryMilestone.actionTarget, .playPath)
        XCTAssertFalse(snapshot.quickWinMilestones.isEmpty)
        XCTAssertEqual(snapshot.playPathMastery.goldMasteredLessons, 0)
        XCTAssertEqual(snapshot.playPathMastery.accuracyTrend, .insufficientData)
    }

    func testUnifiedCEFRProgressReflectsPlayPathWithoutClassicUnits() {
        let unified = CEFRLevelUnifiedProgress(level: .B1, playPathPercent: 40, classicCoursePercent: 0)
        XCTAssertEqual(unified.combinedPercent, 40)

        let blended = CEFRLevelUnifiedProgress(level: .A2, playPathPercent: 80, classicCoursePercent: 40)
        XCTAssertEqual(blended.combinedPercent, 66)
    }

    func testSuggestionsUseActiveLanguageWithoutHardcodedGerman() {
        let now = Date()
        let todayKey = LearningPatternAnalyzer.dayKey(from: now)
        let sessions: [StudyTimeSession] = (0..<4).map { idx in
            let startOffset = TimeInterval(-idx * 3600)
            let endOffset = TimeInterval(-idx * 3600 + 900)
            return StudyTimeSession(
                startedAt: now.addingTimeInterval(startOffset),
                endedAt: now.addingTimeInterval(endOffset),
                dayKey: todayKey,
                activeSeconds: 900,
                activityKind: .playPath,
                languageId: "french",
                cefrLevel: .A1,
                accuracyPercent: 88,
                xpEarned: 25
            )
        }

        let snapshot = LearningPatternAnalyzer.analyze(
            sessions: sessions,
            rollups: [],
            dailyGoalMinutes: 30,
            skillAverages: [.speaking: (55, 2), .reading: (82, 2)],
            currentCEFRLevel: .A1,
            languageId: "french",
            unresolvedMistakesCount: 6,
            readyForGoldCount: 4,
            referenceDate: now
        )

        XCTAssertTrue(snapshot.suggestions.contains { $0.id == "mistakes-bank-review" && $0.actionTarget == .practiceHub })
        XCTAssertTrue(snapshot.suggestions.contains { $0.id == "gold-mastery-push" && $0.actionTarget == .playPath })
        for suggestion in snapshot.suggestions {
            XCTAssertFalse(suggestion.title.contains("German"), "Unexpected German leak in title: \(suggestion.title)")
            XCTAssertFalse(suggestion.detail.contains("German"), "Unexpected German leak in detail: \(suggestion.detail)")
            XCTAssertFalse(suggestion.scienceNote.contains("German"), "Unexpected German leak in scienceNote: \(suggestion.scienceNote)")
        }
    }

    func testDeepLinkNavigationRoutesToExactCourseWorkspaceMode() {
        let store = makeIsolatedStore()

        store.navigateToSuggestionTarget(.practiceHub)
        XCTAssertEqual(store.activeWorkspace, .courses)
        XCTAssertEqual(store.courseWorkspaceMode, .practice)

        store.navigateToSuggestionTarget(.classicCourses)
        XCTAssertEqual(store.activeWorkspace, .courses)
        XCTAssertEqual(store.courseWorkspaceMode, .classic)

        store.navigateToSuggestionTarget(.playPath)
        XCTAssertEqual(store.activeWorkspace, .courses)
        XCTAssertEqual(store.courseWorkspaceMode, .playPath)
    }

    func testPlaySubLessonLogsActivityAndSessionOutcome() {
        let store = makeIsolatedStore()
        _ = store.beginLearningSession(activity: .playPath, languageId: "german", cefrLevel: .A1)
        let topics = store.playTopics(for: .A1, languageId: "german")
        guard let lesson = topics.first?.lessons.first(where: { $0.kind != .bonusChest }) else {
            return XCTFail("Expected at least one A1 Play Path lesson")
        }

        let beforeCount = store.learnerState.activityLog.count
        _ = store.completePlaySubLessonWithEconomy(
            lessonId: lesson.id,
            kind: lesson.kind,
            subStep: 1,
            languageId: "german",
            cefrLevel: .A1,
            accuracyPercent: 92
        )

        XCTAssertEqual(store.learnerState.activityLog.count, beforeCount + 1)
        XCTAssertEqual(store.learnerState.activityLog.first?.type, "play-lesson")
        XCTAssertEqual(store.learnerState.activityLog.first?.score, 92)
    }

    func testDiscreteStepCountBoundsSmallVsLargeTargets() {
        let topicChest = MilestoneItem(
            id: "t1",
            category: .topicChest,
            title: "Topic 4",
            subtitle: "Test",
            currentValue: 4,
            targetValue: 6,
            progressFraction: 4.0 / 6.0,
            progressLabel: "4 of 6",
            remainingLabel: "2 left",
            accent: .sky,
            actionTarget: .playPath,
            ctaLabel: "Continue",
            targetLanguageId: "german",
            targetLevel: .B1
        )
        XCTAssertEqual(topicChest.discreteStepCount, 6)

        let leagueXP = MilestoneItem(
            id: "l1",
            category: .league,
            title: "Gold League",
            subtitle: "Test",
            currentValue: 4820,
            targetValue: 5000,
            progressFraction: 0.96,
            progressLabel: "4,820 / 5,000 XP",
            remainingLabel: "180 XP left",
            accent: .gold,
            actionTarget: .playPath,
            ctaLabel: "Earn XP",
            targetLanguageId: "german",
            targetLevel: .B1
        )
        XCTAssertNil(leagueXP.discreteStepCount)
    }
}
