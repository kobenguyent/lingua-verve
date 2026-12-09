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

        // 7. Compute spacing & recency diagnostics for SLA Educator Suggestions
        let activeDaysLast7 = series7.filter { $0.minutes > 0 }.count
        let daysSinceLastSession: Int? = {
            if liveSessionSeconds > 0 { return 0 }
            guard let latestDate = sessions.map(\.endedAt).max() else { return nil }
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
            currentCEFRLevel: currentCEFRLevel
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
        currentCEFRLevel: CEFRLevel
    ) -> [LearningSuggestion] {
        var cards: [LearningSuggestion] = []

        // Cold-start onboarding when < 3 sessions recorded (evidence-based Day-1 SLA protocol)
        if lifetimeSessionCount < minimumSessionsForPeakWindow {
            let remaining = max(1, dailyGoalMinutes - todayMinutes)
            cards.append(
                LearningSuggestion(
                    id: "starter-first-sessions",
                    category: "Baseline Calibration",
                    protocolBadge: todayMinutes == 0 ? "10 min · Play Path" : "\(remaining)m · Finish Ring",
                    title: todayMinutes == 0 ? "Start your first 10-minute focus block" : "\(remaining)m left to close today's ring",
                    detail: "Log 3 sessions across different times of day so LinguaVerve can pinpoint your Peak Focus Window and tailor your study plan.",
                    scienceNote: "Active retrieval during short drills builds stronger neural pathways than passive rereading.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-balanced-mix",
                    category: "Output Hypothesis",
                    protocolBadge: "5 min · AI Dialogue",
                    title: "Pair input drills with 5m of speaking",
                    detail: "Follow your first Play Path topic with a short German conversation in AI Coach to turn recognition into active speech.",
                    scienceNote: "Swain's Output Hypothesis: producing language forces grammatical encoding that listening alone cannot.",
                    accent: .lilac,
                    actionTarget: .aiCoach,
                    targetSkill: .speaking
                )
            )
            cards.append(
                LearningSuggestion(
                    id: "starter-pacing",
                    category: "Spaced Repetition",
                    protocolBadge: "20 min · Daily Rhythm",
                    title: "Build a 15–25m daily rhythm",
                    detail: "Aim for one focused block per day rather than long weekend crams to stay ahead of the CEFR \(currentCEFRLevel.rawValue) curve.",
                    scienceNote: "Ebbinghaus Spacing Effect: distributed daily sessions yield ~2× higher 30-day retention than cramming.",
                    accent: .emerald,
                    actionTarget: .classicCourses
                )
            )
            return cards
        }

        // Priority 1: Retrieval Decay / Comeback Guard (48h+ gap triggers Ebbinghaus forgetting cliff)
        if let gapDays = daysSinceLastSession, gapDays >= 2 {
            cards.append(
                LearningSuggestion(
                    id: "retrieval-comeback",
                    category: "Forgetting Curve Guard",
                    protocolBadge: "5 min · Recall Warm-Up",
                    title: "Reactivate memory after \(gapDays) days away",
                    detail: "It has been \(gapDays) days since your last session. Start with a quick 60s Vocab Blitz before tackling new grammar.",
                    scienceNote: "Retrieving words right at the 48–72h forgetting threshold resets decay and strengthens long-term stability.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 2: 4-Skill CEFR Gap Remediation (from real exam & pre-test diagnostics)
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
                        "10 min · 0.75×→1.0× Audio",
                        "Close your \(weakest.1)% Listening lag",
                        "Listening trails \(strongest.0.displayName) (\(strongest.1)%) by \(gap) pts. Shadow 2 Audio Cloze lessons at 0.75×, then replay at 1.0×.",
                        "Shadowing bridges the acoustic-to-meaning gap faster than reading transcripts first.",
                        .playPath
                    )
                case .speaking:
                    return (
                        "8 min · AI Speaking",
                        "Boost Speaking from \(weakest.1)% to \(min(95, weakest.1 + 15))%",
                        "Speaking is your lowest tested skill (\(gap) pts below \(strongest.0.displayName)). Run a timed 8-minute roleplay in AI Coach.",
                        "Swain's Output Hypothesis: real-time speech forces active syntax retrieval and exposes fossilized errors.",
                        .aiCoach
                    )
                case .writing:
                    return (
                        "12 min · Guided Output",
                        "Sharpen Writing accuracy (\(weakest.1)%)",
                        "Writing trails \(strongest.0.displayName) by \(gap) pts. Practice 2 Sentence Builder drills + 1 short AI Coach writing prompt.",
                        "Deliberate written production locks in German verb-in-slot-2 and case endings under low time pressure.",
                        .aiCoach
                    )
                case .reading:
                    return (
                        "15 min · Comprehensible Input",
                        "Strengthen Reading fluency (\(weakest.1)%)",
                        "Reading is \(gap) pts behind \(strongest.0.displayName). Work through one guided CEFR \(currentCEFRLevel.rawValue) unit text with inline glosses.",
                        "Krashen's i+1 Input: reading slightly above comfort level expands vocabulary in authentic context.",
                        .classicCourses
                    )
                }
            }()
            cards.append(
                LearningSuggestion(
                    id: "skill-gap-\(weakest.0.rawValue)",
                    category: "CEFR Skill Gap",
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

        // Priority 3: Chronobiology — Peak Cognitive Load Matching
        if let peak = peakBucket {
            let accNote = peakAccuracy.map { " (\($0)% avg accuracy)" } ?? ""
            cards.append(
                LearningSuggestion(
                    id: "peak-window-\(peak.rawValue)",
                    category: "Chronobiology Peak",
                    protocolBadge: "20 min · \(peak.shortRangeLabel) Focus",
                    title: "Schedule new grammar during \(peak.shortRangeLabel)",
                    detail: "Your \(peak.displayName.lowercased()) block leads your focus rhythm\(accNote). Reserve it for new grammar and use off-peak minutes for light review.",
                    scienceNote: "Matching high-cognitive-load encoding to your circadian peak improves retention and lowers error fatigue.",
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
                    category: "Daily Goal · \(remainingToday)m Left",
                    protocolBadge: "\(remainingToday) min · Goal Sprint",
                    title: "Close today's \(dailyGoalMinutes)m ring now",
                    detail: "You're at \(todayMinutes)/\(dailyGoalMinutes) min today. \(comboHint) will close your ring cleanly.",
                    scienceNote: "Completing a daily habit loop reinforces intrinsic dopamine cues for tomorrow's session.",
                    accent: .sky,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 5: Distributed Spacing vs. Massed Cramming
        if sevenDayMinutes >= 45 && activeDaysLast7 <= 2 {
            cards.append(
                LearningSuggestion(
                    id: "spacing-cram-warning",
                    category: "Spacing Effect",
                    protocolBadge: "15 min · 5 Days / Week",
                    title: "Spread your \(sevenDayMinutes)m across more days",
                    detail: "All \(sevenDayMinutes)m this week happened on just \(activeDaysLast7) day(s). Splitting that same time into 5×15m blocks doubles recall.",
                    scienceNote: "Distributed practice triggers repeated memory consolidation cycles during sleep between sessions.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 6: Input / Output Rebalance (Swain's Output Hypothesis)
        let speakingShare = activityMix.first(where: { $0.kind == .aiCoach })?.sharePercent ?? 0
        if sevenDayMinutes >= 30 && speakingShare < 15 {
            cards.append(
                LearningSuggestion(
                    id: "speaking-rebalance",
                    category: "Output Hypothesis",
                    protocolBadge: "8 min · AI Speaking",
                    title: "Activate your German aloud",
                    detail: "Active speaking is only \(speakingShare)% of your recent study time. Add an 8-minute AI Coach dialogue to convert passive rules into fluency.",
                    scienceNote: "Swain's Output Hypothesis: speaking reveals gaps in grammar that passive recognition hides.",
                    accent: .lilac,
                    actionTarget: .aiCoach,
                    targetSkill: .speaking
                )
            )
        }

        // Priority 7: Weekend Rhythm Drop-Off Guard
        if weekdayAvg >= 12 && Double(weekendAvg) <= Double(weekdayAvg) * 0.55 {
            let dropPct = Int(((Double(weekdayAvg - weekendAvg) / Double(max(1, weekdayAvg))) * 100.0).rounded())
            cards.append(
                LearningSuggestion(
                    id: "weekend-rhythm-gap",
                    category: "Habit Continuity",
                    protocolBadge: "5 min · Weekend Anchor",
                    title: "Protect your weekend momentum",
                    detail: "Study time drops ~\(dropPct)% on weekends (\(weekendAvg)m vs \(weekdayAvg)m weekdays). A 5-minute Saturday Blitz keeps neural recall warm.",
                    scienceNote: "Short weekend anchor sessions prevent the Monday 'cold-start' retrieval penalty.",
                    accent: .amber,
                    actionTarget: .playPath
                )
            )
        }

        // Priority 8: Ultradian Session Depth Coaching
        if avgSessionMinutes > 0 && avgSessionMinutes < 8 {
            cards.append(
                LearningSuggestion(
                    id: "session-too-short",
                    category: "Deep Encoding",
                    protocolBadge: "15 min · Context Sprint",
                    title: "Stretch bursts to 15-minute sprints",
                    detail: "Your sessions average \(avgSessionMinutes)m. Linking 2–3 lessons together lets working memory integrate vocabulary into full sentences.",
                    scienceNote: "Context-rich 15–25m blocks move grammar from short-term buffer into durable episodic memory.",
                    accent: .sky,
                    actionTarget: .classicCourses
                )
            )
        } else if avgSessionMinutes > 55 {
            cards.append(
                LearningSuggestion(
                    id: "session-marathon-fatigue",
                    category: "Cognitive Load",
                    protocolBadge: "25 + 5 min · Spaced",
                    title: "Split marathons into 25m blocks",
                    detail: "Your sessions average \(avgSessionMinutes)m. Taking a 5-minute break every 25 minutes prevents syntax fatigue and improves accuracy.",
                    scienceNote: "Ultradian focus research shows retention curves flatten sharply after 45–50 minutes of continuous study.",
                    accent: .amber,
                    actionTarget: .examSimulator
                )
            )
        }

        // Priority 9: CEFR Fluency Runway Forecast (Goethe-Institut Hour Benchmark)
        if cards.count < 3 {
            let benchmarkHours = cefrBenchmarkHours(for: currentCEFRLevel)
            let loggedHours = Double(lifetimeSeconds) / 3600.0
            let remainingHours = max(1.0, Double(benchmarkHours) - loggedHours)
            let weeklyHours = max(0.5, Double(sevenDayMinutes) / 60.0)
            let weeksAtPace = max(1, Int((remainingHours / weeklyHours).rounded()))
            cards.append(
                LearningSuggestion(
                    id: "cefr-runway-\(currentCEFRLevel.rawValue)",
                    category: "CEFR \(currentCEFRLevel.rawValue) Runway",
                    protocolBadge: "\(LearningAnalyticsSnapshot.formatHours(seconds: sevenDayMinutes * 60)) / wk",
                    title: "~\(weeksAtPace) wks to \(currentCEFRLevel.rawValue) \(benchmarkHours)h benchmark",
                    detail: "At your current pace (\(LearningAnalyticsSnapshot.formatHours(seconds: sevenDayMinutes * 60))/wk), adding +10m/day accelerates your \(currentCEFRLevel.rawValue) readiness significantly.",
                    scienceNote: "Goethe-Institut estimates ~\(benchmarkHours) cumulative guided hours for solid \(currentCEFRLevel.rawValue) mastery.",
                    accent: .sky,
                    actionTarget: .examSimulator
                )
            )
        }

        return Array(cards.prefix(3))
    }
}
