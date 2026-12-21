import Foundation

/// Input context for calculating skill-weighted XP earned from a Play Path lesson or practice drill.
public struct PlayXPLessonInput: Equatable, Sendable {
    public let lessonKind: PlayLessonKind
    public let subStep: Int
    public let cefrLevel: CEFRLevel
    public let accuracyPercent: Int
    public let isReplayOfMastered: Bool
    public let isMistakesBankPractice: Bool
    public let equippedAvatar: PlayAvatarID
    public let dailyXPEarnedBefore: Int
    public let isSecondLanguageTodayBonus: Bool

    public init(
        lessonKind: PlayLessonKind,
        subStep: Int = 1,
        cefrLevel: CEFRLevel = .A1,
        accuracyPercent: Int = 100,
        isReplayOfMastered: Bool = false,
        isMistakesBankPractice: Bool = false,
        equippedAvatar: PlayAvatarID = .owl,
        dailyXPEarnedBefore: Int = 0,
        isSecondLanguageTodayBonus: Bool = false
    ) {
        self.lessonKind = lessonKind
        self.subStep = subStep
        self.cefrLevel = cefrLevel
        self.accuracyPercent = accuracyPercent
        self.isReplayOfMastered = isReplayOfMastered
        self.isMistakesBankPractice = isMistakesBankPractice
        self.equippedAvatar = equippedAvatar
        self.dailyXPEarnedBefore = dailyXPEarnedBefore
        self.isSecondLanguageTodayBonus = isSecondLanguageTodayBonus
    }
}

/// Breakdown of XP awarded for transparent scorecard / UI feedback.
public struct PlayXPAwardBreakdown: Equatable, Sendable {
    public let baseXP: Int
    public let accuracyBonusXP: Int
    public let perkBonusXP: Int
    public let wasSoftTapered: Bool
    public let totalXP: Int

    public init(
        baseXP: Int,
        accuracyBonusXP: Int,
        perkBonusXP: Int,
        wasSoftTapered: Bool,
        totalXP: Int
    ) {
        self.baseXP = baseXP
        self.accuracyBonusXP = accuracyBonusXP
        self.perkBonusXP = perkBonusXP
        self.wasSoftTapered = wasSoftTapered
        self.totalXP = totalXP
    }
}

/// Pure, science-backed XP economy engine:
/// - Skill-weighted base XP (`15 / 20 / 30` across `1/3 -> 2/3 -> 3/3`)
/// - Anti-farming replay cap (`5 XP` for replaying already `3/3 Mastered` lessons)
/// - Accuracy-gated precision bonus (`+10 XP` for `100%`, `+5 XP` for `90-99%`)
/// - CEFR difficulty scaling (`A1 1.0x` -> `C2 1.75x`)
/// - Soft daily taper beyond `300 XP/day` (Ebbinghaus spacing: rewards daily consistency over cramming)
/// - 1 active RPG Study Companion perk at a time (skill-aligned, zero pay-to-win)
public enum PlayXPCalculator {
    public static let softDailyTaperThresholdXP: Int = 300
    public static let masteredReplayXP: Int = 5
    public static let mistakesBankBaseXP: Int = 15
    public static let topicChestBaseXP: Int = 40
    public static let treasureHunterBonusXP: Int = 15
    public static let polyglotSparkBonusXP: Int = 20

    public static func cefrMultiplier(for level: CEFRLevel) -> Double {
        switch level {
        case .A1: return 1.00
        case .A2: return 1.10
        case .B1: return 1.20
        case .B2: return 1.35
        case .C1: return 1.50
        case .C2: return 1.75
        }
    }

    public static func levelFinaleXP(for level: CEFRLevel, equippedAvatar: PlayAvatarID) -> Int {
        let base: Int
        switch level {
        case .A1: base = 300
        case .A2: base = 400
        case .B1: base = 500
        case .B2: base = 650
        case .C1: base = 800
        case .C2: base = 1_000
        }
        let perk = equippedAvatar == .vaultKeymaster ? treasureHunterBonusXP : 0
        return base + perk
    }

