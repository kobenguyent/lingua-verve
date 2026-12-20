import SwiftUI
import LinguaVerveCore

// MARK: - Smooth Spring-Animated Progress Bar

public struct LVAnimatedProgressBar: View {
    public let progress: Double
    public let color: Color
    public var secondaryColor: Color? = nil
    public var height: CGFloat = 8

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedValue: Double = 0

    public init(progress: Double, color: Color, secondaryColor: Color? = nil, height: CGFloat = 8) {
        self.progress = min(1.0, max(0.0, progress))
        self.color = color
        self.secondaryColor = secondaryColor
        self.height = height
    }

    public var body: some View {
        GeometryReader { geo in
            ZStack(alignment: .leading) {
                Capsule(style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08))

                if animatedValue > 0 {
                    Capsule(style: .continuous)
                        .fill(
                            LinearGradient(
                                colors: [secondaryColor ?? color.opacity(0.82), color],
                                startPoint: .leading,
                                endPoint: .trailing
                            )
                        )
                        .frame(width: max(height, geo.size.width * animatedValue))
                }
            }
        }
        .frame(height: height)
        .onAppear {
            if reduceMotion {
                animatedValue = progress
            } else {
                withAnimation(.spring(response: 0.62, dampingFraction: 0.86)) {
                    animatedValue = progress
                }
            }
        }
        .onChange(of: progress) { _, newValue in
            if reduceMotion {
                animatedValue = newValue
            } else {
                withAnimation(.spring(response: 0.50, dampingFraction: 0.86)) {
                    animatedValue = newValue
                }
            }
        }
    }
}

// MARK: - Dual-Ring Momentum Hero (Overview Tab — Golden Gate Editorial v2)

public struct ProgressMilestoneHeroView: View {
    @Bindable var store: CurriculumStore
    let snapshot: ProgressMilestoneSnapshot
    let hoursSnapshot: LearningAnalyticsSnapshot

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedOuterRing: Double = 0
    @State private var animatedInnerRing: Double = 0

    public init(
        store: CurriculumStore,
        snapshot: ProgressMilestoneSnapshot,
        hoursSnapshot: LearningAnalyticsSnapshot
    ) {
        self.store = store
        self.snapshot = snapshot
        self.hoursSnapshot = hoursSnapshot
    }

    public var body: some View {
        let primary = snapshot.primaryMilestone
        let levelColor = BrandTheme.cefrColor(for: snapshot.activeLevel.rawValue)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let todayRemaining = max(0, hoursSnapshot.dailyGoalMinutes - hoursSnapshot.todayMinutes)
        let todayPillText = todayRemaining == 0
            ? "Today's \(hoursSnapshot.dailyGoalMinutes)m goal complete"
            : "\(hoursSnapshot.todayMinutes) / \(hoursSnapshot.dailyGoalMinutes)m today · \(todayRemaining)m left"

        VStack(alignment: .leading, spacing: 22) {
            // Top Meta Row: Active Level + Today Ring Pill | Inline 7-Day Habit Strip
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 12) {
                    statusPills(levelColor: levelColor, todayPillText: todayPillText, emerald: emerald)
                    Spacer(minLength: 12)
                    sevenDayHabitDots(sky: sky, emerald: emerald)
                }
                VStack(alignment: .leading, spacing: 10) {
                    statusPills(levelColor: levelColor, todayPillText: todayPillText, emerald: emerald)
                    sevenDayHabitDots(sky: sky, emerald: emerald)
                }
            }

