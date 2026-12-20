import Foundation

/// Pure, deterministic learning-hours pattern analyzer & offline suggestion engine.
public enum LearningPatternAnalyzer {

    /// Minimum number of sessions before declaring a statistical Peak Focus Window.
    public static let minimumSessionsForPeakWindow = 3

    /// Computes a full analytics snapshot from persisted sessions, compacted rollups, skill diagnostics, and optional live active seconds.
    public static func analyze(
        sessions: [StudyTimeSession],
        rollups: [DailyStudyRollup],
        dailyGoalMinutes: Int,
        liveSessionSeconds: Int = 0,
        liveActivityKind: StudyActivityKind? = nil,
        skillAverages: [SkillType: (average: Int, samples: Int)] = [:],
        currentCEFRLevel: CEFRLevel = .A1,
        languageId: String = "all",
        unresolvedMistakesCount: Int = 0,
        readyForGoldCount: Int = 0,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> LearningAnalyticsSnapshot {
        let clampedGoal = max(5, min(240, dailyGoalMinutes))
        let todayKey = dayKey(from: referenceDate, calendar: calendar)
        let normLang = languageId == "all" ? "all" : LearningLanguage.normalize(languageId)
        let filteredSessions = normLang == "all" ? sessions : sessions.filter { $0.languageId == normLang }
        let filteredRollups = normLang == "all" ? rollups : []

        // 1. Aggregate daily seconds across sessions + rollups
        var secondsByDay: [String: Int] = [:]
        var lifetimeSeconds = max(0, liveSessionSeconds)
        var lifetimeSessionCount = filteredSessions.count

        for rollup in filteredRollups {
            secondsByDay[rollup.dayKey, default: 0] += rollup.totalSeconds
            lifetimeSeconds += rollup.totalSeconds
            lifetimeSessionCount += rollup.sessionCount
        }
        for session in filteredSessions {
            secondsByDay[session.dayKey, default: 0] += session.activeSeconds
            lifetimeSeconds += session.activeSeconds
        }
        if liveSessionSeconds > 0 {
            secondsByDay[todayKey, default: 0] += liveSessionSeconds
        }

        let todaySeconds = secondsByDay[todayKey, default: 0]
        let todayMinutes = todaySeconds / 60
        let todayProgressFraction = min(1.0, Double(todaySeconds) / Double(clampedGoal * 60))

        // 2. Build 7-day & 14-day series + Week-over-Week comparison
        let series14 = buildDailySeries(
            days: 14,
            secondsByDay: secondsByDay,
            dailyGoalMinutes: clampedGoal,
            referenceDate: referenceDate,
            calendar: calendar
        )
        let series7 = Array(series14.suffix(7))
        let prev7 = Array(series14.prefix(7))

        let sevenDayMinutes = series7.reduce(0) { $0 + $1.minutes }
        let prevSevenDayMinutes = prev7.reduce(0) { $0 + $1.minutes }
        let wowDelta: Int? = {
            guard prevSevenDayMinutes >= 5 else { return nil }
            let delta = Double(sevenDayMinutes - prevSevenDayMinutes) / Double(prevSevenDayMinutes) * 100.0
            return Int(delta.rounded())
        }()

        let sevenDayGoalHitCount = series7.filter(\.metGoal).count

        // 3. Average session length (using recent granular sessions if available, else lifetime average)
        let avgSessionMinutes: Int = {
            if !filteredSessions.isEmpty {
                let total = filteredSessions.reduce(0) { $0 + $1.activeSeconds }
                return max(1, Int((Double(total) / Double(filteredSessions.count) / 60.0).rounded()))
            }
            guard lifetimeSessionCount > 0 else { return 0 }
            return max(1, Int((Double(lifetimeSeconds) / Double(lifetimeSessionCount) / 60.0).rounded()))
        }()

        // 4. Peak Focus Window (Morning / Afternoon / Evening / Late Night)
        var bucketSeconds: [StudyTimeBucket: Int] = [:]
        var bucketCounts: [StudyTimeBucket: Int] = [:]
        var bucketAccSum: [StudyTimeBucket: Int] = [:]
        var bucketAccSamples: [StudyTimeBucket: Int] = [:]

        for rollup in filteredRollups {
            for (rawBucket, secs) in rollup.secondsByBucket {
                if let bucket = StudyTimeBucket(rawValue: rawBucket) {
                    bucketSeconds[bucket, default: 0] += secs
                }
            }
        }
        for session in filteredSessions {
            let bucket = StudyTimeBucket.from(date: session.startedAt, calendar: calendar)
            bucketSeconds[bucket, default: 0] += session.activeSeconds
            bucketCounts[bucket, default: 0] += 1
            if let acc = session.accuracyPercent {
                bucketAccSum[bucket, default: 0] += acc
                bucketAccSamples[bucket, default: 0] += 1
            }
        }
        if liveSessionSeconds > 0 {
            let liveBucket = StudyTimeBucket.from(date: referenceDate, calendar: calendar)
            bucketSeconds[liveBucket, default: 0] += liveSessionSeconds
        }

        let maxBucketSeconds = max(1, bucketSeconds.values.max() ?? 1)
        let peakBucket: StudyTimeBucket? = {
            guard lifetimeSessionCount >= minimumSessionsForPeakWindow else { return nil }
            // Score combines total study time with accuracy bonus when available
            let candidates = StudyTimeBucket.allCases.filter { bucketSeconds[$0, default: 0] > 0 }
            return candidates.max { lhs, rhs in
                let lhsSecs = Double(bucketSeconds[lhs, default: 0])
                let rhsSecs = Double(bucketSeconds[rhs, default: 0])
                let lhsAcc = bucketAccSamples[lhs, default: 0] > 0
                    ? Double(bucketAccSum[lhs, default: 0]) / Double(bucketAccSamples[lhs, default: 0])
                    : 85.0
                let rhsAcc = bucketAccSamples[rhs, default: 0] > 0
                    ? Double(bucketAccSum[rhs, default: 0]) / Double(bucketAccSamples[rhs, default: 0])
                    : 85.0
                return (lhsSecs * (0.75 + lhsAcc / 400.0)) < (rhsSecs * (0.75 + rhsAcc / 400.0))
            }
        }()

        let bucketStats: [TimeBucketStat] = StudyTimeBucket.allCases.map { bucket in
            let secs = bucketSeconds[bucket, default: 0]
            let samples = bucketAccSamples[bucket, default: 0]
            let avgAcc = samples > 0 ? Int((Double(bucketAccSum[bucket, default: 0]) / Double(samples)).rounded()) : nil
            return TimeBucketStat(
                bucket: bucket,
                totalMinutes: secs / 60,
                sessionCount: bucketCounts[bucket, default: 0],
                averageAccuracy: avgAcc,
                shareOfMax: secs > 0 ? min(1.0, Double(secs) / Double(maxBucketSeconds)) : 0,
                isPeak: bucket == peakBucket
            )
        }
        let peakWindowAccuracy = peakBucket.flatMap { bucket in
            bucketStats.first(where: { $0.bucket == bucket })?.averageAccuracy
        }

        // 5. Activity Mix (7-day window if active, else lifetime)
        let sevenDayKeys = Set(series7.map(\.dayKey))
        var activitySeconds: [StudyActivityKind: Int] = [:]
        let recentSevenDaySessions = filteredSessions.filter { sevenDayKeys.contains($0.dayKey) }
        if !recentSevenDaySessions.isEmpty || liveSessionSeconds > 0 {
            for s in recentSevenDaySessions {
                activitySeconds[s.activityKind, default: 0] += s.activeSeconds
            }
            if liveSessionSeconds > 0, let liveKind = liveActivityKind {
                activitySeconds[liveKind, default: 0] += liveSessionSeconds
            }
        } else {
            for r in filteredRollups {
                for (raw, secs) in r.secondsByActivity {
                    if let kind = StudyActivityKind(rawValue: raw) {
                        activitySeconds[kind, default: 0] += secs
                    }
                }
            }
            for s in filteredSessions {
                activitySeconds[s.activityKind, default: 0] += s.activeSeconds
            }
        }

        let totalActivitySeconds = max(1, activitySeconds.values.reduce(0, +))
        let activityMix: [ActivityMixStat] = StudyActivityKind.allCases
            .compactMap { kind in
                let secs = activitySeconds[kind, default: 0]
                guard secs > 0 else { return nil }
                let pct = max(1, Int((Double(secs) / Double(totalActivitySeconds) * 100.0).rounded()))
                return ActivityMixStat(kind: kind, totalMinutes: max(1, secs / 60), sharePercent: pct)
            }
            .sorted { $0.totalMinutes > $1.totalMinutes }

        // 6. Weekday vs Weekend Rhythm (across 14-day window)
        let (weekdayAvg, weekendAvg) = computeWeekdayVsWeekendAverages(
            series14: series14,
            referenceDate: referenceDate,
            calendar: calendar
        )

        // 7. Compute spacing & recency diagnostics for SLA Educator Suggestions
        let activeDaysLast7 = series7.filter { $0.minutes > 0 }.count
        let daysSinceLastSession: Int? = {
            if liveSessionSeconds > 0 { return 0 }
            guard let latestDate = filteredSessions.map(\.endedAt).max() else { return nil }
            let startToday = calendar.startOfDay(for: referenceDate)
            let startLatest = calendar.startOfDay(for: latestDate)
            return max(0, calendar.dateComponents([.day], from: startLatest, to: startToday).day ?? 0)
        }()

        let suggestions = generateSuggestions(
            dailyGoalMinutes: clampedGoal,
            todayMinutes: todayMinutes,
            sevenDayMinutes: sevenDayMinutes,
            activeDaysLast7: activeDaysLast7,
            daysSinceLastSession: daysSinceLastSession,
            lifetimeSeconds: lifetimeSeconds,
            lifetimeSessionCount: lifetimeSessionCount,
            avgSessionMinutes: avgSessionMinutes,
            peakBucket: peakBucket,
            peakAccuracy: peakWindowAccuracy,
            weekdayAvg: weekdayAvg,
            weekendAvg: weekendAvg,
            activityMix: activityMix,
            skillAverages: skillAverages,
            currentCEFRLevel: currentCEFRLevel,
            languageId: normLang,
            unresolvedMistakesCount: unresolvedMistakesCount,
            readyForGoldCount: readyForGoldCount
        )

        return LearningAnalyticsSnapshot(
            dailyGoalMinutes: clampedGoal,
            todayMinutes: todayMinutes,
            todayProgressFraction: todayProgressFraction,
            sevenDayMinutes: sevenDayMinutes,
            previousSevenDayMinutes: prevSevenDayMinutes,
            weekOverWeekDeltaPercent: wowDelta,
            lifetimeSeconds: lifetimeSeconds,
            lifetimeSessionCount: lifetimeSessionCount,
            averageSessionMinutes: avgSessionMinutes,
            sevenDayGoalHitCount: sevenDayGoalHitCount,
            peakWindow: peakBucket,
            peakWindowAccuracy: peakWindowAccuracy,
            dailySeries7: series7,
            dailySeries14: series14,
            bucketStats: bucketStats,
            activityMix: activityMix,
            weekdayAverageMinutes: weekdayAvg,
            weekendAverageMinutes: weekendAvg,
            suggestions: suggestions
        )
    }

    // MARK: - Midnight Splitting & 90-Day Compaction Helpers

    /// Splits a session that crosses local midnight into clean per-day sessions so daily rings & bars stay exact.
    public static func splitAcrossMidnight(
        startedAt: Date,
        endedAt: Date,
        activeSeconds: Int,
        activityKind: StudyActivityKind,
        languageId: String,
        cefrLevel: CEFRLevel?,
        accuracyPercent: Int?,
        xpEarned: Int,
        calendar: Calendar = .current
    ) -> [StudyTimeSession] {
        guard activeSeconds > 0 else { return [] }
        let safeEnd = max(startedAt, endedAt)
        let startKey = dayKey(from: startedAt, calendar: calendar)
        let endKey = dayKey(from: safeEnd, calendar: calendar)

        if startKey == endKey {
            return [
                StudyTimeSession(
                    startedAt: startedAt,
                    endedAt: safeEnd,
                    dayKey: startKey,
                    activeSeconds: activeSeconds,
                    activityKind: activityKind,
                    languageId: languageId,
                    cefrLevel: cefrLevel,
                    accuracyPercent: accuracyPercent,
                    xpEarned: xpEarned
                )
            ]
        }

        // Split proportionally across midnight boundary
        let nextMidnight = calendar.startOfDay(for: safeEnd)
        let totalSpan = max(1.0, safeEnd.timeIntervalSince(startedAt))
        let firstRatio = min(0.95, max(0.05, nextMidnight.timeIntervalSince(startedAt) / totalSpan))
        let firstSeconds = max(1, Int((Double(activeSeconds) * firstRatio).rounded()))
        let secondSeconds = max(1, activeSeconds - firstSeconds)

        let firstEnd = nextMidnight.addingTimeInterval(-1)
        return [
            StudyTimeSession(
                startedAt: startedAt,
                endedAt: firstEnd,
                dayKey: startKey,
                activeSeconds: firstSeconds,
                activityKind: activityKind,
                languageId: languageId,
                cefrLevel: cefrLevel,
                accuracyPercent: accuracyPercent,
                xpEarned: 0
            ),
            StudyTimeSession(
                startedAt: nextMidnight,
                endedAt: safeEnd,
                dayKey: endKey,
                activeSeconds: secondSeconds,
                activityKind: activityKind,
                languageId: languageId,
                cefrLevel: cefrLevel,
                accuracyPercent: accuracyPercent,
                xpEarned: xpEarned
            )
        ]
    }

    /// Compacts sessions older than `retentionDays` (default 90) into `DailyStudyRollup` entries.
    public static func compactOldSessions(
        sessions: [StudyTimeSession],
        rollups: [DailyStudyRollup],
        retentionDays: Int = 90,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> (sessions: [StudyTimeSession], rollups: [DailyStudyRollup]) {
        guard let cutoff = calendar.date(byAdding: .day, value: -retentionDays, to: calendar.startOfDay(for: referenceDate)) else {
            return (sessions, rollups)
        }
        var kept: [StudyTimeSession] = []
        var rollupMap: [String: DailyStudyRollup] = Dictionary(uniqueKeysWithValues: rollups.map { ($0.dayKey, $0) })

        for session in sessions {
            if session.startedAt < cutoff {
                var entry = rollupMap[session.dayKey] ?? DailyStudyRollup(dayKey: session.dayKey)
                entry.absorb(session, calendar: calendar)
                rollupMap[session.dayKey] = entry
            } else {
                kept.append(session)
            }
        }

        let sortedRollups = rollupMap.values.sorted { $0.dayKey < $1.dayKey }
        return (kept, sortedRollups)
    }

    /// Formats a local calendar day key (`YYYY-MM-DD`).
    public static func dayKey(from date: Date, calendar: Calendar = .current) -> String {
        let comps = calendar.dateComponents([.year, .month, .day], from: date)
        return String(format: "%04d-%02d-%02d", comps.year ?? 2026, comps.month ?? 1, comps.day ?? 1)
    }

    // MARK: - Private Helpers

    private static func buildDailySeries(
        days: Int,
        secondsByDay: [String: Int],
        dailyGoalMinutes: Int,
        referenceDate: Date,
        calendar: Calendar
    ) -> [DailyStudyBarPoint] {
        let todayStart = calendar.startOfDay(for: referenceDate)
        let weekdaySymbols = calendar.shortWeekdaySymbols

        return (0..<days).reversed().compactMap { offset -> DailyStudyBarPoint? in
            guard let date = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { return nil }
            let key = dayKey(from: date, calendar: calendar)
            let mins = secondsByDay[key, default: 0] / 60
            let wdIndex = max(0, min(weekdaySymbols.count - 1, calendar.component(.weekday, from: date) - 1))
            let label = weekdaySymbols[wdIndex]
            return DailyStudyBarPoint(
                dayKey: key,
                shortLabel: label,
                minutes: mins,
                metGoal: mins >= dailyGoalMinutes,
                isToday: offset == 0
            )
        }
    }

    private static func computeWeekdayVsWeekendAverages(
        series14: [DailyStudyBarPoint],
        referenceDate: Date,
        calendar: Calendar
    ) -> (weekdayAvg: Int, weekendAvg: Int) {
        let todayStart = calendar.startOfDay(for: referenceDate)
        var weekdaySum = 0, weekdayCount = 0
        var weekendSum = 0, weekendCount = 0

        for (index, point) in series14.enumerated() {
            let offset = (series14.count - 1) - index
            guard let date = calendar.date(byAdding: .day, value: -offset, to: todayStart) else { continue }
            let wd = calendar.component(.weekday, from: date) // 1 = Sun, 7 = Sat
            if wd == 1 || wd == 7 {
                weekendSum += point.minutes
                weekendCount += 1
            } else {
                weekdaySum += point.minutes
                weekdayCount += 1
            }
        }
        let wdAvg = weekdayCount > 0 ? Int((Double(weekdaySum) / Double(weekdayCount)).rounded()) : 0
        let weAvg = weekendCount > 0 ? Int((Double(weekendSum) / Double(weekendCount)).rounded()) : 0
        return (wdAvg, weAvg)
    }

    /// Goethe-Institut approximate cumulative guided-study hours per CEFR level.
    public static func cefrBenchmarkHours(for level: CEFRLevel) -> Int {
        switch level {
        case .A1: return 80
        case .A2: return 180
        case .B1: return 350
        case .B2: return 600
        case .C1: return 800
        case .C2: return 1000
        }
    }

    private static func generateSuggestions(
        dailyGoalMinutes: Int,
        todayMinutes: Int,
        sevenDayMinutes: Int,
        activeDaysLast7: Int,
        daysSinceLastSession: Int?,
        lifetimeSeconds: Int,
        lifetimeSessionCount: Int,
        avgSessionMinutes: Int,
        peakBucket: StudyTimeBucket?,
        peakAccuracy: Int?,
        weekdayAvg: Int,
        weekendAvg: Int,
        activityMix: [ActivityMixStat],
        skillAverages: [SkillType: (average: Int, samples: Int)],
        currentCEFRLevel: CEFRLevel,
        languageId: String,
        unresolvedMistakesCount: Int,
        readyForGoldCount: Int
    ) -> [LearningSuggestion] {
        var cards: [LearningSuggestion] = []
        let langName = languageId == "all" ? "your target language" : LearningLanguage.from(languageId).name

        // Cold-start onboarding when < 3 sessions recorded (friendly, plain-English starter plan)
        if lifetimeSessionCount < minimumSessionsForPeakWindow {
            let remaining = max(1, dailyGoalMinutes - todayMinutes)
            cards.append(
                LearningSuggestion(
                    id: "starter-first-sessions",
                    category: "Getting Started",
                    protocolBadge: todayMinutes == 0 ? "10 min · Play Path" : "\(remaining)m · Finish Goal",
                    title: todayMinutes == 0 ? "Start with a quick 10-minute session" : "\(remaining)m left to hit today's goal",
                    detail: "Complete 3 short sessions at different times of day so LinguaVerve can learn when you focus best.",
                    scienceNote: "Short, active quizzes help you remember new words much better than just reading notes.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-balanced-mix",
                    category: "Speaking Practice",
                    protocolBadge: "5 min · AI Coach",
                    title: "Try 5 minutes of speaking after a lesson",
                    detail: "Follow your Play Path lesson with a short \(langName) chat in AI Coach to practice using new words out loud.",
                    scienceNote: "Speaking out loud helps your brain lock in grammar much faster than only reading or listening.",
                    accent: .lilac,
                    actionTarget: .aiCoach,
                    targetSkill: .speaking
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-pacing",
                    category: "Daily Habit",
                    protocolBadge: "20 min · Each Day",
                    title: "Aim for 15–25 minutes a day",
                    detail: "One short session every day works much better than one long cram session on the weekend.",
                    scienceNote: "Studying a little each day helps you remember twice as much a month from now.",
                    accent: .emerald,
                    actionTarget: .classicCourses
                )
            )
            return cards
        }

        // Priority 0: Mistakes Bank Backlog (>= 5 unresolved items)
        if unresolvedMistakesCount >= 5 {
            cards.append(
                LearningSuggestion(
                    id: "mistakes-bank-review",
                    category: "Mistakes Bank",
                    protocolBadge: "5 min · Practice Hub",
                    title: "Clear \(unresolvedMistakesCount) saved \(langName) mistakes",
                    detail: "Reviewing missed phrases while fresh strengthens recall and awards +15 XP base per drill.",
                    scienceNote: "Immediate error correction prevents fossilizing word-order slips.",
                    accent: .rose,
                    actionTarget: .practiceHub
                )
            )
        }

        // Priority 0.5: Gold Mastery Push (>= 3 lessons at 2/3 Practice)
        if readyForGoldCount >= 3 {
            cards.append(
                LearningSuggestion(
                    id: "gold-mastery-push",
                    category: "Gold Mastery",
                    protocolBadge: "6 min · Play Path",
                    title: "Upgrade lessons to 3/3 Gold",
                    detail: "You have \(readyForGoldCount) lessons sitting at 2/3 Practice. Finishing them unlocks full mastery crowns.",
                    scienceNote: "Hint-free retrieval builds automatic phrase recall.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 1: Quick Memory Refresh after 2+ days away
        if let gapDays = daysSinceLastSession, gapDays >= 2 {
            cards.append(
                LearningSuggestion(
                    id: "retrieval-comeback",
                    category: "Memory Refresh",
                    protocolBadge: "5 min · Warm-Up",
                    title: "Warm up after \(gapDays) days off",
                    detail: "It has been \(gapDays) days since your last session. Do a quick 60s Vocab Blitz before starting new grammar.",
                    scienceNote: "A quick review after a couple of days brings words right back before they fade.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 2: Weakest 4-Skill Gap Remediation (from real exam & pre-test scores)
        let sampledSkills = SkillType.allCases.compactMap { skill -> (SkillType, Int)? in
            guard let stat = skillAverages[skill], stat.samples > 0 else { return nil }
            return (skill, stat.average)
        }
        if let weakest = sampledSkills.min(by: { $0.1 < $1.1 }),
           let strongest = sampledSkills.max(by: { $0.1 < $1.1 }),
           (strongest.1 - weakest.1 >= 12 || weakest.1 < 70) {
            let gap = strongest.1 - weakest.1
            let prescription: (badge: String, title: String, detail: String, science: String, target: SuggestionActionTarget) = {
                switch weakest.0 {
                case .listening:
                    return (
                        "10 min · Listen & Repeat",
                        "Boost your Listening score (\(weakest.1)%)",
                        "Listening is \(gap) points behind \(strongest.0.displayName) (\(strongest.1)%). Try 2 Audio Cloze lessons at 0.75× speed, then replay at 1.0×.",
                        "Listening slow first and then at normal speed trains your ear to catch real \(langName) faster.",
                        .playPath
                    )
                case .speaking:
                    return (
                        "8 min · AI Speaking",
                        "Build Speaking confidence (\(weakest.1)%)",
                        "Speaking is your lowest score right now (\(gap) points below \(strongest.0.displayName)). Try an 8-minute roleplay in AI Coach.",
                        "Speaking in real sentences helps you think directly in \(langName) instead of translating in your head.",
                        .aiCoach
                    )
                case .writing:
                    return (
                        "12 min · Writing Drill",
                        "Sharpen your Writing (\(weakest.1)%)",
                        "Writing is \(gap) points behind \(strongest.0.displayName). Do 2 Sentence Builder drills and one short reply in AI Coach.",
                        "Writing at your own pace gives you time to nail \(langName) word order and endings.",
                        .aiCoach
                    )
                case .reading:
                    return (
                        "15 min · Guided Reading",
                        "Grow your Reading speed (\(weakest.1)%)",
                        "Reading is \(gap) points behind \(strongest.0.displayName). Read one CEFR \(currentCEFRLevel.rawValue) unit lesson and tap unfamiliar words.",
                        "Reading short passages just slightly above your level is the easiest way to learn natural phrases.",
                        .classicCourses
                    )
                }
            }()
            cards.append(
                LearningSuggestion(
                    id: "skill-gap-\(weakest.0.rawValue)",
                    category: "Skill to Focus On",
                    protocolBadge: prescription.badge,
                    title: prescription.title,
                    detail: prescription.detail,
                    scienceNote: prescription.science,
                    accent: .rose,
                    actionTarget: prescription.target,
                    targetSkill: weakest.0
                )
            )
        }

        // Priority 3: Best Time of Day for New Topics
        if let peak = peakBucket {
            let accNote = peakAccuracy.map { " (\($0)% average score)" } ?? ""
            cards.append(
                LearningSuggestion(
                    id: "peak-window-\(peak.rawValue)",
                    category: "Your Best Study Time",
                    protocolBadge: "20 min · \(peak.shortRangeLabel)",
                    title: "Learn new grammar during \(peak.shortRangeLabel)",
                    detail: "You focus best in the \(peak.displayName.lowercased())\(accNote). Save harder lessons for this time and do easy review later.",
                    scienceNote: "Studying tougher topics when your energy is highest helps you learn faster with fewer mistakes.",
                    accent: .emerald,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 4: Daily Goal Sprint Pacing
        let remainingToday = dailyGoalMinutes - todayMinutes
        if remainingToday > 0 && remainingToday <= 20 {
            let comboHint = remainingToday <= 8 ? "1 Audio Cloze + 60s Vocab Blitz" : "1 Story Episode + 1 Sentence Builder"
            cards.append(
                LearningSuggestion(
                    id: "daily-goal-pacing",
                    category: "Almost There · \(remainingToday)m Left",
                    protocolBadge: "\(remainingToday) min · Finish Today",
                    title: "Finish today's \(dailyGoalMinutes)m goal",
                    detail: "You're at \(todayMinutes)/\(dailyGoalMinutes) min today. \(comboHint) will complete your goal cleanly.",
                    scienceNote: "Closing your daily ring builds a steady habit that makes showing up tomorrow effortless.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 5: Spread Out Weekly Study
        if sevenDayMinutes >= 45 && activeDaysLast7 <= 2 {
            cards.append(
                LearningSuggestion(
                    id: "spacing-cram-warning",
                    category: "Spread It Out",
                    protocolBadge: "15 min · 5 Days / Week",
                    title: "Split your \(sevenDayMinutes)m across more days",
                    detail: "You studied \(sevenDayMinutes)m this week on just \(activeDaysLast7) day(s). Doing 15 minutes across 5 days is much easier to remember.",
                    scienceNote: "Your brain strengthens new memories while you sleep between study days.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 6: Add Speaking Practice
        let speakingShare = activityMix.first(where: { $0.kind == .aiCoach })?.sharePercent ?? 0
        if sevenDayMinutes >= 30 && speakingShare < 15 {
            cards.append(
                LearningSuggestion(
                    id: "speaking-rebalance",
                    category: "Speaking Practice",
                    protocolBadge: "8 min · AI Coach",
                    title: "Practice speaking \(langName) out loud",
                    detail: "Speaking is only \(speakingShare)% of your recent study time. Try an 8-minute chat in AI Coach to use what you've learned.",
                    scienceNote: "Using new words in conversation turns them from familiar to fluent.",
                    accent: .lilac,
                    actionTarget: .aiCoach,
                    targetSkill: .speaking
                )
            )
        }

        // Priority 7: Weekend Habit Guard
        if weekdayAvg >= 12 && Double(weekendAvg) <= Double(weekdayAvg) * 0.55 {
            let dropPct = Int(((Double(weekdayAvg - weekendAvg) / Double(max(1, weekdayAvg))) * 100.0).rounded())
            cards.append(
                LearningSuggestion(
                    id: "weekend-rhythm-gap",
                    category: "Weekend Tip",
                    protocolBadge: "5 min · Quick Review",
                    title: "Keep a light weekend routine",
                    detail: "Your study time drops ~\(dropPct)% on weekends (\(weekendAvg)m vs \(weekdayAvg)m on weekdays). Even 5 minutes on Saturday keeps your streak alive.",
                    scienceNote: "A tiny weekend review makes Monday feel smooth instead of starting from scratch.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 8: Session Length Tips
        if avgSessionMinutes > 0 && avgSessionMinutes < 8 {
            cards.append(
                LearningSuggestion(
                    id: "session-too-short",
                    category: "Focus Tip",
                    protocolBadge: "15 min · 2–3 Lessons",
                    title: "Try slightly longer 15-minute sessions",
                    detail: "Your sessions average \(avgSessionMinutes)m. Doing 2–3 lessons back-to-back helps new words connect inside real sentences.",
                    scienceNote: "A 15–25 minute session gives your brain enough time to really absorb a topic.",
                    accent: .sky,
                    actionTarget: .classicCourses
                )
            )
        } else if avgSessionMinutes > 55 {
            cards.append(
                LearningSuggestion(
                    id: "session-marathon-fatigue",
                    category: "Take Short Breaks",
                    protocolBadge: "25 + 5 min · Break",
                    title: "Split long sessions into 25m blocks",
                    detail: "Your sessions average \(avgSessionMinutes)m. Taking a 5-minute break every 25 minutes keeps your focus sharp.",
                    scienceNote: "Short breaks keep your mind fresh so you remember more with less effort.",
                    accent: .amber,
                    actionTarget: .examSimulator
                )
            )
        }

        // Priority 9: CEFR Level Progress Forecast
        if cards.count < 3 {
            let benchmarkHours = cefrBenchmarkHours(for: currentCEFRLevel)
            let loggedHours = Double(lifetimeSeconds) / 3600.0
            let remainingHours = max(1.0, Double(benchmarkHours) - loggedHours)
            let weeklyHours = max(0.5, Double(sevenDayMinutes) / 60.0)
            let weeksAtPace = max(1, Int((remainingHours / weeklyHours).rounded()))
            cards.append(
                LearningSuggestion(
                    id: "cefr-runway-\(currentCEFRLevel.rawValue)",
                    category: "\(currentCEFRLevel.rawValue) Pace Forecast",
                    protocolBadge: "\(LearningAnalyticsSnapshot.formatHours(seconds: sevenDayMinutes * 60)) / week",
                    title: "About \(weeksAtPace) weeks to \(currentCEFRLevel.rawValue) readiness",
                    detail: "At your current pace (\(LearningAnalyticsSnapshot.formatHours(seconds: sevenDayMinutes * 60))/week), adding just 10 minutes a day will get you there much faster.",
                    scienceNote: "Most learners reach solid \(currentCEFRLevel.rawValue) fluency in around \(benchmarkHours) total hours of practice.",
                    accent: .sky,
                    actionTarget: .examSimulator
                )
            )
        }

        return Array(cards.prefix(3))
    }
}
