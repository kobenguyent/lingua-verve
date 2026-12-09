import SwiftUI
import Combine
import LinguaVerveCore

// MARK: - Option 01: Fitness Rings & Glass Bento Learning Hours Dashboard

/// Local-first Learning Hours, Pattern Analysis & Smart Suggestions dashboard (Issue #1).
public struct LearningHoursDashboardView: View {
    @Bindable var store: CurriculumStore
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appFontScale) private var fontScale
    @State private var selectedRangeDays: Int = 7
    @State private var hoveredDayKey: String? = nil

    private let goalPresets: [Int] = [15, 30, 45, 60]

    public init(store: CurriculumStore) {
        self.store = store
    }

    public var body: some View {
        let snapshot = store.learningAnalyticsSnapshot()

        VStack(alignment: .leading, spacing: 18) {
            // 1. Hero Focus Ring + 4 KPI Tiles
            heroFocusCard(snapshot: snapshot)

            // 2. 2-Column Analytics Bento: Study Cadence (7D/14D) + Peak Focus Windows & Activity Mix
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    cadenceChartCard(snapshot: snapshot)
                        .frame(maxWidth: .infinity)
                    patternAnalysisCard(snapshot: snapshot)
                        .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: 18) {
                    cadenceChartCard(snapshot: snapshot)
                    patternAnalysisCard(snapshot: snapshot)
                }
            }

            // 3. Smart Suggestions Deck (3 Prioritized Actionable Cards)
            suggestionsDeck(snapshot: snapshot)
        }
    }

    // MARK: - 1. Hero Focus Ring + 4 KPIs

    private func heroFocusCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)

        let pct = min(100, Int((snapshot.todayProgressFraction * 100.0).rounded()))

        return ViewThatFits(in: .horizontal) {
            HStack(alignment: .center, spacing: 24) {
                dailyRingBlock(snapshot: snapshot, pct: pct, sky: sky, emerald: emerald)
                    .frame(width: 280, alignment: .leading)

                Rectangle()
                    .fill(Color.primary.opacity(isDark ? 0.09 : 0.10))
                    .frame(width: 1, height: 108)

                kpiTilesGrid(snapshot: snapshot, sky: sky, emerald: emerald, lilac: lilac, amber: amber)
                    .frame(maxWidth: .infinity)
            }

            VStack(alignment: .leading, spacing: 18) {
                dailyRingBlock(snapshot: snapshot, pct: pct, sky: sky, emerald: emerald)
                GoldenGateSectionHairline()
                kpiTilesGrid(snapshot: snapshot, sky: sky, emerald: emerald, lilac: lilac, amber: amber)
            }
        }
        .padding(22)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func dailyRingBlock(
        snapshot: LearningAnalyticsSnapshot,
        pct: Int,
        sky: Color,
        emerald: Color
    ) -> some View {
        HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(0.08), lineWidth: 10)

                Circle()
                    .trim(from: 0, to: max(0.02, snapshot.todayProgressFraction))
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [sky, emerald, sky]),
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 10, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: emerald.opacity(snapshot.todayProgressFraction >= 1.0 ? 0.40 : 0.18), radius: 8)
                    .animation(.spring(response: 0.55, dampingFraction: 0.84), value: snapshot.todayProgressFraction)

                VStack(spacing: 1) {
                    Text("\(pct)%")
                        .scaledFont(size: 16, weight: .bold, design: .rounded)
                        .monospacedDigit()
                    if snapshot.todayProgressFraction >= 1.0 {
                        Image(systemName: "checkmark")
                            .font(.system(size: 10, weight: .bold))
                            .foregroundStyle(emerald)
                    }
                }
            }
            .frame(width: 88, height: 88)

            VStack(alignment: .leading, spacing: 4) {
                Text("TODAY'S FOCUS")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .tracking(1.1)
                    .foregroundStyle(sky)

                HStack(alignment: .firstTextBaseline, spacing: 4) {
                    Text("\(snapshot.todayMinutes)m")
                        .scaledFont(size: 26, weight: .bold, design: .rounded)
                        .monospacedDigit()
                    Text("/ \(snapshot.dailyGoalMinutes)m")
                        .scaledFont(size: 13.5, weight: .semibold, design: .rounded)
                        .monospacedDigit()
                        .foregroundStyle(.secondary)
                }

                Text(snapshot.todayProgressFraction >= 1.0 ? "Daily goal achieved!" : "\(max(0, snapshot.dailyGoalMinutes - snapshot.todayMinutes))m left today")
                    .scaledFont(size: 12, weight: .medium, design: .rounded)
                    .foregroundStyle(snapshot.todayProgressFraction >= 1.0 ? emerald : .secondary)

                HStack(spacing: 6) {
                    ForEach(goalPresets, id: \.self) { mins in
                        let active = snapshot.dailyGoalMinutes == mins
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                store.setDailyLearningGoal(minutes: mins)
                            }
                        } label: {
                            Text("\(mins)m")
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .foregroundStyle(active ? emerald : .secondary)
                                .padding(.horizontal, 7.5)
                                .padding(.vertical, 4)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? emerald.opacity(0.16) : Color.primary.opacity(0.04))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 7, style: .continuous)
                                                .strokeBorder(active ? emerald.opacity(0.45) : Color.primary.opacity(0.10), lineWidth: 1)
                                        )
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(.top, 5)
            }
        }
    }

    private func kpiTilesGrid(
        snapshot: LearningAnalyticsSnapshot,
        sky: Color,
        emerald: Color,
        lilac: Color,
        amber: Color
    ) -> some View {
        let wowSubtitle: String = {
            if let delta = snapshot.weekOverWeekDeltaPercent {
                if delta > 0 { return "↑ \(delta)% vs last week" }
                if delta < 0 { return "↓ \(abs(delta))% vs last week" }
                return "Steady vs last week"
            }
            return "\(snapshot.sevenDayGoalHitCount)/7 goal days"
        }()

        let depthSubtitle: String = {
            if snapshot.averageSessionMinutes == 0 { return "No sessions yet" }
            if snapshot.averageSessionMinutes < 8 { return "Quick micro-bursts" }
            if snapshot.averageSessionMinutes <= 45 { return "Optimal focus depth" }
            return "Long marathon blocks"
        }()

        let peakValue = snapshot.peakWindow?.shortRangeLabel ?? "—"
        let peakSubtitle: String = {
            if let peak = snapshot.peakWindow {
                if let acc = snapshot.peakWindowAccuracy {
                    return "\(peak.displayName) · \(acc)% acc"
                }
                return "\(peak.displayName) leader"
            }
            let needed = max(0, LearningPatternAnalyzer.minimumSessionsForPeakWindow - snapshot.lifetimeSessionCount)
            return needed > 0 ? "Calibrating (\(needed) more)" : "Gathering data"
        }()

        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(140, scale: fontScale)), spacing: 12)],
            spacing: 12
        ) {
            bentoKPI(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle, accent: emerald)
            bentoKPI(title: "Lifetime Hours", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", accent: sky)
            bentoKPI(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle, accent: lilac)
            bentoKPI(title: "Peak Window", value: peakValue, subtitle: peakSubtitle, accent: amber)
        }
    }

    private func bentoKPI(title: String, value: String, subtitle: String, accent: Color) -> some View {
        VStack(alignment: .leading, spacing: 5) {
            Text(title)
                .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                .foregroundStyle(.secondary)
                .lineLimit(1)
            Text(value)
                .scaledFont(size: 22, weight: .bold, design: .rounded)
                .monospacedDigit()
                .lineLimit(1)
            Text(subtitle)
                .scaledFont(size: 11, weight: .semibold, design: .rounded)
                .foregroundStyle(accent)
                .lineLimit(1)
        }
        .frame(maxWidth: .infinity, alignment: .leading)
        .padding(14)
        .goldenGateSurface(cornerRadius: 15)
    }

    // MARK: - 2A. Study Cadence Bar Chart (7D / 14D)

    private func cadenceChartCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let series = selectedRangeDays == 7 ? snapshot.dailySeries7 : snapshot.dailySeries14
        let maxMinutes = max(snapshot.dailyGoalMinutes + 10, series.map(\.minutes).max() ?? snapshot.dailyGoalMinutes)
        let chartHeight: CGFloat = 140
        let goalYFraction = min(0.95, max(0.08, Double(snapshot.dailyGoalMinutes) / Double(max(1, maxMinutes))))

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 2) {
                    Text("STUDY CADENCE")
                        .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                        .tracking(1.1)
                        .foregroundStyle(sky)
                    Text("Daily Active Minutes")
                        .scaledFont(size: 16.5, weight: .bold, design: .rounded)
                }

                Spacer()

                HStack(spacing: 3) {
                    rangePill(days: 7, label: "7D", sky: sky)
                    rangePill(days: 14, label: "14D", sky: sky)
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.primary.opacity(0.05))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.09), lineWidth: 1))
                )
            }

            // Custom Smooth Bar Chart with Dashed Daily Goal Reference Line
            ZStack(alignment: .bottom) {
                // Dashed Goal Line
                VStack {
                    Spacer()
                    HStack(spacing: 6) {
                        Rectangle()
                            .stroke(style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                            .foregroundStyle(emerald.opacity(0.45))
                            .frame(height: 1)
                        Text("\(snapshot.dailyGoalMinutes)m")
                            .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                            .foregroundStyle(emerald)
                            .padding(.horizontal, 5)
                            .padding(.vertical, 2)
                            .background(Capsule().fill(emerald.opacity(0.14)))
                    }
                    .padding(.bottom, CGFloat(goalYFraction) * chartHeight + 22)
                }
                .allowsHitTesting(false)

                HStack(alignment: .bottom, spacing: selectedRangeDays == 7 ? 12 : 6) {
                    ForEach(series) { point in
                        let barHeight = max(6, CGFloat(Double(point.minutes) / Double(max(1, maxMinutes))) * chartHeight)
                        let isHovered = hoveredDayKey == point.dayKey

                        VStack(spacing: 6) {
                            Text(point.minutes > 0 ? "\(point.minutes)" : "")
                                .scaledFont(size: selectedRangeDays == 7 ? 10.5 : 9, weight: .bold, design: .monospaced)
                                .foregroundStyle(point.metGoal ? emerald : .secondary)
                                .frame(height: 13)

                            RoundedRectangle(cornerRadius: selectedRangeDays == 7 ? 8 : 5, style: .continuous)
                                .fill(
                                    point.minutes == 0
                                        ? LinearGradient(colors: [Color.primary.opacity(0.06), Color.primary.opacity(0.04)], startPoint: .top, endPoint: .bottom)
                                        : (point.metGoal
                                           ? LinearGradient(colors: [emerald, emerald.opacity(0.35)], startPoint: .top, endPoint: .bottom)
                                           : LinearGradient(colors: [sky, sky.opacity(0.32)], startPoint: .top, endPoint: .bottom))
                                )
                                .frame(maxWidth: selectedRangeDays == 7 ? 34 : 18, minHeight: barHeight, maxHeight: barHeight)
                                .shadow(color: point.metGoal ? emerald.opacity(isHovered ? 0.45 : 0.22) : .clear, radius: 8)
                                .scaleEffect(y: isHovered ? 1.04 : 1.0, anchor: .bottom)
                                .animation(.spring(response: 0.30, dampingFraction: 0.84), value: barHeight)

                            Text(selectedRangeDays == 7 ? point.shortLabel : String(point.shortLabel.prefix(1)))
                                .scaledFont(size: 10.5, weight: point.isToday ? .bold : .medium, design: .monospaced)
                                .foregroundStyle(point.isToday ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .onHover { hovering in
                            hoveredDayKey = hovering ? point.dayKey : (hoveredDayKey == point.dayKey ? nil : hoveredDayKey)
                        }
                    }
                }
                .frame(height: chartHeight + 42, alignment: .bottom)
            }
        }
        .padding(20)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func rangePill(days: Int, label: String, sky: Color) -> some View {
        let active = selectedRangeDays == days
        return Button {
            withAnimation(.spring(response: 0.28, dampingFraction: 0.85)) {
                selectedRangeDays = days
            }
        } label: {
            Text(label)
                .scaledFont(size: 11, weight: .bold, design: .monospaced)
                .foregroundStyle(active ? sky : .secondary)
                .padding(.horizontal, 10)
                .padding(.vertical, 5)
                .background(
                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                        .fill(active ? sky.opacity(0.18) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2B. Peak Focus Windows & Activity Mix

    private func patternAnalysisCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 2) {
                Text("PATTERN ANALYSIS")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .tracking(1.1)
                    .foregroundStyle(sky)
                Text("Peak Focus Windows & Activity Mix")
                    .scaledFont(size: 16.5, weight: .bold, design: .rounded)
            }

            VStack(spacing: 11) {
                ForEach(snapshot.bucketStats) { stat in
                    VStack(alignment: .leading, spacing: 5) {
                        HStack(spacing: 6) {
                            Image(systemName: stat.bucket.systemImage)
                                .font(.system(size: 11.5, weight: .semibold))
                                .foregroundStyle(stat.isPeak ? emerald : .secondary)
                            Text("\(stat.bucket.displayName) (\(stat.bucket.shortRangeLabel))")
                                .scaledFont(size: 12.5, weight: stat.isPeak ? .bold : .medium, design: .rounded)
                                .foregroundStyle(stat.isPeak ? .primary : .secondary)
                            if stat.isPeak {
                                Text("PEAK")
                                    .scaledFont(size: 9.5, weight: .bold, design: .monospaced)
                                    .foregroundStyle(emerald)
                                    .padding(.horizontal, 6)
                                    .padding(.vertical, 2)
                                    .background(Capsule().fill(emerald.opacity(0.16)))
                            }
                            Spacer()
                            Text(stat.averageAccuracy.map { "\(stat.totalMinutes)m · \($0)% acc" } ?? "\(stat.totalMinutes)m")
                                .scaledFont(size: 11.5, weight: .semibold, design: .monospaced)
                                .monospacedDigit()
                                .foregroundStyle(stat.isPeak ? emerald : .secondary)
                        }

                        GeometryReader { geo in
                            ZStack(alignment: .leading) {
                                Capsule()
                                    .fill(Color.primary.opacity(0.07))
                                Capsule()
                                    .fill(
                                        stat.isPeak
                                            ? LinearGradient(colors: [sky, emerald], startPoint: .leading, endPoint: .trailing)
                                            : LinearGradient(colors: [bucketColor(stat.bucket).opacity(0.80), bucketColor(stat.bucket).opacity(0.45)], startPoint: .leading, endPoint: .trailing)
                                    )
                                    .frame(width: stat.totalMinutes > 0 ? max(8, geo.size.width * stat.shareOfMax) : 0)
                            }
                        }
                        .frame(height: 7)
                    }
                }
            }

            // Activity Mix Segmented Bar + Legend
            VStack(alignment: .leading, spacing: 9) {
                if snapshot.activityMix.isEmpty {
                    Capsule()
                        .fill(Color.primary.opacity(0.06))
                        .frame(height: 9)
                    Text("Complete any lesson, exam, or AI Coach session to map your activity mix.")
                        .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                } else {
                    GeometryReader { geo in
                        HStack(spacing: 3) {
                            ForEach(snapshot.activityMix) { item in
                                RoundedRectangle(cornerRadius: 4, style: .continuous)
                                    .fill(activityColor(item.kind))
                                    .frame(width: max(6, geo.size.width * (Double(item.sharePercent) / 100.0) - 3))
                            }
                        }
                    }
                    .frame(height: 9)

                    FlowLayout(spacing: 12, lineSpacing: 6) {
                        ForEach(snapshot.activityMix) { item in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(activityColor(item.kind))
                                    .frame(width: 7, height: 7)
                                Text("\(item.kind.displayName) \(item.sharePercent)%")
                                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(.top, 4)
        }
        .padding(20)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    // MARK: - 3. Smart Suggestions Deck

    private func suggestionsDeck(snapshot: LearningAnalyticsSnapshot) -> some View {
        LazyVGrid(
            columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(270, scale: fontScale)), spacing: 14)],
            spacing: 14
        ) {
            ForEach(snapshot.suggestions) { suggestion in
                let accent = suggestionColor(suggestion.accent)

                HStack(spacing: 0) {
                    Capsule()
                        .fill(accent)
                        .frame(width: 3)
                        .padding(.vertical, 14)

                    VStack(alignment: .leading, spacing: 10) {
                        VStack(alignment: .leading, spacing: 5) {
                            Text("✦ \(suggestion.category.uppercased())")
                                .scaledFont(size: 10, weight: .bold, design: .monospaced)
                                .tracking(0.9)
                                .foregroundStyle(accent)

                            Text(suggestion.title)
                                .scaledFont(size: 15, weight: .bold, design: .rounded)
                                .fixedSize(horizontal: false, vertical: true)

                            Text(suggestion.detail)
                                .scaledFont(size: 12.5, weight: .regular, design: .rounded)
                                .foregroundStyle(.secondary)
                                .lineSpacing(2)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Spacer(minLength: 4)

                        Button {
                            store.navigateToSuggestionTarget(suggestion.actionTarget)
                        } label: {
                            Text(suggestion.actionTarget.buttonLabel)
                                .scaledFont(size: 12, weight: .bold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 13)
                                .padding(.vertical, 7)
                                .background(
                                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                                        .fill(Color.primary.opacity(0.06))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                                .strokeBorder(accent.opacity(0.32), lineWidth: 1)
                                        )
                                )
                                .silkyHover(cornerRadius: 10, glowColor: accent, hoverScale: 1.03, showSheen: false)
                        }
                        .silkyTactile(pressedScale: 0.96)
                    }
                    .padding(.leading, 14)
                    .padding(.trailing, 16)
                    .padding(.vertical, 16)
                    .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                }
                .goldenGateSurface(cornerRadius: 18)
            }
        }
    }

    // MARK: - Color Helpers

    private func bucketColor(_ bucket: StudyTimeBucket) -> Color {
        switch bucket {
        case .morning: return PlayPalette.readableSky(for: colorScheme)
        case .afternoon: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .evening: return PlayPalette.readableEmerald(for: colorScheme)
        case .lateNight: return PlayPalette.readableAmber(for: colorScheme)
        }
    }

    private func activityColor(_ kind: StudyActivityKind) -> Color {
        switch kind {
        case .playPath: return PlayPalette.readableEmerald(for: colorScheme)
        case .classicCourse: return PlayPalette.readableSky(for: colorScheme)
        case .examSimulator: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .aiCoach: return PlayPalette.readableAmber(for: colorScheme)
        case .preTest: return Color.indigo
        case .fieldManual: return Color.secondary
        }
    }

    private func suggestionColor(_ accent: SuggestionAccent) -> Color {
        switch accent {
        case .emerald: return PlayPalette.readableEmerald(for: colorScheme)
        case .sky: return PlayPalette.readableSky(for: colorScheme)
        case .lilac: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .amber: return PlayPalette.readableAmber(for: colorScheme)
        case .rose: return PlayPalette.readableRose(for: colorScheme)
        }
    }
}

// MARK: - Automatic Foreground Learning Session ViewModifier

/// Automatically tracks active learning time while a learning view is visible, ticking every 5 seconds
/// and pausing cleanly on background/idle.
public struct TrackLearningSessionModifier: ViewModifier {
    var store: CurriculumStore
    let activity: StudyActivityKind
    let languageId: String?
    let cefrLevel: CEFRLevel?

    @State private var sessionToken: UUID? = nil
    private let heartbeat = Timer.publish(every: 5, on: .main, in: .common).autoconnect()

    public func body(content: Content) -> some View {
        content
            .onAppear {
                sessionToken = store.beginLearningSession(
                    activity: activity,
                    languageId: languageId,
                    cefrLevel: cefrLevel
                )
            }
            .onDisappear {
                store.endLearningSession(token: sessionToken)
                sessionToken = nil
            }
            .onReceive(heartbeat) { _ in
                store.tickLearningSession()
            }
            .simultaneousGesture(
                TapGesture().onEnded {
                    store.recordLearningInteraction()
                }
            )
    }
}

public extension View {
    /// Automatically logs active foreground learning time for this screen into `CurriculumStore`.
    func trackLearningSession(
        store: CurriculumStore,
        activity: StudyActivityKind,
        languageId: String? = nil,
        cefrLevel: CEFRLevel? = nil
    ) -> some View {
        modifier(
            TrackLearningSessionModifier(
                store: store,
                activity: activity,
                languageId: languageId,
                cefrLevel: cefrLevel
            )
        )
    }
}
