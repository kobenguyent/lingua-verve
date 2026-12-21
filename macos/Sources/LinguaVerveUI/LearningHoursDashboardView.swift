import SwiftUI
import Combine
import LinguaVerveCore

// MARK: - Prototype C: Unified Glass Monolith Learning Hours Dashboard

public enum LearningHoursDisplayMode: String, Sendable {
    case full
    case habitsOnly
}

/// Local-first Learning Hours, Pattern Analysis & Smart Suggestions dashboard (Issue #1).
public struct LearningHoursDashboardView: View {
    @Bindable var store: CurriculumStore
    public var filterLang: String
    public var displayMode: LearningHoursDisplayMode
    @Environment(\.colorScheme) private var colorScheme
    @Environment(\.appFontScale) private var fontScale
    @State private var selectedRangeDays: Int = 7
    @State private var hoveredDayKey: String? = nil

    private let goalPresets: [Int] = [15, 30, 45, 60]

    public init(
        store: CurriculumStore,
        filterLang: String = "all",
        displayMode: LearningHoursDisplayMode = .full
    ) {
        self.store = store
        self.filterLang = filterLang
        self.displayMode = displayMode
    }

    public var body: some View {
        let snapshot = store.learningAnalyticsSnapshot(languageId: filterLang)

        VStack(alignment: .leading, spacing: 18) {
            if displayMode == .habitsOnly {
                habitsGoalSummaryCard(snapshot: snapshot)
            } else {
                // 1. Unified Hero Monolith (Focus Ring + Borderless Hairline KPI Grid)
                unifiedHeroMonolith(snapshot: snapshot)
            }

            // 2. 2-Column Analytics Stage (Cadence Chart + Focus Rhythm)
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .top, spacing: 18) {
                    cadenceChartCard(snapshot: snapshot)
                        .frame(maxWidth: .infinity)
                    focusRhythmCard(snapshot: snapshot)
                        .frame(maxWidth: .infinity)
                }
                VStack(alignment: .leading, spacing: 18) {
                    cadenceChartCard(snapshot: snapshot)
                    focusRhythmCard(snapshot: snapshot)
                }
            }

