import XCTest
@testable import LinguaVerveCore

final class LearningHoursAnalyticsTests: XCTestCase {

    private var utcCalendar: Calendar {
        var cal = Calendar(identifier: .gregorian)
        cal.timeZone = TimeZone(secondsFromGMT: 0)!
        return cal
    }

    private func makeDate(year: Int, month: Int, day: Int, hour: Int, minute: Int = 0) -> Date {
        let comps = DateComponents(
            calendar: utcCalendar,
            timeZone: utcCalendar.timeZone,
            year: year,
            month: month,
            day: day,
            hour: hour,
            minute: minute
        )
        return utcCalendar.date(from: comps)!
    }

    private func makeIsolatedStore() -> CurriculumStore {
        let suiteName = "com.linguaverve.tests.learninghours.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)
        return CurriculumStore(defaults: defaults)
    }

    func testActiveTimeTrackingExcludesBackgroundAndIdleTime() {
        let store = makeIsolatedStore()
        let start = makeDate(year: 2026, month: 12, day: 9, hour: 19, minute: 0)

        let token = store.beginLearningSession(
            activity: .playPath,
            languageId: "german",
            cefrLevel: .A1,
            now: start,
            uptime: 1000
        )

        // 60s of active foreground learning
        store.tickLearningSession(uptime: 1060)
        XCTAssertEqual(store.liveStudySessionSeconds, 60)

        // App backgrounds for 10 minutes (600s) -> must NOT be counted
        store.pauseLearningSession(uptime: 1060)
        store.resumeLearningSession(uptime: 1660)
        store.tickLearningSession(uptime: 1720) // +60s active after resume
        XCTAssertEqual(store.liveStudySessionSeconds, 120)

        // User leaves app open idle until 2220 (last interaction was 1660 -> idle cutoff at 1840 = +120s remaining)
        store.tickLearningSession(uptime: 2220)
        XCTAssertEqual(store.liveStudySessionSeconds, 240)

        // User interacts again at 2500 and studies another 30s -> resumes cleanly
        store.recordLearningInteraction(uptime: 2500)
        store.recordLearningSessionOutcome(accuracyPercent: 92, xpEarned: 25)
        store.endLearningSession(
            token: token,
            now: start.addingTimeInterval(1530),
            uptime: 2530,
            calendar: utcCalendar
        )

        XCTAssertEqual(store.learnerState.studyTimeSessions.count, 1)
        let saved = store.learnerState.studyTimeSessions[0]
        XCTAssertEqual(saved.activeSeconds, 270)
        XCTAssertEqual(saved.accuracyPercent, 92)
        XCTAssertEqual(saved.xpEarned, 25)
        XCTAssertEqual(saved.activityKind, .playPath)
    }

    func testSub15SecondAccidentalSessionIsDiscarded() {
        let store = makeIsolatedStore()
        let start = makeDate(year: 2026, month: 12, day: 9, hour: 10, minute: 0)
        let token = store.beginLearningSession(activity: .fieldManual, now: start, uptime: 500)
        store.endLearningSession(token: token, now: start.addingTimeInterval(10), uptime: 510, calendar: utcCalendar)

        XCTAssertTrue(store.learnerState.studyTimeSessions.isEmpty)
    }

    func testMidnightSplitCreatesTwoAccurateDayEntries() {
        let start = makeDate(year: 2026, month: 12, day: 8, hour: 23, minute: 45)
        let end = makeDate(year: 2026, month: 12, day: 9, hour: 0, minute: 15)

        let split = LearningPatternAnalyzer.splitAcrossMidnight(
            startedAt: start,
            endedAt: end,
            activeSeconds: 1800,
            activityKind: .playPath,
            languageId: "german",
            cefrLevel: .A1,
            accuracyPercent: 95,
            xpEarned: 30,
            calendar: utcCalendar
        )

        XCTAssertEqual(split.count, 2)
        XCTAssertEqual(split[0].dayKey, "2026-12-08")
        XCTAssertEqual(split[1].dayKey, "2026-12-09")
        XCTAssertEqual(split[0].activeSeconds + split[1].activeSeconds, 1800)
        XCTAssertEqual(split[0].activeSeconds, 900)
        XCTAssertEqual(split[1].activeSeconds, 900)
    }