            // Main Dual-Ring Row
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) {
                    dualProgressRing(
                        outer: animatedOuterRing,
                        inner: animatedInnerRing,
                        percent: primary.percentComplete,
                        sky: sky,
                        emerald: emerald
                    )
                    milestoneNarrative(primary: primary, sky: sky, emerald: emerald)
                    primaryButton(primary: primary)
                }
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 20) {
                        dualProgressRing(
                            outer: animatedOuterRing,
                            inner: animatedInnerRing,
                            percent: primary.percentComplete,
                            sky: sky,
                            emerald: emerald
                        )
                        VStack(alignment: .leading, spacing: 6) {
                            Text(primary.title)
                                .scaledFont(size: 21, weight: .bold, design: .rounded)
                                .fixedSize(horizontal: false, vertical: true)
                            Text(primary.progressLabel)
                                .scaledFont(size: 14, weight: .semibold, monospacedDigit: true)
                                .foregroundStyle(.secondary)
                        }
                    }
                    Text(primary.subtitle)
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    milestoneStepTrack(primary: primary, sky: sky, emerald: emerald)
                    primaryButton(primary: primary)
                }
            }

            // Closest Wins Strip
            if !snapshot.quickWinMilestones.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    GoldenGateSectionHairline()
                    HStack {
                        Text("ALMOST UNLOCKED")
                            .scaledFont(size: 13, weight: .semibold)
                            .tracking(0.7)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("Your 2 closest wins")
                            .scaledFont(size: 13.5, weight: .medium)
                            .foregroundStyle(.tertiary)
                    }

                    LazyVGrid(columns: [GridItem(.adaptive(minimum: 270), spacing: 14)], spacing: 14) {
                        ForEach(snapshot.quickWinMilestones) { item in
                            quickWinTile(item)
                        }
                    }
                }
            }
        }
        .padding(24)
        .goldenGateSurface(cornerRadius: 22)
        .onAppear {
            syncRings(outerTarget: primary.progressFraction, innerTarget: hoursSnapshot.todayProgressFraction)
        }
        .onChange(of: primary.progressFraction) { _, newOuter in
            syncRings(outerTarget: newOuter, innerTarget: hoursSnapshot.todayProgressFraction)
        }
        .onChange(of: hoursSnapshot.todayProgressFraction) { _, newInner in
            syncRings(outerTarget: primary.progressFraction, innerTarget: newInner)
        }
    }

    private func syncRings(outerTarget: Double, innerTarget: Double) {
        if reduceMotion {
            animatedOuterRing = outerTarget
            animatedInnerRing = innerTarget
        } else {
            withAnimation(.spring(response: 0.76, dampingFraction: 0.85)) {
                animatedOuterRing = outerTarget
            }
            withAnimation(.spring(response: 0.88, dampingFraction: 0.86)) {
                animatedInnerRing = innerTarget
            }
        }
    }

    private func statusPills(levelColor: Color, todayPillText: String, emerald: Color) -> some View {
        let code: String = {
            switch snapshot.languageId {
            case "german": return "DE"
            case "french": return "FR"
            case "japanese": return "JA"
            default: return "EN"
            }
        }()
        return HStack(spacing: 10) {
            Text("\(code) · \(snapshot.activeLevel.rawValue)")
                .scaledFont(size: 13.5, weight: .semibold)
                .foregroundStyle(levelColor)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(Capsule().fill(levelColor.opacity(0.14)))
            Text(todayPillText)
                .scaledFont(size: 13.5, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(emerald)
                .padding(.horizontal, 11)
                .padding(.vertical, 4)
                .background(Capsule().fill(emerald.opacity(0.12)))
        }
    }

    private func sevenDayHabitDots(sky: Color, emerald: Color) -> some View {
        HStack(spacing: 7) {
            ForEach(hoursSnapshot.dailySeries7) { day in
                let initial = String(day.shortLabel.prefix(1))
                let fill: Color = day.metGoal
                    ? emerald
                    : (day.minutes > 0 ? sky.opacity(0.24) : Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08))
                let fg: Color = day.metGoal ? .white : (day.minutes > 0 ? sky : .secondary)

                Text(initial)
                    .scaledFont(size: 12, weight: .bold)
                    .foregroundStyle(fg)
                    .frame(width: 28, height: 28)
                    .background(Circle().fill(fill))
                    .overlay(
                        Circle()
                            .strokeBorder(day.isToday ? BrandTheme.editorialBlue : Color.clear, lineWidth: 2)
                    )
                    .help("\(day.shortLabel): \(day.minutes) min")
            }
        }
    }

    private func dualProgressRing(
        outer: Double,
        inner: Double,
        percent: Int,
        sky: Color,
        emerald: Color
    ) -> some View {
        let track = Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08)
        return ZStack {
            // Outer Ring: Next Milestone
            Circle()
                .stroke(track, lineWidth: 8.5)
                .frame(width: 112, height: 112)
            Circle()
                .trim(from: 0, to: max(0.02, outer))
                .stroke(
                    LinearGradient(colors: [BrandTheme.editorialBlue, sky], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 8.5, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 112, height: 112)

            // Inner Ring: Today's Study Goal
            Circle()
                .stroke(track, lineWidth: 7)
                .frame(width: 84, height: 84)
            Circle()
                .trim(from: 0, to: max(0.02, inner))
                .stroke(
                    LinearGradient(colors: [emerald.opacity(0.85), emerald], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 7, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
                .frame(width: 84, height: 84)

            VStack(spacing: 1) {
                Text("\(percent)%")
                    .scaledFont(size: 21, weight: .bold, design: .rounded, monospacedDigit: true)
                    .foregroundStyle(.primary)
                Text("Milestone")
                    .scaledFont(size: 11.5, weight: .semibold)
                    .foregroundStyle(.secondary)
            }
        }
        .frame(width: 120, height: 120)
    }

    private func milestoneNarrative(primary: MilestoneItem, sky: Color, emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 9) {
            Text(primary.title)
                .scaledFont(size: 24, weight: .bold, design: .rounded)
                .fixedSize(horizontal: false, vertical: true)
            Text(primary.subtitle)
                .scaledFont(size: 15.5, weight: .regular)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            milestoneStepTrack(primary: primary, sky: sky, emerald: emerald)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    @ViewBuilder
    private func milestoneStepTrack(primary: MilestoneItem, sky: Color, emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            HStack {
                Text(primary.progressLabel)
                    .scaledFont(size: 14, weight: .semibold, monospacedDigit: true)
                Spacer()
                Text(primary.remainingLabel)
                    .scaledFont(size: 14, weight: .medium)
                    .foregroundStyle(.secondary)
            }

            if let stepCount = primary.discreteStepCount {
                HStack(spacing: 7) {
                    ForEach(0..<stepCount, id: \.self) { index in
                        let isDone = index < primary.currentValue
                        let isNext = index == primary.currentValue
                        Capsule(style: .continuous)
                            .fill(
                                isDone
                                    ? LinearGradient(colors: [BrandTheme.editorialBlue, emerald], startPoint: .leading, endPoint: .trailing)
                                    : LinearGradient(
                                        colors: [
                                            isNext ? sky.opacity(0.32) : Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08),
                                            isNext ? sky.opacity(0.32) : Color.primary.opacity(colorScheme == .dark ? 0.10 : 0.08)
                                        ],
                                        startPoint: .leading,
                                        endPoint: .trailing
                                    )
                            )
                            .frame(height: 8.5)
                    }
                }
            } else {
                LVAnimatedProgressBar(progress: primary.progressFraction, color: emerald, secondaryColor: sky, height: 8.5)
            }
        }
        .frame(maxWidth: 540)
    }

    private func primaryButton(primary: MilestoneItem) -> some View {
        Button {
            NativeAudioEngine.shared.playClickSound()
            store.courseLanguageId = primary.targetLanguageId
            store.courseLevel = primary.targetLevel
            store.navigateToSuggestionTarget(primary.actionTarget)
        } label: {
            Text(primary.ctaLabel)
                .scaledFont(size: 15, weight: .semibold)
                .foregroundStyle(.white)
                .padding(.horizontal, 22)
                .padding(.vertical, 12)
                .background(Capsule().fill(BrandTheme.editorialBlue))
        }
        .buttonStyle(.plain)
        .fixedSize()
    }

    private func quickWinTile(_ item: MilestoneItem) -> some View {
        let accent = accentColor(for: item.accent)
        return Button {
            NativeAudioEngine.shared.playClickSound()
            store.navigateToSuggestionTarget(item.actionTarget)
        } label: {
            VStack(alignment: .leading, spacing: 10) {
                HStack {
                    Text(item.category.displayTag.uppercased())
                        .scaledFont(size: 13, weight: .semibold)
                        .tracking(0.5)
                        .foregroundStyle(accent)
                    Spacer()
                    Text(item.remainingLabel)
                        .scaledFont(size: 13.5, weight: .semibold, monospacedDigit: true)
                        .foregroundStyle(.secondary)
                }
                Text(item.title)
                    .scaledFont(size: 16.5, weight: .semibold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                LVAnimatedProgressBar(progress: item.progressFraction, color: accent, height: 7.5)
                Text(item.progressLabel)
                    .scaledFont(size: 13.5, weight: .medium, monospacedDigit: true)
                    .foregroundStyle(.secondary)
            }
            .padding(16)
            .frame(maxWidth: .infinity, alignment: .leading)
            .background(
                RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous)
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.036 : 0.03))
            )
            .contentShape(RoundedRectangle(cornerRadius: GoldenGateMetrics.nestedCornerRadius, style: .continuous))
        }
        .buttonStyle(.plain)
    }

    private func accentColor(for accent: MilestoneAccent) -> Color {
        switch accent {
        case .sky: return PlayPalette.readableSky(for: colorScheme)
        case .emerald: return PlayPalette.readableEmerald(for: colorScheme)
        case .gold: return BrandTheme.deepGold
        case .lilac: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .rose: return PlayPalette.readableRose(for: colorScheme)
        }
    }
}