    public static func topicChestXP(equippedAvatar: PlayAvatarID) -> Int {
        topicChestBaseXP + (equippedAvatar == .vaultKeymaster ? treasureHunterBonusXP : 0)
    }

    public static func lessonXP(for input: PlayXPLessonInput) -> PlayXPAwardBreakdown {
        // Anti-farming: replaying an already 3/3 Mastered lesson grants flat review XP.
        if input.isReplayOfMastered && !input.isMistakesBankPractice {
            let polyglotBonus = (input.equippedAvatar == .kyotoKitsune && input.isSecondLanguageTodayBonus)
                ? polyglotSparkBonusXP : 0
            return PlayXPAwardBreakdown(
                baseXP: masteredReplayXP,
                accuracyBonusXP: 0,
                perkBonusXP: polyglotBonus,
                wasSoftTapered: false,
                totalXP: masteredReplayXP + polyglotBonus
            )
        }

        let rawBase: Int
        if input.isMistakesBankPractice {
            rawBase = mistakesBankBaseXP
        } else {
            switch input.lessonKind {
            case .storyEpisode:
                rawBase = 25
            case .bossQuest:
                rawBase = 35
            case .bonusChest:
                rawBase = topicChestBaseXP
            case .audioCloze, .sentenceBuilder, .vocabBlitz:
                switch max(1, min(3, input.subStep)) {
                case 1: rawBase = 15
                case 2: rawBase = 20
                default: rawBase = 30
                }
            }
        }

        let scaledBase = Int((Double(rawBase) * cefrMultiplier(for: input.cefrLevel)).rounded())

        let accuracyBonus: Int
        if input.accuracyPercent >= 100 {
            accuracyBonus = 10
        } else if input.accuracyPercent >= 90 {
            accuracyBonus = 5
        } else {
            accuracyBonus = 0
        }

        let prePerk = scaledBase + accuracyBonus
        var perkBonus = 0

        switch input.equippedAvatar.perk {
        case .masteryCrown:
            if input.subStep >= 3 || input.lessonKind == .bossQuest {
                perkBonus += max(3, Int((Double(prePerk) * 0.15).rounded()))
            }
        case .mistakeSlayer:
            if input.isMistakesBankPractice {
                perkBonus += max(5, Int((Double(prePerk) * 0.50).rounded()))
            }
        case .grandmasterAura:
            if input.cefrLevel == .B2 || input.cefrLevel == .C1 || input.cefrLevel == .C2 {
                perkBonus += max(3, Int((Double(prePerk) * 0.15).rounded()))
            }
        case .polyglotSpark:
            if input.isSecondLanguageTodayBonus {
                perkBonus += polyglotSparkBonusXP
            }
        default:
            break
        }

        let gross = prePerk + perkBonus
        let shouldTaper = input.dailyXPEarnedBefore >= softDailyTaperThresholdXP
        let finalXP = shouldTaper ? max(5, Int((Double(gross) * 0.50).rounded())) : gross

        return PlayXPAwardBreakdown(
            baseXP: scaledBase,
            accuracyBonusXP: accuracyBonus,
            perkBonusXP: perkBonus,
            wasSoftTapered: shouldTaper,
            totalXP: finalXP
        )
    }