    func testNinetyDayCompactionPreservesExactLifetimeTotals() {
        let ref = makeDate(year: 2026, month: 12, day: 9, hour: 18, minute: 0)
        let oldDate = makeDate(year: 2026, month: 8, day: 1, hour: 19, minute: 0)
        let recentDate = makeDate(year: 2026, month: 12, day: 8, hour: 19, minute: 0)

        let sessions = [
            StudyTimeSession(
                startedAt: oldDate,
                endedAt: oldDate.addingTimeInterval(1200),
                dayKey: "2026-08-01",
                activeSeconds: 1200,
                activityKind: .classicCourse,
                languageId: "german",
                accuracyPercent: 88
            ),
            StudyTimeSession(
                startedAt: recentDate,
                endedAt: recentDate.addingTimeInterval(1800),
                dayKey: "2026-12-08",
                activeSeconds: 1800,
                activityKind: .playPath,
                languageId: "german",
                accuracyPercent: 96
            )
        ]

        let compacted = LearningPatternAnalyzer.compactOldSessions(
            sessions: sessions,
            rollups: [],
            retentionDays: 90,
            referenceDate: ref,
            calendar: utcCalendar
        )

        XCTAssertEqual(compacted.sessions.count, 1)
        XCTAssertEqual(compacted.sessions[0].dayKey, "2026-12-08")
        XCTAssertEqual(compacted.rollups.count, 1)
        XCTAssertEqual(compacted.rollups[0].totalSeconds, 1200)

        let snapshot = LearningPatternAnalyzer.analyze(
            sessions: compacted.sessions,
            rollups: compacted.rollups,
            dailyGoalMinutes: 30,
            referenceDate: ref,
            calendar: utcCalendar
        )
        XCTAssertEqual(snapshot.lifetimeSeconds, 3000)
        XCTAssertEqual(snapshot.lifetimeSessionCount, 2)
    }

    func testPatternAnalyzerDetectsPeakEveningWindowWeekendDropAndSuggestions() {
        // 2026-12-09 is a Wednesday
        let ref = makeDate(year: 2026, month: 12, day: 9, hour: 20, minute: 0)
        var sessions: [StudyTimeSession] = []

        // Strong weekday evening sessions (Mon, Tue, Wed, Thu, Fri) -> 30-40m each, 94% acc, Play Path only (0% AI Coach)
        let weekdayOffsets = [0, -1, -2, -5, -6]
        for offset in weekdayOffsets {
            let day = utcCalendar.date(byAdding: .day, value: offset, to: ref)!
            let key = LearningPatternAnalyzer.dayKey(from: day, calendar: utcCalendar)
            let secs = offset == 0 ? 24 * 60 : 35 * 60 // Today is 24m (6m left for 30m goal!)
            sessions.append(
                StudyTimeSession(
                    startedAt: day,
                    endedAt: day.addingTimeInterval(TimeInterval(secs)),
                    dayKey: key,
                    activeSeconds: secs,
                    activityKind: .playPath,
                    languageId: "german",
                    cefrLevel: .A1,
                    accuracyPercent: 94,
                    xpEarned: 40
                )
            )
        }

        let snapshot = LearningPatternAnalyzer.analyze(
            sessions: sessions,
            rollups: [],
            dailyGoalMinutes: 30,
            referenceDate: ref,
            calendar: utcCalendar
        )

        XCTAssertEqual(snapshot.todayMinutes, 24)
        XCTAssertEqual(snapshot.peakWindow, .evening)
        XCTAssertEqual(snapshot.peakWindowAccuracy, 94)
        XCTAssertGreaterThan(snapshot.weekdayAverageMinutes, snapshot.weekendAverageMinutes)
        XCTAssertEqual(snapshot.suggestions.count, 3)

        let suggestionIds = Set(snapshot.suggestions.map(\.id))
        XCTAssertTrue(suggestionIds.contains("peak-window-evening"))
        XCTAssertTrue(suggestionIds.contains("daily-goal-pacing"))
    }

