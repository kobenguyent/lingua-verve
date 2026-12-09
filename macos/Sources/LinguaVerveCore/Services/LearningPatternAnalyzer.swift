import Foundation

/// Pure, deterministic learning-hours pattern analyzer & offline suggestion engine.
public enum LearningPatternAnalyzer {

    /// Minimum number of sessions before declaring a statistical Peak Focus Window.
    public static let minimumSessionsForPeakWindow = 3

    /// Computes a full analytics snapshot from persisted sessions, compacted rollups, and optional live active seconds.
    public static func analyze(
        sessions: [StudyTimeSession],
        rollups: [DailyStudyRollup],
        dailyGoalMinutes: Int,
        liveSessionSeconds: Int = 0,
        liveActivityKind: StudyActivityKind? = nil,
        referenceDate: Date = Date(),
        calendar: Calendar = .current
    ) -> LearningAnalyticsSnapshot {
        let clampedGoal = max(5, min(240, dailyGoalMinutes))
        let todayKey = dayKey(from: referenceDate, calendar: calendar)

        // 1. Aggregate daily seconds across sessions + rollups
        var secondsByDay: [String: Int] = [:]
        var lifetimeSeconds = max(0, liveSessionSeconds)
        var lifetimeSessionCount = sessions.count

        for rollup in rollups {
            secondsByDay[rollup.dayKey, default: 0] += rollup.totalSeconds
            lifetimeSeconds += rollup.totalSeconds
            lifetimeSessionCount += rollup.sessionCount
        }
        for session in sessions {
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
            if !sessions.isEmpty {
                let total = sessions.reduce(0) { $0 + $1.activeSeconds }
                return max(1, Int((Double(total) / Double(sessions.count) / 60.0).rounded()))
            }
            guard lifetimeSessionCount > 0 else { return 0 }
            return max(1, Int((Double(lifetimeSeconds) / Double(lifetimeSessionCount) / 60.0).rounded()))
        }()

        // 4. Peak Focus Window (Morning / Afternoon / Evening / Late Night)
        var bucketSeconds: [StudyTimeBucket: Int] = [:]
        var bucketCounts: [StudyTimeBucket: Int] = [:]
        var bucketAccSum: [StudyTimeBucket: Int] = [:]
        var bucketAccSamples: [StudyTimeBucket: Int] = [:]

        for rollup in rollups {
            for (rawBucket, secs) in rollup.secondsByBucket {
                if let bucket = StudyTimeBucket(rawValue: rawBucket) {
                    bucketSeconds[bucket, default: 0] += secs
                }
            }
        }
        for session in sessions {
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
        let recentSevenDaySessions = sessions.filter { sevenDayKeys.contains($0.dayKey) }
        if !recentSevenDaySessions.isEmpty || liveSessionSeconds > 0 {
            for s in recentSevenDaySessions {
                activitySeconds[s.activityKind, default: 0] += s.activeSeconds
            }
            if liveSessionSeconds > 0, let liveKind = liveActivityKind {
                activitySeconds[liveKind, default: 0] += liveSessionSeconds
            }
        } else {
            for r in rollups {
                for (raw, secs) in r.secondsByActivity {
                    if let kind = StudyActivityKind(rawValue: raw) {
                        activitySeconds[kind, default: 0] += secs
                    }
                }
            }
            for s in sessions {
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

        // 7. Generate prioritized offline Smart Suggestions (max 3)
        let suggestions = generateSuggestions(
            dailyGoalMinutes: clampedGoal,
            todayMinutes: todayMinutes,
            sevenDayMinutes: sevenDayMinutes,
            lifetimeSessionCount: lifetimeSessionCount,
            avgSessionMinutes: avgSessionMinutes,
            peakBucket: peakBucket,
            peakAccuracy: peakWindowAccuracy,
            weekdayAvg: weekdayAvg,
            weekendAvg: weekendAvg,
            activityMix: activityMix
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

    private static func generateSuggestions(
        dailyGoalMinutes: Int,
        todayMinutes: Int,
        sevenDayMinutes: Int,
        lifetimeSessionCount: Int,
        avgSessionMinutes: Int,
        peakBucket: StudyTimeBucket?,
        peakAccuracy: Int?,
        weekdayAvg: Int,
        weekendAvg: Int,
        activityMix: [ActivityMixStat]
    ) -> [LearningSuggestion] {
        var cards: [LearningSuggestion] = []

        // Cold-start onboarding when < 3 sessions recorded
        if lifetimeSessionCount < minimumSessionsForPeakWindow {
            let remaining = max(1, dailyGoalMinutes - todayMinutes)
            cards.append(
                LearningSuggestion(
                    id: "starter-first-sessions",
                    category: "Calibrating Your Rhythm",
                    title: todayMinutes == 0 ? "Log your first focused session" : "\(remaining)m left to close today's ring",
                    detail: "Complete 3 short sessions across different times of day so LinguaVerve can detect your Peak Focus Window and personalize coaching.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-balanced-mix",
                    category: "Active Recall Tip",
                    title: "Pair Play Path with 5m of AI Coach",
                    detail: "Learners who combine interactive drills with short spoken dialogues retain new grammar patterns significantly faster.",
                    accent: .lilac,
                    actionTarget: .aiCoach
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-pacing",
                    category: "Optimal Block Size",
                    title: "Aim for 15–25m focus sprints",
                    detail: "Consistent daily 20-minute blocks outperform rare 2-hour cram sessions for long-term language fluency.",
                    accent: .emerald,
                    actionTarget: .classicCourses
                )
            )
            return cards
        }

        // Rule 1: Peak Focus Window insight
        if let peak = peakBucket {
            let accNote = peakAccuracy.map { " with \($0)% average accuracy" } ?? ""
            cards.append(
                LearningSuggestion(
                    id: "peak-window-\(peak.rawValue)",
                    category: "Peak Retention Window",
                    title: "Lock in \(peak.shortRangeLabel) for new grammar",
                    detail: "Your \(peak.displayName.lowercased()) sessions (\(peak.windowSubtitle)) lead your focus rhythm\(accNote). Schedule harder topics in this slot.",
                    accent: .emerald,
                    actionTarget: .playPath
                )
            )
        }

        // Rule 2: Daily Goal Pacing (close to closing today's ring)
        let remainingToday = dailyGoalMinutes - todayMinutes
        if remainingToday > 0 && remainingToday <= 20 {
            cards.append(
                LearningSuggestion(
                    id: "daily-goal-pacing",
                    category: "Daily Goal · \(remainingToday)m Left",
                    title: "Close today's \(dailyGoalMinutes)m ring in one sprint",
                    detail: "You're at \(todayMinutes)/\(dailyGoalMinutes) min today. One Play Path lesson + 60s Vocab Blitz will finish your goal cleanly.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
        }

        // Rule 3: Weekend Rhythm Drop-Off Guard
        if weekdayAvg >= 12 && Double(weekendAvg) <= Double(weekdayAvg) * 0.55 {
            let dropPct = Int(((Double(weekdayAvg - weekendAvg) / Double(max(1, weekdayAvg))) * 100.0).rounded())
            cards.append(
                LearningSuggestion(
                    id: "weekend-rhythm-gap",
                    category: "Weekend Rhythm Gap",
                    title: "Protect your weekend momentum",
                    detail: "Your study time drops ~\(dropPct)% on weekends (\(weekendAvg)m vs \(weekdayAvg)m weekdays). A quick 5-min Vocab Blitz keeps recall warm.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Rule 4: Active Speaking Rebalance (high drills/reading, low AI Coach)
        let speakingShare = activityMix.first(where: { $0.kind == .aiCoach })?.sharePercent ?? 0
        if sevenDayMinutes >= 30 && speakingShare < 12 {
            cards.append(
                LearningSuggestion(
                    id: "speaking-rebalance",
                    category: "Skill Rebalance",
                    title: "Activate your grammar aloud",
                    detail: "Speaking practice is only \(speakingShare)% of your recent study time. Try a 5-min AI Coach dialogue to turn passive knowledge into speech.",
                    accent: .lilac,
                    actionTarget: .aiCoach
                )
            )
        }

        // Rule 5: Session Length Coaching (micro-bursts or fatigue marathons)
        if avgSessionMinutes > 0 && avgSessionMinutes < 8 {
            cards.append(
                LearningSuggestion(
                    id: "session-too-short",
                    category: "Focus Depth",
                    title: "Stretch bursts to 15-minute sprints",
                    detail: "Your sessions average \(avgSessionMinutes)m. Grouping 2–3 lessons into one 15m block deepens contextual retention.",
                    accent: .sky,
                    actionTarget: .classicCourses
                )
            )
        } else if avgSessionMinutes > 60 {
            cards.append(
                LearningSuggestion(
                    id: "session-marathon-fatigue",
                    category: "Spaced Repetition",
                    title: "Split marathons into 25m blocks",
                    detail: "Your sessions average \(avgSessionMinutes)m. Splitting long blocks into two 25m sessions reduces mental fatigue and boosts recall.",
                    accent: .amber,
                    actionTarget: .examSimulator
                )
            )
        }

        // Fallback positive reinforcement if fewer than 3 cards triggered
        if cards.count < 3 {
            cards.append(
                LearningSuggestion(
                    id: "steady-exam-check",
                    category: "Readiness Check",
                    title: "Benchmark your progress with a mock exam",
                    detail: "With \(LearningAnalyticsSnapshot.formatHours(seconds: sevenDayMinutes * 60)) logged over the last 7 days, a timed 4-skill check will surface your strongest next jump.",
                    accent: .sky,
                    actionTarget: .examSimulator
                )
            )
        }

        return Array(cards.prefix(3))
    }
}