    /// Calculates CEFR-scaled, daily-tapered XP for Practice Lounge mini-games (Spec 005).
    public static func practiceLoungeXP(
        for kind: PracticeLoungeGameKind,
        cefrLevel: CEFRLevel,
        isFirstStampToday: Bool,
        overrideBaseXP: Int? = nil,
        arcadeRushBonusXP: Int = 0,
        includedWeakWords: Bool = false,
        equippedAvatar: PlayAvatarID = .owl,
        dailyXPEarnedBefore: Int = 0,
        isSecondLanguageTodayBonus: Bool = false
    ) -> PlayXPAwardBreakdown {
        let baseRaw = isFirstStampToday ? (overrideBaseXP ?? kind.baseXP) : 10
        let scaledBase = isFirstStampToday
            ? Int((Double(baseRaw) * cefrMultiplier(for: cefrLevel)).rounded())
            : baseRaw
        let bonus = max(0, arcadeRushBonusXP)
        let prePerk = scaledBase + bonus

        var perkBonus = 0
        switch equippedAvatar.perk {
        case .mistakeSlayer:
            if includedWeakWords {
                perkBonus += max(5, Int((Double(prePerk) * 0.50).rounded()))
            }
        case .polyglotSpark:
            if isSecondLanguageTodayBonus {
                perkBonus += polyglotSparkBonusXP
            }
        case .grandmasterAura:
            if cefrLevel == .B2 || cefrLevel == .C1 || cefrLevel == .C2 {
                perkBonus += max(3, Int((Double(prePerk) * 0.15).rounded()))
            }
        default:
            break
        }

        let gross = prePerk + perkBonus
        let shouldTaper = dailyXPEarnedBefore >= softDailyTaperThresholdXP
        let finalXP = shouldTaper ? max(5, Int((Double(gross) * 0.50).rounded())) : gross

        return PlayXPAwardBreakdown(
            baseXP: scaledBase,
            accuracyBonusXP: bonus,
            perkBonusXP: perkBonus,
            wasSoftTapered: shouldTaper,
            totalXP: finalXP
        )
    }
}

/// Evaluates permanent unlock eligibility and live progress for all 14 avatars and 4 prestige frames.
public enum PlayCollectorUnlockEvaluator {
    public static func masteredGoldLessonCount(in profile: PlayProfileState) -> Int {
        profile.lessonSubStepProgress.values.filter { $0 >= 3 }.count
    }

    public static func hasClaimedFinale(atOrAbove minLevel: CEFRLevel, in profile: PlayProfileState) -> Bool {
        let levels = CEFRLevel.allCases
        guard let minIdx = levels.firstIndex(of: minLevel) else { return false }
        let eligibleRaw = Set(levels[minIdx...].map(\.rawValue))
        return profile.claimedLevelFinaleRawValues.contains { key in
            // Keys are either "A1" (legacy German) or "french-A1" / "german-B2"
            let suffix = key.components(separatedBy: "-").last ?? key
            return eligibleRaw.contains(suffix)
        }
    }

    public static func hasPassedExam(atOrAbove minLevel: CEFRLevel? = nil, in examHistory: [ExamAttemptRecord]) -> Bool {
        let levels = CEFRLevel.allCases
        let minIdx = minLevel.flatMap { levels.firstIndex(of: $0) }
        return examHistory.contains { attempt in
            let passedScore = attempt.passed || attempt.overallScore >= 70
            guard passedScore else { return false }
            if let minIdx, let attemptIdx = levels.firstIndex(of: attempt.level) {
                return attemptIdx >= minIdx
            }
            return minIdx == nil
        }
    }