    func testJSONBackupAndLegacyDecodingPreserveLearningHoursAndGoal() throws {
        let store = makeIsolatedStore()
        store.setDailyLearningGoal(minutes: 45)
        let start = makeDate(year: 2026, month: 12, day: 9, hour: 19, minute: 0)
        let token = store.beginLearningSession(activity: .aiCoach, languageId: "german", cefrLevel: .A2, now: start, uptime: 100)
        store.recordLearningInteraction(uptime: 250)
        store.recordLearningInteraction(uptime: 400)
        store.recordLearningInteraction(uptime: 550)
        store.endLearningSession(token: token, now: start.addingTimeInterval(600), uptime: 700, calendar: utcCalendar)

        let exported = store.exportProgressJSON()

        let restoredStore = makeIsolatedStore()
        try restoredStore.importProgressJSON(exported)
        XCTAssertEqual(restoredStore.learnerState.dailyLearningGoalMinutes, 45)
        XCTAssertEqual(restoredStore.learnerState.studyTimeSessions.count, 1)
        XCTAssertEqual(restoredStore.learnerState.studyTimeSessions[0].activeSeconds, 600)

        // Legacy JSON without new fields must decode cleanly with safe defaults
        let legacyJSON = #"{"version":1,"completedModuleIds":[],"enrolledCourseIds":[],"preTestHistory":[],"examHistory":[],"aiSessionHistory":[],"activityLog":[],"studyDays":[],"unitProgress":{}}"#
        let decodedLegacy = try JSONDecoder().decode(LearnerProgressState.self, from: Data(legacyJSON.utf8))
        XCTAssertEqual(decodedLegacy.dailyLearningGoalMinutes, 30)
        XCTAssertTrue(decodedLegacy.studyTimeSessions.isEmpty)
        XCTAssertTrue(decodedLegacy.dailyStudyRollups.isEmpty)
    }

    func testCrashSafePeriodicCheckpointAndTerminateFlushNeverDoubleCountOrDropData() {
        let suiteName = "com.linguaverve.tests.learninghours.crashsafe.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let store = CurriculumStore(defaults: defaults)
        let start = makeDate(year: 2026, month: 12, day: 9, hour: 20, minute: 0)
        _ = store.beginLearningSession(activity: .playPath, languageId: "german", cefrLevel: .A1, now: start, uptime: 100)

        // Tick 65s -> triggers automatic 60s checkpoint in place without leaking wall-clock Date()
        store.tickLearningSession(uptime: 165, calendar: utcCalendar)
        XCTAssertEqual(store.learnerState.studyTimeSessions.count, 1)
        XCTAssertEqual(store.learnerState.studyTimeSessions[0].activeSeconds, 65)
        XCTAssertEqual(store.learnerState.studyTimeSessions[0].dayKey, "2026-12-09")

        // Tick another 35s (total 100s) -> snapshot must NOT double-count the 65s already checkpointed
        store.recordLearningInteraction(uptime: 180, calendar: utcCalendar)
        store.tickLearningSession(uptime: 200, calendar: utcCalendar)
        let midSnapshot = store.learningAnalyticsSnapshot(referenceDate: start.addingTimeInterval(100), calendar: utcCalendar)
        XCTAssertEqual(midSnapshot.lifetimeSeconds, 100)

        // Simulate abrupt app quit (Cmd+Q) mid-session -> flushes exact 100s synchronously to UserDefaults
        store.flushAllBeforeTermination(now: start.addingTimeInterval(100), uptime: 200, calendar: utcCalendar)

        // Reload fresh store from same UserDefaults -> all 100s intact, single clean session record
        let reloaded = CurriculumStore(defaults: defaults)
        XCTAssertEqual(reloaded.learnerState.studyTimeSessions.count, 1)
        XCTAssertEqual(reloaded.learnerState.studyTimeSessions[0].activeSeconds, 100)
    }

