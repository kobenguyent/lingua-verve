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
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.075))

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

// MARK: - Progress Hero Card (Issue #7 — Approved Golden Gate Anti-Squint Spec)

public struct ProgressMilestoneHeroView: View {
    @Bindable var store: CurriculumStore
    let snapshot: ProgressMilestoneSnapshot

    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.accessibilityReduceMotion) private var reduceMotion
    @State private var animatedRing: Double = 0

    public init(store: CurriculumStore, snapshot: ProgressMilestoneSnapshot) {
        self.store = store
        self.snapshot = snapshot
    }

    public var body: some View {
        let primary = snapshot.primaryMilestone
        let levelColor = BrandTheme.cefrColor(for: snapshot.activeLevel.rawValue)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        VStack(alignment: .leading, spacing: 22) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 28) {
                    progressRing(fraction: animatedRing, percent: primary.percentComplete, sky: sky, emerald: emerald)
                    milestoneNarrative(primary: primary, levelColor: levelColor, sky: sky, emerald: emerald)
                    primaryButton(primary: primary)
                }
                VStack(alignment: .leading, spacing: 18) {
                    HStack(alignment: .center, spacing: 20) {
                        progressRing(fraction: animatedRing, percent: primary.percentComplete, sky: sky, emerald: emerald)
                        VStack(alignment: .leading, spacing: 6) {
                            levelBadgeRow(levelColor: levelColor)
                            Text(primary.title)
                                .scaledFont(size: 21, weight: .bold, design: .rounded)
                                .fixedSize(horizontal: false, vertical: true)
                        }
                    }
                    Text(primary.subtitle)
                        .scaledFont(size: 15, weight: .regular)
                        .foregroundStyle(.secondary)
                        .fixedSize(horizontal: false, vertical: true)
                    progressTrack(primary: primary, sky: sky, emerald: emerald)
                    primaryButton(primary: primary)
                }
            }

            if !snapshot.quickWinMilestones.isEmpty {
                VStack(alignment: .leading, spacing: 12) {
                    GoldenGateSectionHairline()
                    HStack {
                        Text("CLOSEST MILESTONES")
                            .scaledFont(size: 12.5, weight: .semibold)
                            .tracking(0.8)
                            .foregroundStyle(.tertiary)
                        Spacer()
                        Text("Ordered by proximity")
                            .scaledFont(size: 13, weight: .medium)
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
            if reduceMotion {
                animatedRing = primary.progressFraction
            } else {
                withAnimation(.spring(response: 0.72, dampingFraction: 0.85)) {
                    animatedRing = primary.progressFraction
                }
            }
        }
        .onChange(of: primary.progressFraction) { _, newValue in
            if reduceMotion {
                animatedRing = newValue
            } else {
                withAnimation(.spring(response: 0.52, dampingFraction: 0.85)) {
                    animatedRing = newValue
                }
            }
        }
    }

    private func progressRing(fraction: Double, percent: Int, sky: Color, emerald: Color) -> some View {
        ZStack {
            Circle()
                .stroke(Color.primary.opacity(colorScheme == .dark ? 0.09 : 0.075), lineWidth: 8)
            Circle()
                .trim(from: 0, to: max(0.02, fraction))
                .stroke(
                    LinearGradient(colors: [BrandTheme.editorialBlue, sky, emerald], startPoint: .topLeading, endPoint: .bottomTrailing),
                    style: StrokeStyle(lineWidth: 8, lineCap: .round)
                )
                .rotationEffect(.degrees(-90))
            Text("\(percent)%")
                .scaledFont(size: 21, weight: .bold, design: .rounded, monospacedDigit: true)
                .foregroundStyle(.primary)
        }
        .frame(width: 96, height: 96)
    }

    private func levelBadgeRow(levelColor: Color) -> some View {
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
                .padding(.horizontal, 10)
                .padding(.vertical, 3)
                .background(Capsule().fill(levelColor.opacity(0.14)))
            Text(snapshot.standingLine)
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(.secondary)
                .monospacedDigit()
                .lineLimit(1)
        }
    }

    private func milestoneNarrative(primary: MilestoneItem, levelColor: Color, sky: Color, emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 8) {
            levelBadgeRow(levelColor: levelColor)
            Text(primary.title)
                .scaledFont(size: 22, weight: .bold, design: .rounded)
                .fixedSize(horizontal: false, vertical: true)
            Text(primary.subtitle)
                .scaledFont(size: 15, weight: .regular)
                .foregroundStyle(.secondary)
                .lineSpacing(2)
                .fixedSize(horizontal: false, vertical: true)
            progressTrack(primary: primary, sky: sky, emerald: emerald)
                .padding(.top, 4)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private func progressTrack(primary: MilestoneItem, sky: Color, emerald: Color) -> some View {
        VStack(alignment: .leading, spacing: 6) {
            HStack {
                Text(primary.progressLabel)
                    .scaledFont(size: 13.5, weight: .semibold)
                    .monospacedDigit()
                Spacer()
                Text(primary.remainingLabel)
                    .scaledFont(size: 13.5, weight: .medium)
                    .foregroundStyle(.secondary)
            }
            LVAnimatedProgressBar(progress: primary.progressFraction, color: emerald, secondaryColor: sky, height: 9)
        }
        .frame(maxWidth: 520)
    }

    private func primaryButton(primary: MilestoneItem) -> some View {
        Button {
            NativeAudioEngine.shared.playClickSound()
            store.courseLanguageId = primary.targetLanguageId
            store.courseLevel = primary.targetLevel
            store.navigateToSuggestionTarget(primary.actionTarget)
        } label: {
            Text(primary.ctaLabel)
                .scaledFont(size: 14.5, weight: .semibold)
                .foregroundStyle(.white)
                .padding(.horizontal, 20)
                .padding(.vertical, 11)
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
                        .scaledFont(size: 12.5, weight: .semibold)
                        .tracking(0.6)
                        .foregroundStyle(accent)
                    Spacer()
                    Text(item.remainingLabel)
                        .scaledFont(size: 13, weight: .semibold)
                        .foregroundStyle(.secondary)
                        .monospacedDigit()
                }
                Text(item.title)
                    .scaledFont(size: 16, weight: .semibold)
                    .foregroundStyle(.primary)
                    .fixedSize(horizontal: false, vertical: true)
                LVAnimatedProgressBar(progress: item.progressFraction, color: accent, height: 7)
                Text(item.progressLabel)
                    .scaledFont(size: 13, weight: .medium)
                    .foregroundStyle(.secondary)
                    .monospacedDigit()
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

// MARK: - Play Path Mastery Card (Decision 3A: Separate from Exam Benchmarks)

public struct PlayPathMasteryCardView: View {
    @Bindable var store: CurriculumStore
    let mastery: PlayPathMasterySummary
    let sevenDayHoursFormatted: String
    let sevenDayGoalHits: Int

    @Environment(\.colorScheme) private var colorScheme

    public init(
        store: CurriculumStore,
        mastery: PlayPathMasterySummary,
        sevenDayHoursFormatted: String,
        sevenDayGoalHits: Int
    ) {
        self.store = store
        self.mastery = mastery
        self.sevenDayHoursFormatted = sevenDayHoursFormatted
        self.sevenDayGoalHits = sevenDayGoalHits
    }

    public var body: some View {
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let sky = PlayPalette.readableSky(for: colorScheme)
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let rose = PlayPalette.readableRose(for: colorScheme)
        let accuracyText: String = {
            guard let avg = mastery.recentAccuracyPercent else { return "New" }
            return "\(avg)% avg · \(mastery.accuracyTrend.badgeSuffix)"
        }()

        VStack(alignment: .leading, spacing: 18) {
            HStack(alignment: .top) {
                VStack(alignment: .leading, spacing: 4) {
                    Text("PLAY PATH MASTERY")
                        .scaledFont(size: 12.5, weight: .semibold)
                        .tracking(0.7)
                        .foregroundStyle(emerald)
                    Text("Active Practice")
                        .scaledFont(size: 20, weight: .bold, design: .rounded)
                }
                Spacer()
                Text(accuracyText)
                    .scaledFont(size: 13, weight: .semibold, monospacedDigit: true)
                    .foregroundStyle(emerald)
                    .padding(.horizontal, 11)
                    .padding(.vertical, 5)
                    .background(Capsule().fill(emerald.opacity(0.12)))
            }

            // Borderless Hairline 2×2 Grid (Zero Box-in-Box Nesting)
            VStack(spacing: 0) {
                HStack(spacing: 0) {
                    metricCell(
                        label: "Gold Mastered (3/3)",
                        value: "\(mastery.goldMasteredLessons) / \(mastery.totalLessons)",
                        subtitle: "Full mastery crowns",
                        color: BrandTheme.deepGold
                    )
                    hairlineVertical
                    metricCell(
                        label: "Ready for Gold (2/3)",
                        value: "\(mastery.readyForGoldLessons)",
                        subtitle: "One step from 3/3",
                        color: sky
                    )
                }
                GoldenGateSectionHairline()
                HStack(spacing: 0) {
                    metricCell(
                        label: "Boss Quests Cleared",
                        value: "\(mastery.bossQuestsCleared) / \(mastery.totalBossQuests)",
                        subtitle: "Active level gates",
                        color: lilac
                    )
                    hairlineVertical
                    metricCell(
                        label: "7-Day Active Study",
                        value: sevenDayHoursFormatted,
                        subtitle: "\(sevenDayGoalHits) of 7 goal days",
                        color: emerald
                    )
                }
            }

            GoldenGateSectionHairline()

            HStack(spacing: 10) {
                Circle()
                    .fill(mastery.unresolvedMistakesCount >= 5 ? rose : emerald)
                    .frame(width: 8, height: 8)
                Text(
                    mastery.unresolvedMistakesCount == 0
                        ? "No saved mistakes yet"
                        : "\(mastery.unresolvedMistakesCount) unresolved item\(mastery.unresolvedMistakesCount == 1 ? "" : "s") in Mistakes Bank"
                )
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(.secondary)
                Spacer()
                Button {
                    NativeAudioEngine.shared.playClickSound()
                    store.navigateToSuggestionTarget(.practiceHub)
                } label: {
                    Text(mastery.unresolvedMistakesCount == 0 ? "Open Practice Hub" : "Review in Practice Hub")
                        .scaledFont(size: 14, weight: .semibold)
                        .foregroundStyle(BrandTheme.editorialBlue)
                }
                .buttonStyle(.plain)
            }
        }
        .padding(22)
        .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func metricCell(label: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(label)
                .scaledFont(size: 13.5, weight: .medium)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .scaledFont(size: 24, weight: .bold, design: .rounded, monospacedDigit: true)
                .foregroundStyle(color)
                .lineLimit(1)
            Text(subtitle)
                .scaledFont(size: 13, weight: .regular)
                .foregroundStyle(.tertiary)
                .lineLimit(1)
        }
        .padding(.vertical, 14)
        .padding(.horizontal, 12)
        .frame(maxWidth: .infinity, alignment: .leading)
    }

    private var hairlineVertical: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07))
            .frame(width: 1, height: 76)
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