    public static func progress(
        for avatar: PlayAvatarID,
        profile: PlayProfileState,
        activeStudyDays: Int,
        effectiveStreak: Int,
        examHistory: [ExamAttemptRecord]
    ) -> CollectorProgressSnapshot {
        if !avatar.isExclusive {
            return CollectorProgressSnapshot(
                isUnlocked: true,
                progressFraction: 1.0,
                progressLabel: "Starter",
                requirementSummary: avatar.unlockSummary
            )
        }

        let alreadyUnlocked = profile.unlockedAvatarIds.contains(avatar.rawValue)
        let xp = profile.totalXP
        let streak = max(effectiveStreak, profile.currentStreak)
        let chests = profile.claimedChestTopicIds.count
        let goldLessons = masteredGoldLessonCount(in: profile)
        let perfects = profile.perfectLessonCount
        let mistakesCleared = profile.resolvedMistakesCount

        let (meetsNow, fraction, label): (Bool, Double, String) = {
            switch avatar {
            case .flamePhoenix:
                let ok = streak >= 14 && xp >= 2_000
                let frac = (min(1.0, Double(streak) / 14.0) + min(1.0, Double(xp) / 2_000.0)) / 2.0
                return (ok, frac, "\(min(streak, 14))/14d · \(formattedXP(xp))/2k XP")

            case .vaultKeymaster:
                let ok = chests >= 12
                let frac = min(1.0, Double(chests) / 12.0)
                return (ok, frac, "\(min(chests, 12)) / 12 chests")

            case .berlinOwl:
                let hasA1 = hasClaimedFinale(atOrAbove: .A1, in: profile)
                let ok = hasA1 && activeStudyDays >= 30 && xp >= 5_000
                let frac = ((hasA1 ? 1.0 : 0.0) + min(1.0, Double(activeStudyDays) / 30.0) + min(1.0, Double(xp) / 5_000.0)) / 3.0
                return (ok, frac, "\(min(activeStudyDays, 30))/30d · \(formattedXP(xp))/5k XP")

            case .silverSentinel:
                let ok = xp >= LeagueTier.gold.minTotalXP && perfects >= 25
                let frac = (min(1.0, Double(xp) / Double(LeagueTier.gold.minTotalXP)) + min(1.0, Double(perfects) / 25.0)) / 2.0
                return (ok, frac, "\(min(perfects, 25))/25 perfect · \(formattedXP(xp))/5k")

            case .goldLaureate:
                let passedExam = hasPassedExam(atOrAbove: nil, in: examHistory)
                let ok = goldLessons >= 36 && passedExam
                let frac = (min(1.0, Double(goldLessons) / 36.0) * 0.75) + (passedExam ? 0.25 : 0.0)
                return (ok, frac, "\(min(goldLessons, 36))/36 Gold · Exam \(passedExam ? "✓" : "0/1")")

            case .kyotoKitsune:
                let topTwo = profile.xpByLanguage.values.sorted(by: >)
                let lang1 = topTwo.first ?? 0
                let lang2 = topTwo.count >= 2 ? topTwo[1] : 0
                let qualifyingCount = profile.xpByLanguage.values.filter { $0 >= 3_000 }.count
                let ok = qualifyingCount >= 2
                let frac = (min(1.0, Double(lang1) / 3_000.0) + min(1.0, Double(lang2) / 3_000.0)) / 2.0
                return (ok, frac, "\(qualifyingCount)/2 languages ≥ 3k XP")

            case .sapphireDragon:
                let ok = xp >= LeagueTier.sapphire.minTotalXP && mistakesCleared >= 60 && activeStudyDays >= 60
                let frac = (
                    min(1.0, Double(xp) / Double(LeagueTier.sapphire.minTotalXP)) +
                    min(1.0, Double(mistakesCleared) / 60.0) +
                    min(1.0, Double(activeStudyDays) / 60.0)
                ) / 3.0
                return (ok, frac, "\(formattedXP(xp))/15k · \(min(mistakesCleared, 60))/60 fixes")

            case .diamondAstrolabe:
                let hasB2Finale = hasClaimedFinale(atOrAbove: .B2, in: profile)
                let hasB2Exam = hasPassedExam(atOrAbove: .B2, in: examHistory)
                let ok = xp >= LeagueTier.diamond.minTotalXP && hasB2Finale && hasB2Exam && activeStudyDays >= 120
                let frac = (
                    min(1.0, Double(xp) / Double(LeagueTier.diamond.minTotalXP)) +
                    (hasB2Finale ? 1.0 : 0.0) +
                    (hasB2Exam ? 1.0 : 0.0) +
                    min(1.0, Double(activeStudyDays) / 120.0)
                ) / 4.0
                return (ok, frac, "\(formattedXP(xp))/35k · \(min(activeStudyDays, 120))/120d")

            default:
                return (true, 1.0, "Starter")
            }
        }()

        let unlocked = alreadyUnlocked || meetsNow
        return CollectorProgressSnapshot(
            isUnlocked: unlocked,
            progressFraction: unlocked ? 1.0 : fraction,
            progressLabel: unlocked ? "Unlocked" : label,
            requirementSummary: avatar.unlockSummary
        )
    }