            if displayMode == .full {
                // 3. Top-Shimmer Smart Suggestions Trio
                suggestionsDeck(snapshot: snapshot)
            }
        }
    }

    // MARK: - Habits Summary Strip (Study Habits Tab — Golden Gate Anti-Squint)

    private func habitsGoalSummaryCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)

        return VStack(alignment: .leading, spacing: 18) {
            ViewThatFits(in: .horizontal) {
                HStack(alignment: .center, spacing: 14) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("DAILY STUDY GOAL")
                            .scaledFont(size: 13, weight: .semibold)
                            .tracking(0.6)
                            .foregroundStyle(sky)
                        Text("Time, Consistency & Focus")
                            .scaledFont(size: 21, weight: .bold, design: .rounded)
                    }
                    Spacer()
                    goalPresetPicker(snapshot: snapshot, emerald: emerald)
                }
                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 3) {
                        Text("DAILY STUDY GOAL")
                            .scaledFont(size: 13, weight: .semibold)
                            .tracking(0.6)
                            .foregroundStyle(sky)
                        Text("Time, Consistency & Focus")
                            .scaledFont(size: 21, weight: .bold, design: .rounded)
                    }
                    goalPresetPicker(snapshot: snapshot, emerald: emerald)
                }
            }

            ViewThatFits(in: .horizontal) {
                HStack(spacing: 0) {
                    habitMetricCell(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle(snapshot), color: emerald)
                    habitHairline
                    habitMetricCell(title: "Lifetime Study", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", color: sky)
                    habitHairline
                    habitMetricCell(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle(snapshot), color: lilac)
                    habitHairline
                    habitMetricCell(title: "Peak Window", value: snapshot.peakWindow?.shortRangeLabel ?? "Calibrating", subtitle: peakSubtitle(snapshot), color: BrandTheme.deepGold)
                }
                VStack(spacing: 0) {
                    HStack(spacing: 0) {
                        habitMetricCell(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle(snapshot), color: emerald)
                        habitHairline
                        habitMetricCell(title: "Lifetime Study", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", color: sky)
                    }
                    GoldenGateSectionHairline()
                    HStack(spacing: 0) {
                        habitMetricCell(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle(snapshot), color: lilac)
                        habitHairline
                        habitMetricCell(title: "Peak Window", value: snapshot.peakWindow?.shortRangeLabel ?? "Calibrating", subtitle: peakSubtitle(snapshot), color: BrandTheme.deepGold)
                    }
                }
            }
        }
        .padding(22)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    private func goalPresetPicker(snapshot: LearningAnalyticsSnapshot, emerald: Color) -> some View {
        HStack(spacing: 8) {
            Text("Daily target:")
                .scaledFont(size: 14, weight: .medium)
                .foregroundStyle(.secondary)
            HStack(spacing: 4) {
                ForEach(goalPresets, id: \.self) { mins in
                    let active = snapshot.dailyGoalMinutes == mins
                    Button {
                        NativeAudioEngine.shared.playClickSound()
                        withAnimation(GoldenGateMetrics.snappySpring) {
                            store.setDailyLearningGoal(minutes: mins)
                        }
                    } label: {
                        Text("\(mins)m")
                            .scaledFont(size: 13.5, weight: .semibold, monospacedDigit: true)
                            .foregroundStyle(active ? .white : .secondary)
                            .padding(.horizontal, 12)
                            .padding(.vertical, 6)
                            .background(Capsule().fill(active ? emerald : Color.clear))
                    }
                    .buttonStyle(.plain)
                }
            }
            .padding(4)
            .background(
                Capsule()
                    .fill(Color.primary.opacity(colorScheme == .dark ? 0.06 : 0.04))
            )
        }
    }

    private func habitMetricCell(title: String, value: String, subtitle: String, color: Color) -> some View {
        VStack(alignment: .leading, spacing: 4) {
            Text(title)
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

    private var habitHairline: some View {
        Rectangle()
            .fill(Color.primary.opacity(colorScheme == .dark ? 0.08 : 0.07))
            .frame(width: 1, height: 68)
    }

    // MARK: - 1. Unified Hero Monolith

    private func unifiedHeroMonolith(snapshot: LearningAnalyticsSnapshot) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let lilac = PlayPalette.readableFocusLilac(for: colorScheme)
        let amber = PlayPalette.readableAmber(for: colorScheme)
        let pct = min(100, Int((snapshot.todayProgressFraction * 100.0).rounded()))

        return ViewThatFits(in: .horizontal) {
            // Wide desktop: Ring + Goal Segmented Bar | 4 equal hairline-separated KPI columns
            HStack(alignment: .center, spacing: 26) {
                ringAndGoalCluster(snapshot: snapshot, pct: pct, sky: sky, emerald: emerald)
                    .fixedSize(horizontal: true, vertical: false)

                HStack(alignment: .top, spacing: 18) {
                    kpiColumn(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle(snapshot), accent: emerald)
                    kpiColumn(title: "Lifetime Hours", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", accent: sky)
                    kpiColumn(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle(snapshot), accent: lilac)
                    kpiColumn(title: "Peak Window", value: snapshot.peakWindow?.shortRangeLabel ?? "—", subtitle: peakSubtitle(snapshot), accent: amber)
                }
                .frame(maxWidth: .infinity)
            }

            // Medium desktop: Ring + Goal | Symmetrical 2x2 hairline KPI grid (never 3+1 orphan!)
            HStack(alignment: .center, spacing: 26) {
                ringAndGoalCluster(snapshot: snapshot, pct: pct, sky: sky, emerald: emerald)
                    .fixedSize(horizontal: true, vertical: false)

                Grid(alignment: .leading, horizontalSpacing: 22, verticalSpacing: 18) {
                    GridRow {
                        kpiColumn(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle(snapshot), accent: emerald)
                        kpiColumn(title: "Lifetime Hours", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", accent: sky)
                    }
                    GridRow {
                        kpiColumn(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle(snapshot), accent: lilac)
                        kpiColumn(title: "Peak Window", value: snapshot.peakWindow?.shortRangeLabel ?? "—", subtitle: peakSubtitle(snapshot), accent: amber)
                    }
                }
                .frame(maxWidth: .infinity)
            }

            // Compact / iPhone: Stacked cleanly with 2x2 KPI grid below
            VStack(alignment: .leading, spacing: 20) {
                ringAndGoalCluster(snapshot: snapshot, pct: pct, sky: sky, emerald: emerald)
                fadeHairline
                Grid(alignment: .leading, horizontalSpacing: 18, verticalSpacing: 16) {
                    GridRow {
                        kpiColumn(title: "7-Day Learning", value: snapshot.sevenDayHoursFormatted, subtitle: wowSubtitle(snapshot), accent: emerald)
                        kpiColumn(title: "Lifetime Hours", value: snapshot.lifetimeHoursFormatted, subtitle: "\(snapshot.lifetimeSessionCount) active sessions", accent: sky)
                    }
                    GridRow {
                        kpiColumn(title: "Avg Session", value: snapshot.averageSessionMinutes > 0 ? "\(snapshot.averageSessionMinutes)m" : "—", subtitle: depthSubtitle(snapshot), accent: lilac)
                        kpiColumn(title: "Peak Window", value: snapshot.peakWindow?.shortRangeLabel ?? "—", subtitle: peakSubtitle(snapshot), accent: amber)
                    }
                }
            }
        }
        .padding(.horizontal, 26)
        .padding(.vertical, 24)
        .background(
            ZStack {
                monolithSurfaceFill(isDark: isDark)
                RadialGradient(
                    colors: [sky.opacity(isDark ? 0.11 : 0.07), Color.clear],
                    center: UnitPoint(x: 0.28, y: 0.0),
                    startRadius: 12,
                    endRadius: 380
                )
            }
        )
        .clipShape(RoundedRectangle(cornerRadius: 24, style: .continuous))
        .overlay(monolithStroke(cornerRadius: 24, isDark: isDark))
        .shadow(color: Color.black.opacity(isDark ? 0.36 : 0.08), radius: 26, y: 12)
    }

    private func ringAndGoalCluster(
        snapshot: LearningAnalyticsSnapshot,
        pct: Int,
        sky: Color,
        emerald: Color
    ) -> some View {
        let isDark = colorScheme == .dark
        return HStack(spacing: 18) {
            ZStack {
                Circle()
                    .stroke(Color.primary.opacity(isDark ? 0.08 : 0.09), lineWidth: 9.5)

                Circle()
                    .trim(from: 0, to: max(0.02, snapshot.todayProgressFraction))
                    .stroke(
                        AngularGradient(
                            gradient: Gradient(colors: [sky, emerald, sky]),
                            center: .center
                        ),
                        style: StrokeStyle(lineWidth: 9.5, lineCap: .round)
                    )
                    .rotationEffect(.degrees(-90))
                    .shadow(color: emerald.opacity(snapshot.todayProgressFraction >= 1.0 ? 0.42 : 0.20), radius: 8)
                    .animation(.spring(response: 0.55, dampingFraction: 0.84), value: snapshot.todayProgressFraction)

                Text("\(pct)%")
                    .scaledFont(size: 16, weight: .bold, design: .rounded)
                    .monospacedDigit()
            }
            .frame(width: 82, height: 82)

            VStack(alignment: .leading, spacing: 5) {
                Text("TODAY")
                    .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                    .tracking(1.2)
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

                // Segmented Goal Bar (Guaranteed single-line pills via .fixedSize())
                HStack(spacing: 3) {
                    ForEach(goalPresets, id: \.self) { mins in
                        let active = snapshot.dailyGoalMinutes == mins
                        Button {
                            withAnimation(.spring(response: 0.28, dampingFraction: 0.84)) {
                                store.setDailyLearningGoal(minutes: mins)
                            }
                        } label: {
                            Text("\(mins)m")
                                .scaledFont(size: 11, weight: .bold, design: .monospaced)
                                .fixedSize()
                                .foregroundStyle(active ? emerald : .secondary)
                                .padding(.horizontal, 9)
                                .padding(.vertical, 5)
                                .background(
                                    RoundedRectangle(cornerRadius: 7, style: .continuous)
                                        .fill(active ? emerald.opacity(0.20) : Color.clear)
                                )
                        }
                        .buttonStyle(.plain)
                    }
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(isDark ? 0.30 : 0.05))
                        .overlay(
                            RoundedRectangle(cornerRadius: 10, style: .continuous)
                                .strokeBorder(Color.primary.opacity(0.09), lineWidth: 1)
                        )
                )
                .padding(.top, 2)
            }
        }
    }

    private func kpiColumn(title: String, value: String, subtitle: String, accent: Color) -> some View {
        HStack(alignment: .center, spacing: 14) {
            Rectangle()
                .fill(
                    LinearGradient(
                        colors: [Color.clear, Color.primary.opacity(colorScheme == .dark ? 0.12 : 0.11), Color.clear],
                        startPoint: .top,
                        endPoint: .bottom
                    )
                )
                .frame(width: 1, height: 56)

            VStack(alignment: .leading, spacing: 3) {
                Text(title)
                    .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(.secondary)
                    .lineLimit(1)
                Text(value)
                    .scaledFont(size: 24, weight: .bold, design: .rounded)
                    .monospacedDigit()
                    .lineLimit(1)
                Text(subtitle)
                    .scaledFont(size: 11.5, weight: .semibold, design: .rounded)
                    .foregroundStyle(accent)
                    .lineLimit(1)
            }
            .frame(maxWidth: .infinity, alignment: .leading)
        }
    }

    // MARK: - 2A. Study Cadence Chart with Architectural Column Wells

    private func cadenceChartCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)
        let series = selectedRangeDays == 7 ? snapshot.dailySeries7 : snapshot.dailySeries14
        let maxMinutes = max(snapshot.dailyGoalMinutes + 10, series.map(\.minutes).max() ?? snapshot.dailyGoalMinutes)
        let trackHeight: CGFloat = 122
        let goalYFraction = min(0.95, max(0.08, Double(snapshot.dailyGoalMinutes) / Double(max(1, maxMinutes))))

        return VStack(alignment: .leading, spacing: 16) {
            HStack(alignment: .center) {
                VStack(alignment: .leading, spacing: 3) {
                    Text("STUDY CADENCE")
                        .scaledFont(size: 13, weight: .semibold)
                        .tracking(0.6)
                        .foregroundStyle(sky)
                    Text(selectedRangeDays == 7 ? "7-Day Active Minutes" : "14-Day Active Minutes")
                        .scaledFont(size: 20, weight: .bold, design: .rounded)
                }

                Spacer()

                HStack(spacing: 3) {
                    rangePill(days: 7, label: "7D", sky: sky)
                    rangePill(days: 14, label: "14D", sky: sky)
                }
                .padding(3)
                .background(
                    RoundedRectangle(cornerRadius: 10, style: .continuous)
                        .fill(Color.black.opacity(isDark ? 0.30 : 0.05))
                        .overlay(RoundedRectangle(cornerRadius: 10, style: .continuous).strokeBorder(Color.primary.opacity(0.09), lineWidth: 1))
                )
            }

            // Recessed Dark-Glass Chart Well
            ZStack(alignment: .bottom) {
                // Dashed Goal Reference Line + Pill
                VStack(spacing: 0) {
                    Spacer()
                    ZStack(alignment: .topTrailing) {
                        Rectangle()
                            .stroke(style: StrokeStyle(lineWidth: 1.2, dash: [4, 4]))
                            .foregroundStyle(emerald.opacity(0.42))
                            .frame(height: 1)

                        Text("\(snapshot.dailyGoalMinutes)m goal")
                            .scaledFont(size: 12, weight: .semibold, monospacedDigit: true)
                            .foregroundStyle(emerald)
                            .padding(.horizontal, 7)
                            .padding(.vertical, 2.5)
                            .background(
                                Capsule()
                                    .fill(emerald.opacity(0.15))
                                    .overlay(Capsule().strokeBorder(emerald.opacity(0.32), lineWidth: 1))
                            )
                            .offset(y: -22)
                    }
                    .padding(.bottom, CGFloat(goalYFraction) * trackHeight + 22)
                }
                .allowsHitTesting(false)

                HStack(alignment: .bottom, spacing: selectedRangeDays == 7 ? 14 : 6) {
                    ForEach(series) { point in
                        let fillHeight = point.minutes > 0
                            ? max(8, CGFloat(Double(point.minutes) / Double(max(1, maxMinutes))) * trackHeight)
                            : 0
                        let isHovered = hoveredDayKey == point.dayKey

                        VStack(spacing: 7) {
                            Text(point.minutes > 0 ? "\(point.minutes)" : "")
                                .scaledFont(size: selectedRangeDays == 7 ? 10.5 : 9, weight: .bold, design: .monospaced)
                                .foregroundStyle(point.metGoal ? emerald : .secondary)
                                .frame(height: 14)

                            // Architectural Glass Column Well (crisp even at 0m!)
                            ZStack(alignment: .bottom) {
                                RoundedRectangle(cornerRadius: selectedRangeDays == 7 ? 10 : 6, style: .continuous)
                                    .fill(Color.primary.opacity(isDark ? 0.032 : 0.045))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: selectedRangeDays == 7 ? 10 : 6, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(isDark ? 0.05 : 0.06), lineWidth: 1)
                                    )

                                if fillHeight > 0 {
                                    RoundedRectangle(cornerRadius: selectedRangeDays == 7 ? 9 : 5, style: .continuous)
                                        .fill(
                                            point.metGoal
                                                ? LinearGradient(colors: [emerald, emerald.opacity(0.36)], startPoint: .top, endPoint: .bottom)
                                                : LinearGradient(colors: [sky, sky.opacity(0.34)], startPoint: .top, endPoint: .bottom)
                                        )
                                        .frame(height: fillHeight)
                                        .shadow(color: (point.metGoal ? emerald : sky).opacity(isHovered ? 0.45 : 0.22), radius: 8)
                                        .animation(.spring(response: 0.34, dampingFraction: 0.84), value: fillHeight)
                                }
                            }
                            .frame(maxWidth: selectedRangeDays == 7 ? 34 : 18, minHeight: trackHeight, maxHeight: trackHeight)
                            .scaleEffect(y: isHovered ? 1.03 : 1.0, anchor: .bottom)

                            Text(selectedRangeDays == 7 ? point.shortLabel : String(point.shortLabel.prefix(1)))
                                .scaledFont(size: 11, weight: point.isToday ? .bold : .medium, design: .monospaced)
                                .foregroundStyle(point.isToday ? .primary : .secondary)
                        }
                        .frame(maxWidth: .infinity)
                        .onHover { hovering in
                            hoveredDayKey = hovering ? point.dayKey : (hoveredDayKey == point.dayKey ? nil : hoveredDayKey)
                        }
                    }
                }
            }
            .padding(.horizontal, 16)
            .padding(.top, 18)
            .padding(.bottom, 14)
            .background(
                RoundedRectangle(cornerRadius: 18, style: .continuous)
                    .fill(Color.black.opacity(isDark ? 0.24 : 0.035))
                    .overlay(
                        RoundedRectangle(cornerRadius: 18, style: .continuous)
                            .strokeBorder(Color.primary.opacity(isDark ? 0.06 : 0.07), lineWidth: 1)
                    )
            )
        }
        .padding(22)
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
                .scaledFont(size: 13, weight: .semibold)
                .fixedSize()
                .foregroundStyle(active ? sky : .secondary)
                .padding(.horizontal, 12)
                .padding(.vertical, 5)
                .background(
                    Capsule()
                        .fill(active ? sky.opacity(0.16) : Color.clear)
                )
        }
        .buttonStyle(.plain)
    }

    // MARK: - 2B. Focus Rhythm & Activity Mix

    private func focusRhythmCard(snapshot: LearningAnalyticsSnapshot) -> some View {
        let isDark = colorScheme == .dark
        let sky = PlayPalette.readableSky(for: colorScheme)
        let emerald = PlayPalette.readableEmerald(for: colorScheme)

        return VStack(alignment: .leading, spacing: 16) {
            VStack(alignment: .leading, spacing: 3) {
                Text("FOCUS RHYTHM")
                    .scaledFont(size: 13, weight: .semibold)
                    .tracking(0.6)
                    .foregroundStyle(sky)
                Text("Best Time of Day & Activity Mix")
                    .scaledFont(size: 20, weight: .bold, design: .rounded)
            }

            VStack(spacing: 12) {
                ForEach(snapshot.bucketStats) { stat in
                    let accent = stat.isPeak ? emerald : bucketColor(stat.bucket)
                    HStack(spacing: 12) {
                        Image(systemName: stat.bucket.systemImage)
                            .font(.system(size: 13, weight: .semibold))
                            .foregroundStyle(stat.isPeak ? emerald : accent.opacity(0.85))
                            .frame(width: 32, height: 32)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(stat.isPeak ? emerald.opacity(0.16) : Color.primary.opacity(isDark ? 0.045 : 0.05))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(stat.isPeak ? emerald.opacity(0.42) : Color.primary.opacity(0.08), lineWidth: 1)
                                    )
                            )

                        VStack(alignment: .leading, spacing: 5) {
                            HStack(spacing: 6) {
                                Text("\(stat.bucket.displayName) (\(stat.bucket.shortRangeLabel))")
                                    .scaledFont(size: 14, weight: stat.isPeak ? .bold : .medium, design: .rounded)
                                    .foregroundStyle(stat.isPeak ? .primary : .secondary)
                                if stat.isPeak {
                                    Text("PEAK")
                                        .scaledFont(size: 11.5, weight: .bold)
                                        .foregroundStyle(emerald)
                                        .padding(.horizontal, 8)
                                        .padding(.vertical, 2)
                                        .background(Capsule().fill(emerald.opacity(0.14)))
                                }
                                Spacer()
                                Text(stat.averageAccuracy.map { "\(stat.totalMinutes)m · \($0)%" } ?? "\(stat.totalMinutes)m")
                                    .scaledFont(size: 13.5, weight: .semibold, monospacedDigit: true)
                                    .foregroundStyle(stat.isPeak ? emerald : .secondary)
                            }

                            GeometryReader { geo in
                                ZStack(alignment: .leading) {
                                    Capsule()
                                        .fill(Color.primary.opacity(0.065))
                                    Capsule()
                                        .fill(
                                            stat.isPeak
                                                ? LinearGradient(colors: [sky, emerald], startPoint: .leading, endPoint: .trailing)
                                                : LinearGradient(colors: [accent.opacity(0.82), accent.opacity(0.45)], startPoint: .leading, endPoint: .trailing)
                                        )
                                        .frame(width: stat.totalMinutes > 0 ? max(8, geo.size.width * stat.shareOfMax) : 0)
                                }
                            }
                            .frame(height: 7)
                        }
                    }
                }
            }

            // Activity Mix Strip
            VStack(alignment: .leading, spacing: 9) {
                if snapshot.activityMix.isEmpty {
                    Text("Complete your first lesson or AI Coach session to map your activity mix.")
                        .scaledFont(size: 12, weight: .medium, design: .rounded)
                        .foregroundStyle(.secondary)
                        .padding(.horizontal, 13)
                        .padding(.vertical, 10)
                        .frame(maxWidth: .infinity, alignment: .leading)
                        .background(
                            RoundedRectangle(cornerRadius: 12, style: .continuous)
                                .fill(Color.black.opacity(isDark ? 0.22 : 0.03))
                                .overlay(
                                    RoundedRectangle(cornerRadius: 12, style: .continuous)
                                        .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                                )
                        )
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
                    .frame(height: 8)

                    FlowLayout(spacing: 12, lineSpacing: 6) {
                        ForEach(snapshot.activityMix) { item in
                            HStack(spacing: 5) {
                                Circle()
                                    .fill(activityColor(item.kind))
                                    .frame(width: 7, height: 7)
                                Text("\(item.kind.displayName) \(item.sharePercent)%")
                                    .scaledFont(size: 13.5, weight: .medium, monospacedDigit: true)
                                    .foregroundStyle(.secondary)
                            }
                        }
                    }
                }
            }
            .padding(.top, 2)
        }
        .padding(22)
        .goldenGateSurface(cornerRadius: GoldenGateMetrics.cardCornerRadius)
    }

    // MARK: - 3. Top-Shimmer Smart Suggestions Deck

    private func suggestionsDeck(snapshot: LearningAnalyticsSnapshot) -> some View {
        let isDark = colorScheme == .dark

        return LazyVGrid(
            columns: [GridItem(.adaptive(minimum: AppTypography.scaledGridMinimum(270, scale: fontScale)), spacing: 16)],
            spacing: 16
        ) {
            ForEach(snapshot.suggestions) { suggestion in
                let accent = suggestionColor(suggestion.accent)

                VStack(alignment: .leading, spacing: 12) {
                    VStack(alignment: .leading, spacing: 8) {
                        HStack(spacing: 6) {
                            Circle()
                                .fill(accent)
                                .frame(width: 5.5, height: 5.5)
                                .shadow(color: accent.opacity(0.8), radius: 4)
                            Text(suggestion.category.uppercased())
                                .scaledFont(size: 10.5, weight: .bold, design: .monospaced)
                                .tracking(1.0)
                                .foregroundStyle(accent)
                                .fixedSize(horizontal: false, vertical: true)
                        }

                        Text(suggestion.title)
                            .scaledFont(size: 15.5, weight: .bold, design: .rounded)
                            .fixedSize(horizontal: false, vertical: true)

                        Text(suggestion.detail)
                            .scaledFont(size: 13, weight: .regular, design: .rounded)
                            .foregroundStyle(.secondary)
                            .lineSpacing(2)
                            .fixedSize(horizontal: false, vertical: true)

                        if !suggestion.scienceNote.isEmpty {
                            HStack(alignment: .top, spacing: 6) {
                                Image(systemName: "brain.head.profile")
                                    .font(.system(size: 11, weight: .semibold))
                                    .foregroundStyle(accent.opacity(0.8))
                                    .padding(.top, 2)
                                Text(suggestion.scienceNote)
                                    .scaledFont(size: 11.5, weight: .medium, design: .rounded)
                                    .foregroundStyle(.secondary.opacity(0.80))
                                    .lineSpacing(1.5)
                                    .fixedSize(horizontal: false, vertical: true)
                            }
                            .padding(.horizontal, 10)
                            .padding(.vertical, 8)
                            .frame(maxWidth: .infinity, alignment: .leading)
                            .background(
                                RoundedRectangle(cornerRadius: 10, style: .continuous)
                                    .fill(Color.black.opacity(isDark ? 0.22 : 0.03))
                                    .overlay(
                                        RoundedRectangle(cornerRadius: 10, style: .continuous)
                                            .strokeBorder(Color.primary.opacity(0.06), lineWidth: 1)
                                    )
                            )
                            .padding(.top, 2)
                        }
                    }

                    Spacer(minLength: 4)

                    HStack(alignment: .center, spacing: 8) {
                        Button {
                            store.navigateToSuggestion(suggestion)
                        } label: {
                            Text(suggestion.actionTarget.buttonLabel)
                                .scaledFont(size: 12.5, weight: .bold, design: .rounded)
                                .foregroundStyle(.primary)
                                .padding(.horizontal, 14)
                                .padding(.vertical, 8)
                                .background(
                                    RoundedRectangle(cornerRadius: 11, style: .continuous)
                                        .fill(Color.primary.opacity(isDark ? 0.055 : 0.06))
                                        .overlay(
                                            RoundedRectangle(cornerRadius: 11, style: .continuous)
                                                .strokeBorder(accent.opacity(0.32), lineWidth: 1)
                                        )
                                )
                                .silkyHover(cornerRadius: 11, glowColor: accent, hoverScale: 1.03, showSheen: false)
                        }
                        .silkyTactile(pressedScale: 0.96)

                        Spacer(minLength: 4)

                        Text(suggestion.protocolBadge)
                            .scaledFont(size: 10, weight: .semibold, design: .monospaced)
                            .foregroundStyle(.secondary.opacity(0.85))
                            .lineLimit(1)
                    }
                }
                .padding(20)
                .frame(maxWidth: .infinity, maxHeight: .infinity, alignment: .topLeading)
                .background(monolithSurfaceFill(isDark: isDark))
                .overlay(alignment: .top) {
                    LinearGradient(
                        colors: [Color.clear, accent.opacity(0.85), Color.clear],
                        startPoint: .leading,
                        endPoint: .trailing
                    )
                    .frame(height: 2)
                    .padding(.horizontal, 22)
                }
                .clipShape(RoundedRectangle(cornerRadius: 20, style: .continuous))
                .overlay(monolithStroke(cornerRadius: 20, isDark: isDark))
                .shadow(color: Color.black.opacity(isDark ? 0.28 : 0.05), radius: 18, y: 8)
            }
        }
    }

    // MARK: - Surface & Text Helpers

    private func monolithSurfaceFill(isDark: Bool) -> LinearGradient {
        LinearGradient(
            colors: isDark
                ? [Color.white.opacity(0.052), Color.white.opacity(0.018)]
                : [Color.white.opacity(0.94), Color.white.opacity(0.82)],
            startPoint: .top,
            endPoint: .bottom
        )
    }

    private func monolithStroke(cornerRadius: CGFloat, isDark: Bool) -> some View {
        RoundedRectangle(cornerRadius: cornerRadius, style: .continuous)
            .strokeBorder(
                LinearGradient(
                    colors: [
                        Color.primary.opacity(isDark ? 0.13 : 0.10),
                        Color.primary.opacity(isDark ? 0.05 : 0.05)
                    ],
                    startPoint: .top,
                    endPoint: .bottom
                ),
                lineWidth: 1
            )
    }

    private var fadeHairline: some View {
        LinearGradient(
            colors: [Color.clear, Color.primary.opacity(0.10), Color.clear],
            startPoint: .leading,
            endPoint: .trailing
        )
        .frame(height: 1)
    }

    private func wowSubtitle(_ snapshot: LearningAnalyticsSnapshot) -> String {
        if let delta = snapshot.weekOverWeekDeltaPercent {
            if delta > 0 { return "↑ \(delta)% vs last week" }
            if delta < 0 { return "↓ \(abs(delta))% vs last week" }
            return "Steady vs last week"
        }
        return "\(snapshot.sevenDayGoalHitCount)/7 goal days"
    }

    private func depthSubtitle(_ snapshot: LearningAnalyticsSnapshot) -> String {
        if snapshot.averageSessionMinutes == 0 { return "No sessions yet" }
        if snapshot.averageSessionMinutes < 8 { return "Quick micro-bursts" }
        if snapshot.averageSessionMinutes <= 45 { return "Optimal focus depth" }
        return "Long marathon blocks"
    }

    private func peakSubtitle(_ snapshot: LearningAnalyticsSnapshot) -> String {
        if let peak = snapshot.peakWindow {
            if let acc = snapshot.peakWindowAccuracy {
                return "\(peak.displayName) · \(acc)% acc"
            }
            return "\(peak.displayName) leader"
        }
        let needed = max(0, LearningPatternAnalyzer.minimumSessionsForPeakWindow - snapshot.lifetimeSessionCount)
        return needed > 0 ? "Calibrating (\(needed) more)" : "Gathering data"
    }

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
        case .practiceLounge: return Color.teal
        case .classicCourse: return PlayPalette.readableSky(for: colorScheme)
        case .newsStories: return Color.teal
        case .examSimulator: return PlayPalette.readableFocusLilac(for: colorScheme)
        case .aiCoach: return PlayPalette.readableAmber(for: colorScheme)
        case .preTest: return Color.indigo
        case .resources: return PlayPalette.readableRose(for: colorScheme)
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