// MARK: - Golden Gate Recommended Next Steps (Action-First, Zero AI Cliché Icons)

public struct ProgressSuggestionsDeckView: View {
    @Bindable var store: CurriculumStore
    let suggestions: [LearningSuggestion]

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appFontScale) private var fontScale

    public init(store: CurriculumStore, suggestions: [LearningSuggestion]) {
        self.store = store
        self.suggestions = suggestions
    }

    public var body: some View {
        VStack(alignment: .leading, spacing: 14) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .firstTextBaseline) {
                    Text("Recommended Next Steps")
                        .scaledFont(size: 21, weight: .bold, design: .rounded)
                    Spacer()
                    Text("Highest-impact sessions right now")
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(.secondary)
                }
                VStack(alignment: .leading, spacing: 2) {
                    Text("Recommended Next Steps")
                        .scaledFont(size: 21, weight: .bold, design: .rounded)
                    Text("Highest-impact sessions right now")
                        .scaledFont(size: 14, weight: .medium)
                        .foregroundStyle(.secondary)
                }
            }

            LazyVGrid(
                columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(275, scale: fontScale)), spacing: 16)],
                spacing: 16
            ) {
                ForEach(suggestions) { suggestion in
                    let accent = suggestionColor(suggestion.accent)
                    VStack(alignment: .leading, spacing: 14) {
                        VStack(alignment: .leading, spacing: 9) {
                            HStack(spacing: 8) {
                                Text(suggestion.category.uppercased())
                                    .scaledFont(size: 13, weight: .semibold)
                                    .tracking(0.5)
                                    .foregroundStyle(accent)
                                Spacer()
                                Text(suggestion.protocolBadge)
                                    .scaledFont(size: 13, weight: .medium, monospacedDigit: true)
                                    .foregroundStyle(.tertiary)
                                    .lineLimit(1)
                            }

                            Text(suggestion.title)
                                .scaledFont(size: 18, weight: .bold, design: .rounded)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(suggestion.detail)
                                .scaledFont(size: 14.5, weight: .regular)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)

                            if !suggestion.scienceNote.isEmpty {
                                HStack(alignment: .top, spacing: 10) {
                                    RoundedRectangle(cornerRadius: 2)
                                        .fill(accent.opacity(0.45))
                                        .frame(width: 2.5)
                                    Text(suggestion.scienceNote)
                                        .scaledFont(size: 13.5, weight: .regular)
                                        .foregroundStyle(.tertiary)
                                        .lineSpacing(1.5)
                                        .fixedSize(horizontal: false, vertical: true)
                                }
                                .padding(.top, 2)
                            }
                        }

                        Spacer(minLength: 4)

                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            store.navigateToSuggestion(suggestion)
                        } label: {
                            HStack(spacing: 7) {
                                Text(suggestion.actionTarget.buttonLabel)
                                    .scaledFont(size: 14, weight: .semibold)
                                Image(systemName: "arrow.right")
                                    .font(.system(size: 12, weight: .semibold))
                            }
                            .foregroundStyle(.primary)
                            .padding(.horizontal, 16)
                            .padding(.vertical, 9)
                            .background(
                                Capsule(style: .continuous)
                                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.035))
                                    .overlay(
                                        Capsule(style: .continuous)
                                            .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.09), lineWidth: 1)
                                    )
                            )
                        }
                        .buttonStyle(.plain)
                    }
                    .padding(22)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                    .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
                }
            }
        }
    }

    private func suggestionColor(_ accent: SuggestionAccent) -> Color {
        switch accent {
        case .emerald: return PlayPalette.readableEmerald(for: colorScheme)
        case .sky: return PlayPalette.readableSky(for: colorScheme)
        case .lilac: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .amber: return BrandTheme.deepGold
        case .rose: return PlayPalette.readableRose(for: colorScheme)
        }
    }
}

