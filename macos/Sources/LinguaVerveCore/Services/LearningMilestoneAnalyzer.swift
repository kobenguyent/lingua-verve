import Foundation

/// Pure, deterministic, 0ms milestone & mastery analyzer for Issue #7 (`1B / 2A / 3A`).
public enum LearningMilestoneAnalyzer {

    public static func analyze(
        languageId: String,
        activeLevel: CEFRLevel,
        topicsForActiveLevel: [PlayTopicUnit],
        levelBreakdown: [CEFRLevelUnifiedProgress],
        profile: PlayProfileState,
        effectiveStreak: Int,
        activeStudyDays: Int,
        todayMinutes: Int,
        dailyGoalMinutes: Int,
        unresolvedMistakesCount: Int,
        studySessions: [StudyTimeSession],
        examHistory: [ExamAttemptRecord],
        subStepLookup: (String) -> Int,
        isLessonCompleted: (String) -> Bool
    ) -> ProgressMilestoneSnapshot {
        let normLang = languageId == "all" ? "german" : LearningLanguage.normalize(languageId)
        let langName = LearningLanguage.from(normLang).name
        let streak = max(effectiveStreak, profile.currentStreak)

        // 1. Play Path Mastery metrics for active level
        var completedLessons = 0
        var totalLessons = 0
        var goldMastered = 0
        var readyForGold = 0
        var bossCleared = 0
        var totalBoss = 0

        var activeTopic: PlayTopicUnit? = nil
        var activeTopicDone = 0
        var activeTopicTotal = 0

        for topic in topicsForActiveLevel {
            let coreLessons = topic.lessons.filter { $0.kind != .bonusChest }
            var topicDone = 0
            for lesson in coreLessons {
                totalLessons += 1
                let step = subStepLookup(lesson.id)
                let done = isLessonCompleted(lesson.id) || step >= 1
                if done {
                    completedLessons += 1
                    topicDone += 1
                }
                if step >= 3 {
                    goldMastered += 1
                } else if step == 2 {
                    readyForGold += 1
                }
                if lesson.kind == .bossQuest {
                    totalBoss += 1
                    if done { bossCleared += 1 }
                }
            }
            if activeTopic == nil && topicDone < coreLessons.count {
                activeTopic = topic
                activeTopicDone = topicDone
                activeTopicTotal = max(1, coreLessons.count)
            }
        }

        // 2. Accuracy trend from recent language sessions
        let langAccuracySamples = studySessions
            .filter { languageId == "all" || $0.languageId == normLang }
            .sorted { $0.endedAt < $1.endedAt }
            .compactMap(\.accuracyPercent)
        let (recentAvg, trend) = computeAccuracyTrend(samples: langAccuracySamples)

        let mastery = PlayPathMasterySummary(
            completedLessons: completedLessons,
            totalLessons: max(1, totalLessons),
            goldMasteredLessons: goldMastered,
            readyForGoldLessons: readyForGold,
            bossQuestsCleared: bossCleared,
            totalBossQuests: max(1, totalBoss),
            unresolvedMistakesCount: unresolvedMistakesCount,
            recentAccuracyPercent: recentAvg,
            accuracyTrend: trend
        )

        // 3. Primary Milestone (Anchored on CEFR Progression Gate)
        let primaryMilestone: MilestoneItem
        let passedCurrentExam = examHistory.contains {
            $0.languageId == normLang && $0.level == activeLevel && ($0.passed || $0.overallScore >= 70)
        }

        if let topic = activeTopic {
            let remaining = max(1, activeTopicTotal - activeTopicDone)
            let estMins = remaining * 4
            let frac = Double(activeTopicDone) / Double(max(1, activeTopicTotal))
            primaryMilestone = MilestoneItem(
                id: "topic-chest-\(topic.id)",
                category: .topicChest,
                title: "Unlock \(activeLevel.rawValue) Topic \(topic.topicNumber) Chest",
                subtitle: "Complete \(remaining) more lesson\(remaining == 1 ? "" : "s") in \(topic.title) to claim the Topic Chest (+40 XP) and advance toward the Boss Quest.",
                currentValue: activeTopicDone,
                targetValue: activeTopicTotal,
                progressFraction: frac,
                progressLabel: "\(activeTopicDone) of \(activeTopicTotal) lessons",
                remainingLabel: "\(remaining) lesson\(remaining == 1 ? "" : "s") left · ~\(estMins) min",
                accent: .sky,
                actionTarget: .playPath,
                ctaLabel: "Continue Topic \(topic.topicNumber)",
                targetLanguageId: normLang,
                targetLevel: activeLevel
            )
        } else if !passedCurrentExam {
            let langExams = examHistory.filter { $0.languageId == normLang && $0.level == activeLevel }
            let bestScore = langExams.map(\.overallScore).max() ?? 0
            let frac = langExams.isEmpty ? 0.85 : min(0.99, Double(bestScore) / 70.0)
            primaryMilestone = MilestoneItem(
                id: "exam-gate-\(normLang)-\(activeLevel.rawValue)",
                category: .examReadiness,
                title: "Pass \(langName) \(activeLevel.rawValue) Simulated Exam",
                subtitle: "You cleared every \(activeLevel.rawValue) Play Path topic. Pass one 4-skill mock exam (70%+) to earn your official \(activeLevel.rawValue) Diploma.",
                currentValue: bestScore,
                targetValue: 70,
                progressFraction: frac,
                progressLabel: langExams.isEmpty ? "Play Path 100% cleared" : "Best score: \(bestScore)% / 70%",
                remainingLabel: langExams.isEmpty ? "Ready to sit exam" : "+\(max(1, 70 - bestScore)) pts to pass",
                accent: .emerald,
                actionTarget: .examSimulator,
                ctaLabel: "Open Exam Arena",
                targetLanguageId: normLang,
                targetLevel: activeLevel
            )
        } else {
            let goldTotal = max(1, totalLessons)
            let frac = Double(goldMastered) / Double(goldTotal)
            primaryMilestone = MilestoneItem(
                id: "gold-sweep-\(normLang)-\(activeLevel.rawValue)",
                category: .goldMastery,
                title: "Master All \(langName) \(activeLevel.rawValue) Gold Crowns",
                subtitle: "Your \(activeLevel.rawValue) path and exam are passed. Finish remaining 3/3 Gold steps for complete mastery.",
                currentValue: goldMastered,
                targetValue: goldTotal,
                progressFraction: frac,
                progressLabel: "\(goldMastered) of \(goldTotal) Gold",
                remainingLabel: "\(max(0, goldTotal - goldMastered)) remaining",
                accent: .gold,
                actionTarget: .playPath,
                ctaLabel: "Open Play Path",
                targetLanguageId: normLang,
                targetLevel: activeLevel
            )
        }

        // 4. Candidate Quick Wins (Ranked by highest completion %, capped at 2)
        var candidates: [MilestoneItem] = []

        // A. League Promotion
        if let nextLeague = profile.leagueTier.nextTier {
            let targetXP = nextLeague.minTotalXP
            let currentXP = profile.totalXP
            let remainingXP = max(0, targetXP - currentXP)
            if remainingXP > 0 {
                let frac = min(0.99, Double(currentXP) / Double(max(1, targetXP)))
                candidates.append(
                    MilestoneItem(
                        id: "league-\(nextLeague.rawValue)",
                        category: .league,
                        title: "Advance to \(nextLeague.displayName) League",
                        subtitle: "Earn XP across Play Path or Practice Hub.",
                        currentValue: currentXP,
                        targetValue: targetXP,
                        progressFraction: frac,
                        progressLabel: "\(formatNumber(currentXP)) / \(formatNumber(targetXP)) XP",
                        remainingLabel: "\(formatNumber(remainingXP)) XP left",
                        accent: .gold,
                        actionTarget: .playPath,
                        ctaLabel: "Earn XP",
                        targetLanguageId: normLang,
                        targetLevel: activeLevel
                    )
                )
            }
        }

        // B. Next Streak Milestone
        let streakTargets = [7, 14, 30, 60, 100]
        if let nextStreak = streakTargets.first(where: { $0 > streak }) {
            let daysLeft = nextStreak - streak
            candidates.append(
                MilestoneItem(
                    id: "streak-\(nextStreak)",
                    category: .streak,
                    title: "Reach \(nextStreak)-Day Streak",
                    subtitle: "Study a few minutes daily to build lasting retention.",
                    currentValue: streak,
                    targetValue: nextStreak,
                    progressFraction: Double(streak) / Double(nextStreak),
                    progressLabel: "\(streak) / \(nextStreak) days",
                    remainingLabel: "\(daysLeft) day\(daysLeft == 1 ? "" : "s") left",
                    accent: .emerald,
                    actionTarget: .playPath,
                    ctaLabel: "Keep Streak",
                    targetLanguageId: normLang,
                    targetLevel: activeLevel
                )
            )
        }

        // C. Today's Study Goal (when in progress and unfinished)
        let clampedGoal = max(5, dailyGoalMinutes)
        if todayMinutes < clampedGoal {
            let minsLeft = clampedGoal - todayMinutes
            candidates.append(
                MilestoneItem(
                    id: "daily-goal-\(clampedGoal)",
                    category: .dailyHabit,
                    title: "Complete Today's \(clampedGoal)m Goal",
                    subtitle: "Short daily practice strengthens long-term recall.",
                    currentValue: todayMinutes,
                    targetValue: clampedGoal,
                    progressFraction: Double(todayMinutes) / Double(clampedGoal),
                    progressLabel: "\(todayMinutes) / \(clampedGoal) min today",
                    remainingLabel: "\(minsLeft) min left",
                    accent: .sky,
                    actionTarget: .playPath,
                    ctaLabel: "Finish Goal",
                    targetLanguageId: normLang,
                    targetLevel: activeLevel
                )
            )
        }

        // D. Closest Locked Collector Avatar
        let lockedAvatarSnaps: [(PlayAvatarID, CollectorProgressSnapshot)] = PlayAvatarID.exclusiveCases.compactMap { avatar in
            let snap = PlayCollectorUnlockEvaluator.progress(
                for: avatar,
                profile: profile,
                activeStudyDays: activeStudyDays,
                effectiveStreak: streak,
                examHistory: examHistory
            )
            guard !snap.isUnlocked else { return nil }
            return (avatar, snap)
        }
        if let closest = lockedAvatarSnaps.max(by: { $0.1.progressFraction < $1.1.progressFraction }) {
            let pctLeft = max(1, Int(((1.0 - closest.1.progressFraction) * 100.0).rounded()))
            candidates.append(
                MilestoneItem(
                    id: "avatar-\(closest.0.rawValue)",
                    category: .collectorAvatar,
                    title: "Unlock \(closest.0.displayName)",
                    subtitle: closest.1.requirementSummary,
                    currentValue: Int((closest.1.progressFraction * 100.0).rounded()),
                    targetValue: 100,
                    progressFraction: closest.1.progressFraction,
                    progressLabel: closest.1.progressLabel,
                    remainingLabel: "\(pctLeft)% to go",
                    accent: .lilac,
                    actionTarget: .playPath,
                    ctaLabel: "Progress",
                    targetLanguageId: normLang,
                    targetLevel: activeLevel
                )
            )
        }

        let quickWins = Array(
            candidates
                .sorted { $0.progressFraction > $1.progressFraction }
                .prefix(2)
        )

        let standing = "\(streak)-day streak · \(formatNumber(profile.totalXP)) XP · \(profile.leagueTier.displayName) League"

        return ProgressMilestoneSnapshot(
            languageId: normLang,
            languageName: langName,
            activeLevel: activeLevel,
            standingLine: standing,
            primaryMilestone: primaryMilestone,
            quickWinMilestones: quickWins,
            playPathMastery: mastery,
            levelBreakdown: levelBreakdown
        )
    }

    private static func computeAccuracyTrend(samples: [Int]) -> (Int?, AccuracyTrend) {
        guard !samples.isEmpty else { return (nil, .insufficientData) }
        let recent = Array(samples.suffix(5))
        let avg = Int((Double(recent.reduce(0, +)) / Double(recent.count)).rounded())
        guard samples.count >= 4 else { return (avg, .steady) }
        let prev = Array(samples.dropLast(recent.count).suffix(5))
        guard !prev.isEmpty else { return (avg, .steady) }
        let prevAvg = Double(prev.reduce(0, +)) / Double(prev.count)
        let diff = Double(avg) - prevAvg
        if diff >= 3.0 { return (avg, .rising) }
        if diff <= -3.0 { return (avg, .dipping) }
        return (avg, .steady)
    }

    private static func formatNumber(_ value: Int) -> String {
        let formatter = NumberFormatter()
        formatter.numberStyle = .decimal
        return formatter.string(from: NSNumber(value: value)) ?? "\(value)"
    }
}