    func testLocalBackupManagerWritesAtomicRollingSnapshotsPrunesAndRestoresAfterReset() throws {
        let tempDir = FileManager.default.temporaryDirectory
            .appendingPathComponent("linguaverve-backup-unit-\(UUID().uuidString)", isDirectory: true)
        defer { try? FileManager.default.removeItem(at: tempDir) }

        let manager = LocalBackupManager(backupDirectory: tempDir, maxDailySnapshots: 3)
        let state = LearnerProgressState(dailyLearningGoalMinutes: 50)

        // Write 5 consecutive days -> only newest 3 daily snapshots + latest.json should remain
        for day in 1...5 {
            let date = makeDate(year: 2026, month: 12, day: day, hour: 19, minute: 0)
            try manager.writeSnapshot(state, now: date, calendar: utcCalendar)
        }

        let dailyFiles = manager.listDailySnapshotURLs()
        XCTAssertEqual(dailyFiles.count, 3)
        XCTAssertEqual(dailyFiles.map(\.lastPathComponent), [
            "linguaverve-backup-2026-12-05.json",
            "linguaverve-backup-2026-12-04.json",
            "linguaverve-backup-2026-12-03.json"
        ])
        XCTAssertTrue(FileManager.default.fileExists(atPath: manager.latestBackupURL.path))

        // Verify CurriculumStore auto-backup survives explicit reset and restores via restoreLatestLocalBackup()
        let suiteName = "com.linguaverve.tests.localbackup.\(UUID().uuidString)"
        let defaults = UserDefaults(suiteName: suiteName)!
        defaults.removePersistentDomain(forName: suiteName)

        let storeBackupDir = tempDir.appendingPathComponent("store-backups", isDirectory: true)
        let store = CurriculumStore(defaults: defaults, backupDirectory: storeBackupDir)
        store.setDailyLearningGoal(minutes: 60)
        let start = makeDate(year: 2026, month: 12, day: 9, hour: 19, minute: 0)
        let token = store.beginLearningSession(activity: .playPath, languageId: "german", cefrLevel: .A1, now: start, uptime: 100)
        store.endLearningSession(token: token, now: start.addingTimeInterval(120), uptime: 220, calendar: utcCalendar)

        // User accidentally hits Reset -> UserDefaults resets, but local backup file remains intact
        store.resetLearnerProgress()
        XCTAssertEqual(store.learnerState.studyTimeSessions.count, 0)
        XCTAssertEqual(store.learnerState.dailyLearningGoalMinutes, 30)

        // Restoring latest local backup brings everything back
        try store.restoreLatestLocalBackup()
        XCTAssertEqual(store.learnerState.dailyLearningGoalMinutes, 60)
        XCTAssertEqual(store.learnerState.studyTimeSessions.count, 1)
        XCTAssertEqual(store.learnerState.studyTimeSessions[0].activeSeconds, 120)
    }

    func testEducatorEngineDetectsSkillGapForgettingCurveAndMassedCramming() {
        let ref = makeDate(year: 2026, month: 12, day: 9, hour: 19, minute: 0)
        // 3 sessions crammed on a single day 3 days ago (triggers comeback guard + spacing cram warning)
        let threeDaysAgo = makeDate(year: 2026, month: 12, day: 6, hour: 19, minute: 0)
        let key = LearningPatternAnalyzer.dayKey(from: threeDaysAgo, calendar: utcCalendar)
        let sessions = (0..<3).map { idx in
            StudyTimeSession(
                startedAt: threeDaysAgo.addingTimeInterval(TimeInterval(idx * 1200)),
                endedAt: threeDaysAgo.addingTimeInterval(TimeInterval(idx * 1200 + 1200)),
                dayKey: key,
                activeSeconds: 1200,
                activityKind: .playPath,
                languageId: "german",
                cefrLevel: .A1,
                accuracyPercent: 90
            )
        }

        let skillAvgs: [SkillType: (average: Int, samples: Int)] = [
            .reading: (90, 2),
            .listening: (58, 2),
            .writing: (78, 2),
            .speaking: (74, 2)
        ]

        let snapshot = LearningPatternAnalyzer.analyze(
            sessions: sessions,
            rollups: [],
            dailyGoalMinutes: 30,
            skillAverages: skillAvgs,
            currentCEFRLevel: .A1,
            referenceDate: ref,
            calendar: utcCalendar
        )

        let ids = Set(snapshot.suggestions.map(\.id))
        XCTAssertTrue(ids.contains("retrieval-comeback"))
        XCTAssertTrue(ids.contains("skill-gap-listening"))
        let skillCard = snapshot.suggestions.first(where: { $0.id == "skill-gap-listening" })
        XCTAssertEqual(skillCard?.targetSkill, .listening)
        XCTAssertFalse(skillCard?.scienceNote.isEmpty ?? true)
        XCTAssertFalse(skillCard?.protocolBadge.isEmpty ?? true)
    }
}