// MARK: - Play Path Mastery Strip (Horizontal 4-Col Hairline Strip)

public struct PlayPathMasteryCardView: View {
    @Bindable var store: CurriculumStore
    let mastery: PlayPathMasterySummary
    let sevenDayGoalHits: Int

    @Environment(\.colorScheme) private var colorScheme

    public init(
        store: CurriculumStore,
        mastery: PlayPathMasterySummary,
        sevenDayGoalHits: Int
    ) {
        self.store = store
        self.mastery = mastery
        self.sevenDayGoalHits = sevenDayGoalHits
    }

    public var body: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let accuracyText: String = {
            guard let avg = mastery.recentAccuracyPercent else { return "New" }
            return "\(avg)% avg · \(mastery.accuracyTrend.badgeSuffix)"
        }()

        VStack(alignment: .leading, spacing: 18) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 12) {
                    headerTitles(emerald: emerald)
                    Spacer()
                    headerActions(accuracyText: accuracyText, emerald: emerald)
                }
                VStack(alignment: .leading, spacing: 10) {
                    headerTitles(emerald: emerald)
                    headerActions(accuracyText: accuracyText, emerald: emerald)
                }
            }

            // Full-Width 4-Column Hairline Strip on Desktop, 2×2 on Compact
            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    metricCell(label: "Gold Mastered (3/3)", value: "\(mastery.goldMasteredLessons) / \(mastery.totalLessons)", subtitle: "Full mastery crowns", color: BrandTheme.deepGold)
                    hairlineVertical
                    metricCell(label: "Ready for Gold (2/3)", value: "\(mastery.readyForGoldLessons)", subtitle: "One step from 3/3", color: sky)
                    hairlineVertical
                    metricCell(label: "Boss Quests Cleared", value: "\(mastery.bossQuestsCleared) / \(mastery.totalBossQuests)", subtitle: "Active level gates", color: lilac)
                    hairlineVertical
                    metricCell(label: "7-Day Goal Streak", value: "\(sevenDayGoalHits) / 7", subtitle: "Days meeting target", color: emerald)
                }

                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        metricCell(label: "Gold Mastered (3/3)", value: "\(mastery.goldMasteredLessons) / \(mastery.totalLessons)", subtitle: "Full mastery crowns", color: BrandTheme.deepGold)
                        hairlineVertical
                        metricCell(label: "Ready for Gold (2/3)", value: "\(mastery.readyForGoldLessons)", subtitle: "One step from 3/3", color: sky)
                    }
                    GoldenGateSectionHairline()
                    HStack(spacing: 0) {
                        metricCell(label: "Boss Quests Cleared", value: "\(mastery.bossQuestsCleared) / \(mastery.totalBossQuests)", subtitle: "Active level gates", color: lilac)
                        hairlineVertical
                        metricCell(label: "7-Day Goal Streak", value: "\(sevenDayGoalHits) / 7", subtitle: "Days meeting target", color: emerald)
                    }
                }
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, alignment: .leading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func headerTitles(emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 3) {
            Text("PLAY PATH MASTERY")
                .scaledFont(size: 13, weight: .semibold)
                .tracking(0.6)
                .foregroundStyle(emerald)
            Text("Active Practice Summary")
                .scaledFont(size: 20, weight: .bold, design: .rounded)
        }
    }

    private func headerActions(accuracyText: String, emerald: Color) -> some View {
        HStack(spacing: 10) {
            Text(accuracyText)
                .scaledFont(size: 13.5, weight: .semibold, monospacedDigit: true)
                .foregroundStyle(emerald)
                .padding(.horizontal, 12)
                .padding(.vertical, 6)
                .background(Capsule().fill(emerald.opacity(0.12)))

            Button {
                NativeAudioEngine.shared.playClickSound()
                store.navigateToSuggestionTarget(.practiceHub)
            } label: {
                Text(
                    mastery.unresolvedMistakesCount > 0
                        ? "Clear \(mastery.unresolvedMistakesCount) Mistakes"
                        : "Open Practice Hub"
                )
                .scaledFont(size: 13.5, weight: .semibold)
                .foregroundStyle(.primary)
                .padding(.horizontal, 14)
                .padding(.vertical, 7)
                .background(
                    Capsule(style: .continuous)
                        .fill(Color.primary.opacity(colorScheme == .dark ? 0.05 : 0.035))
                        .overlay(
                            Capsule(style: .continuous)
                                .strokeBorder(Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.09), lineWidth: 1)
                        )
                )
            }
            .buttonStyle(.plain)
        }
    }

    private func metricCell(label: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .scaledFont(size: 13.5, weight: .medium)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .scaledFont(size: 26, weight: .bold, design: .rounded, monospacedDigit: true)
                .foregroundStyle(color)
                .lineLimit(1)
            Text(subtitle)
                .scaledFont(size: 13.5, weight: .regular)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(.vertical, 8)
        .padding(.horizontal, 14)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hairlineVertical: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07))
            .frame(width: 1, height: 68)
    }
}