    public static func progress(
        for frame: PlayAvatarFrameID,
        profile: PlayProfileState,
        effectiveStreak: Int
    ) -> CollectorProgressSnapshot {
        if frame == .classic {
            return CollectorProgressSnapshot(
                isUnlocked: true,
                progressFraction: 1.0,
                progressLabel: "Default",
                requirementSummary: frame.unlockSummary
            )
        }

        let alreadyUnlocked = profile.unlockedFrameIds.contains(frame.rawValue)
        let xp = profile.totalXP
        let streak = max(effectiveStreak, profile.currentStreak)
        let goldLessons = masteredGoldLessonCount(in: profile)

        let (meetsNow, fraction, label): (Bool, Double, String) = {
            switch frame {
            case .classic:
                return (true, 1.0, "Default")
            case .flame:
                let ok = streak >= 14
                return (ok, min(1.0, Double(streak) / 14.0), "\(min(streak, 14)) / 14d streak")
            case .gold:
                let ok = xp >= LeagueTier.gold.minTotalXP && goldLessons >= 36
                let frac = (min(1.0, Double(xp) / Double(LeagueTier.gold.minTotalXP)) + min(1.0, Double(goldLessons) / 36.0)) / 2.0
                return (ok, frac, "\(formattedXP(xp))/5k · \(min(goldLessons, 36))/36 Gold")
            case .diamond:
                let ok = xp >= LeagueTier.diamond.minTotalXP
                return (ok, min(1.0, Double(xp) / Double(LeagueTier.diamond.minTotalXP)), "\(formattedXP(xp)) / 35k XP")
            }
        }()

        let unlocked = alreadyUnlocked || meetsNow
        return CollectorProgressSnapshot(
            isUnlocked: unlocked,
            progressFraction: unlocked ? 1.0 : fraction,
            progressLabel: unlocked ? "Unlocked" : label,
            requirementSummary: frame.unlockSummary
        )
    }

    /// Evaluates and returns any newly earned avatars or frames not yet recorded in `profile`.
    public static func newlyUnlockedEvents(
        profile: PlayProfileState,
        activeStudyDays: Int,
        effectiveStreak: Int,
        examHistory: [ExamAttemptRecord]
    ) -> (newAvatars: [PlayAvatarID], newFrames: [PlayAvatarFrameID]) {
        var newAvatars: [PlayAvatarID] = []
        for av in PlayAvatarID.exclusiveCases where !profile.unlockedAvatarIds.contains(av.rawValue) {
            let snap = progress(
                for: av,
                profile: profile,
                activeStudyDays: activeStudyDays,
                effectiveStreak: effectiveStreak,
                examHistory: examHistory
            )
            if snap.isUnlocked {
                newAvatars.append(av)
            }
        }

        var newFrames: [PlayAvatarFrameID] = []
        for fr in PlayAvatarFrameID.allCases where fr != .classic && !profile.unlockedFrameIds.contains(fr.rawValue) {
            let snap = progress(for: fr, profile: profile, effectiveStreak: effectiveStreak)
            if snap.isUnlocked {
                newFrames.append(fr)
            }
        }
        return (newAvatars, newFrames)
    }

    private static func formattedXP(_ xp: Int) -> String {
        if xp >= 1_000 {
            return String(format: "%.1fk", Double(xp) / 1_000.0)
        }
        return "\(xp)"
    }
}