// MARK: - Compact Right-Rail Next Milestone Card (Decision 1B: Play Path)

public struct PlayPathNextMilestoneRailCard: View {
    @Bindable var store: CurriculumStore
    public var onContinuePrimary: () -> Void

    @Environment(\.colorScheme) private var colorScheme

    public init(store: CurriculumStore, onContinuePrimary: @escaping () -> Void) {
        self.store = store
        self.onContinuePrimary = onContinuePrimary
    }

    public var body: some View {
        let snapshot = store.progressMilestoneSnapshot(languageId: store.courseLanguageId)
        let primary = snapshot.primaryMilestone
        let sky = LVPalette.skyGlow(for: colorScheme)
        let emerald = LVPalette.emerald(for: colorScheme)

        LVGlassCard(cornerRadius: LVRadius.panel, contentPadding: 18) {
            VStack(alignment: .leading, spacing: 14) {
                HStack(spacing: 8) {
                    Circle()
                        .fill(sky)
                        .frame(width: 8, height: 8)
                    Text("NEXT MILESTONE")
                        .lvFont(12.5, weight: .bold)
                        .tracking(0.6)
                        .foregroundStyle(sky)
                    Spacer()
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        store.activeWorkspace = .progress
                    } label: {
                        Text("Full Dossier")
                            .lvFont(13, weight: .semibold)
                            .foregroundStyle(.secondary)
                    }
                    .buttonStyle(.plain)
                }

                VStack(alignment: .leading, spacing: 4) {
                    Text(primary.title)
                        .lvFont(17, weight: .bold)
                        .fixedSize(horizontal: false, vertical: true)
                    Text(primary.progressLabel)
                        .lvFont(13.5, weight: .medium, monospacedDigits: true)
                        .foregroundStyle(.secondary)
                }

                VStack(spacing: 6) {
                    LVAnimatedProgressBar(
                        progress: primary.progressFraction,
                        color: emerald,
                        secondaryColor: sky,
                        height: 8
                    )
                    HStack {
                        Text("\(primary.percentComplete)% complete")
                            .lvFont(13, weight: .semibold, monospacedDigits: true)
                            .foregroundStyle(emerald)
                        Spacer()
                        Text(primary.remainingLabel)
                            .lvFont(13, weight: .medium)
                            .foregroundStyle(.secondary)
                    }
                }

                if let quickWin = snapshot.quickWinMilestones.first {
                    Divider()
                    HStack(spacing: 10) {
                        VStack(alignment: .leading, spacing: 2) {
                            Text("ALSO CLOSE")
                                .lvFont(11.5, weight: .bold)
                                .foregroundStyle(.tertiary)
                            Text("\(quickWin.title) · \(quickWin.remainingLabel)")
                                .lvFont(13.5, weight: .semibold)
                                .lineLimit(1)
                        }
                        Spacer(minLength: 6)
                        Button {
                            NativeAudioEngine.shared.playClickSound()
                            onContinuePrimary()
                        } label: {
                            Text("Go")
                                .lvFont(13.5, weight: .bold)
                                .foregroundStyle(.white)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 7)
                                .background(Capsule().fill(LVPalette.sapphire(for: colorScheme)))
                        }
                        .buttonStyle(.plain)
                    }
                }
            }
        }
    }
}
